import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

/// Saved and draft photos share the same preview; removal is optional.
class PlayPhotoGallery extends StatelessWidget {
  const PlayPhotoGallery({
    super.key,
    required this.photoIds,
    required this.storage,
    this.newPhotos = const {},
    this.onRemove,
  });

  final List<String> photoIds;
  final PlayPhotoStorage storage;
  final Map<String, Uint8List> newPhotos;
  final ValueChanged<String>? onRemove;

  @override
  Widget build(BuildContext context) {
    if (photoIds.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (index, id) in photoIds.indexed)
          _PlayPhotoThumbnail(
            key: ValueKey(id),
            id: id,
            index: index + 1,
            storage: storage,
            bytes: newPhotos[id],
            onRemove: onRemove == null ? null : () => onRemove!(id),
          ),
      ],
    );
  }
}

class _PlayPhotoThumbnail extends StatefulWidget {
  const _PlayPhotoThumbnail({
    super.key,
    required this.id,
    required this.index,
    required this.storage,
    required this.bytes,
    required this.onRemove,
  });

  final String id;
  final int index;
  final PlayPhotoStorage storage;
  final Uint8List? bytes;
  final VoidCallback? onRemove;

  @override
  State<_PlayPhotoThumbnail> createState() => _PlayPhotoThumbnailState();
}

class _PlayPhotoThumbnailState extends State<_PlayPhotoThumbnail> {
  late Future<Uint8List?> _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_PlayPhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.storage != widget.storage ||
        oldWidget.bytes != widget.bytes) {
      _load();
    }
  }

  void _load() {
    _bytes = widget.bytes == null
        ? Future<Uint8List?>.sync(() => widget.storage.read(widget.id))
        : Future<Uint8List?>.value(widget.bytes);
  }

  Widget _readError(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Center(
        child: Text(
          AppLocalizations.of(context).playPhotoReadError,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FutureBuilder<Uint8List?>(
            future: _bytes,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 112,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final bytes = snapshot.data;
              if (snapshot.hasError || bytes == null || bytes.isEmpty) {
                return _readError(context);
              }
              return Semantics(
                button: true,
                label: l10n.playOpenPhoto(widget.index),
                child: Tooltip(
                  message: l10n.playOpenPhoto(widget.index),
                  child: Material(
                    clipBehavior: Clip.antiAlias,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => _PlayPhotoPreview(
                          bytes: bytes,
                          index: widget.index,
                        ),
                      ),
                      child: Image.memory(
                        bytes,
                        width: 112,
                        height: 112,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        cacheWidth: 336,
                        errorBuilder: (context, error, stackTrace) =>
                            _readError(context),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          if (widget.onRemove != null)
            IconButton(
              onPressed: widget.onRemove,
              tooltip: l10n.playRemovePhoto(widget.index),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
    );
  }
}

class _PlayPhotoPreview extends StatefulWidget {
  const _PlayPhotoPreview({required this.bytes, required this.index});

  final Uint8List bytes;
  final int index;

  @override
  State<_PlayPhotoPreview> createState() => _PlayPhotoPreviewState();
}

class _PlayPhotoPreviewState extends State<_PlayPhotoPreview> {
  final _transformation = TransformationController();

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _zoom(double factor, Size viewport) {
    final scale = (_transformation.value.getMaxScaleOnAxis() * factor)
        .clamp(1.0, 8.0)
        .toDouble();
    _transformation.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(
        viewport.width * (1 - scale) / 2,
        viewport.height * (1 - scale) / 2,
        0,
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog.fullscreen(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 8),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.playPhotoNumber(widget.index))),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: l10n.playClosePhoto,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    Expanded(
                      child: InteractiveViewer(
                        transformationController: _transformation,
                        minScale: 1,
                        maxScale: 8,
                        child: SizedBox.expand(
                          child: Image.memory(
                            widget.bytes,
                            fit: BoxFit.contain,
                            semanticLabel: l10n.playPhotoNumber(widget.index),
                            errorBuilder: (context, error, stackTrace) =>
                                Center(child: Text(l10n.playPhotoReadError)),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: () => _zoom(1 / 1.5, constraints.biggest),
                          tooltip: l10n.playPhotoZoomOut,
                          icon: const Icon(Icons.zoom_out),
                        ),
                        IconButton(
                          onPressed: () => _zoom(1.5, constraints.biggest),
                          tooltip: l10n.playPhotoZoomIn,
                          icon: const Icon(Icons.zoom_in),
                        ),
                        IconButton(
                          onPressed: () =>
                              _transformation.value = Matrix4.identity(),
                          tooltip: l10n.playPhotoResetZoom,
                          icon: const Icon(Icons.fit_screen),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
