import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/services/play_share_service.dart';
import 'package:my_boardgame_app/widgets/play_share_card.dart';

/// Shares a PNG image with an optional text; returns false if the user
/// dismissed the share sheet.
typedef ShareImage =
    Future<bool> Function(
      Uint8List png,
      String fileName,
      String? text,
      Rect? origin,
    );

/// Shows the share card for a play and hands it to the share sheet as a PNG,
/// with the play's link as text so that friends can import it.
class PlaySharePreview extends StatefulWidget {
  const PlaySharePreview({
    super.key,
    required this.game,
    required this.play,
    required this.photoStorage,
    this.share = sharePngImage,
  });

  final BoardGame game;
  final GamePlay play;
  final PlayPhotoStorage photoStorage;
  final ShareImage share;

  @override
  State<PlaySharePreview> createState() => _PlaySharePreviewState();
}

class _PlaySharePreviewState extends State<PlaySharePreview> {
  final _cardKey = GlobalKey();
  final _shareButtonKey = GlobalKey();
  Uint8List? _photo;
  Uint8List? _cover;
  bool _started = false;
  bool _loaded = false;
  bool _ready = false;
  bool _sharing = false;
  bool _error = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_prepare());
  }

  /// Loads the first photo (or, without one, the box photo of the user's own
  /// game), then decodes the images so the exported card is complete. A
  /// photo that cannot be read or decoded falls back to the painted cover.
  Future<void> _prepare() async {
    final photo = await _read(widget.play.photoIds.firstOrNull);
    final cover = photo == null ? await _read(widget.game.coverPhotoId) : null;
    if (!mounted) return;
    setState(() {
      _photo = photo;
      _cover = cover;
      _loaded = true;
    });
    var photoFailed = false;
    var coverFailed = false;
    await Future.wait([
      precacheImage(PlayShareCard.logo, context),
      if (photo != null)
        precacheImage(
          PlayShareCard.photoImage(photo),
          context,
          onError: (error, stackTrace) => photoFailed = true,
        ),
      if (cover != null)
        precacheImage(
          MemoryImage(cover),
          context,
          onError: (error, stackTrace) => coverFailed = true,
        ),
    ]);
    if (!mounted) return;
    setState(() {
      if (photoFailed) _photo = null;
      if (coverFailed) _cover = null;
      _ready = true;
    });
  }

  Future<Uint8List?> _read(String? id) async {
    if (id == null) return null;
    try {
      return await widget.photoStorage.read(id);
    } catch (error) {
      debugPrint('Could not read a photo for the shared image: $error');
      return null;
    }
  }

  /// The link friends import the play with; none for a play that a link
  /// cannot carry, such as one with very long names.
  String? get _link {
    try {
      return SharedPlay.link(widget.play, widget.game).toString();
    } on FormatException {
      return null;
    }
  }

  String get _fileName {
    final day = widget.play.date.toIso8601String().substring(0, 10);
    return 'meeple-shelf-${widget.game.id}-$day.png';
  }

  Future<void> _share() async {
    final card = _cardKey.currentContext?.findRenderObject();
    if (card is! RenderRepaintBoundary) return;
    final button = _shareButtonKey.currentContext?.findRenderObject();
    final origin = button is RenderBox
        ? button.localToGlobal(Offset.zero) & button.size
        : null;
    setState(() {
      _sharing = true;
      _error = false;
    });
    try {
      final image = await card.toImage(pixelRatio: PlayShareCard.pixelRatio);
      final png = await _encodePng(image);
      final shared = await widget.share(png, _fileName, _link, origin);
      if (!mounted) return;
      if (shared) {
        Navigator.of(context).pop();
      } else {
        setState(() => _sharing = false);
      }
    } catch (error) {
      debugPrint('Could not share the play: $error');
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _error = true;
      });
    }
  }

  Future<Uint8List> _encodePng(ui.Image image) async {
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final screenHeight = MediaQuery.sizeOf(context).height;
    // Leaves room for the title, buttons and margins, so the whole dialog also
    // fits on a phone held sideways. It scrolls if that is still not enough.
    final previewWidth = math.min(
      560.0,
      math.max(200.0, (screenHeight - 240) * PlayShareCard.size.aspectRatio),
    );
    return PopScope(
      canPop: !_sharing,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Text(l10n.playShareTitle),
        content: SizedBox(
          width: previewWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Rounded only on screen: the exported image keeps square
              // corners, which apps that drop transparency would turn black.
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: PlayShareCard.size.aspectRatio,
                  child: _loaded
                      ? FittedBox(
                          child: RepaintBoundary(
                            key: _cardKey,
                            child: PlayShareCard(
                              game: widget.game,
                              play: widget.play,
                              photo: _photo,
                              coverPhoto: _cover,
                            ),
                          ),
                        )
                      : ColoredBox(color: colors.surfaceContainerHighest),
                ),
              ),
              if (_error) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.playShareError,
                    style: TextStyle(color: colors.error),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sharing ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            key: _shareButtonKey,
            onPressed: _ready && !_sharing ? _share : null,
            icon: const Icon(Icons.share),
            label: Text(l10n.playShare),
          ),
        ],
      ),
    );
  }
}
