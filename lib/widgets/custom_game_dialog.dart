import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/game_search.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_picker.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/storage_error_text.dart';

/// Opens the form for a new game of the user's own, or for editing [game].
/// Closes with the saved game, with the catalogue game the user chose to
/// open instead, or with nothing when cancelled.
Future<BoardGame?> showCustomGameDialog(
  BuildContext context, {
  required CollectionStore store,
  BoardGame? game,
  String initialTitle = '',
  bool offerShelf = true,
  Future<Uint8List?> Function()? pickCover,
}) {
  return showDialog<BoardGame>(
    context: context,
    builder: (context) => CustomGameDialog(
      store: store,
      game: game,
      initialTitle: initialTitle,
      offerShelf: offerShelf,
      pickCover: pickCover,
    ),
  );
}

/// The form behind [showCustomGameDialog].
class CustomGameDialog extends StatefulWidget {
  const CustomGameDialog({
    super.key,
    required this.store,
    this.game,
    this.initialTitle = '',
    this.offerShelf = true,
    this.pickCover,
  });

  final CollectionStore store;

  /// The game to edit; a new game when null.
  final BoardGame? game;
  final String initialTitle;

  /// Whether a new game can go straight onto the shelf.
  final bool offerShelf;

  /// Picks the box photo, or returns null when cancelled; the device's
  /// gallery by default.
  final Future<Uint8List?> Function()? pickCover;

  @override
  State<CustomGameDialog> createState() => _CustomGameDialogState();
}

class _CustomGameDialogState extends State<CustomGameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.game?.title ?? widget.initialTitle.trim(),
  );
  late final _minPlayers = TextEditingController(
    text: '${widget.game?.minPlayers ?? 2}',
  );
  late final _maxPlayers = TextEditingController(
    text: '${widget.game?.maxPlayers ?? 4}',
  );
  late final _minutes = TextEditingController(
    text: '${widget.game?.playMinutes ?? 60}',
  );
  late final _year = TextEditingController(text: widget.game?.year?.toString());
  late final _description = TextEditingController(
    text: widget.game?.descriptionEn,
  );

  /// The saved box photo, kept unless it is removed or replaced.
  late String? _coverId = widget.game?.coverPhotoId;
  Uint8List? _newCover;
  bool _addToShelf = true;
  bool _saving = false;
  bool _picking = false;
  bool _storageError = false;
  bool _photoError = false;

  bool get _creating => widget.game == null;

  @override
  void initState() {
    super.initState();
    // The preview cover and the catalogue check follow the title.
    _title.addListener(_titleChanged);
  }

  void _titleChanged() => setState(() {});

  @override
  void dispose() {
    _title.removeListener(_titleChanged);
    for (final controller in [
      _title,
      _minPlayers,
      _maxPlayers,
      _minutes,
      _year,
      _description,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validateTitle(String? value) => (value ?? '').trim().isEmpty
      ? AppLocalizations.of(context).customGameNameRequired
      : null;

  int? _players(TextEditingController controller) {
    final count = int.tryParse(controller.text.trim());
    return count != null && count >= 1 && count <= 99 ? count : null;
  }

  /// Checks both player counts together; the message sits under the pair.
  String? _validatePlayers(void _) {
    final min = _players(_minPlayers);
    final max = _players(_maxPlayers);
    return min == null || max == null || max < min
        ? AppLocalizations.of(context).customGamePlayersInvalid
        : null;
  }

  /// Another game with the same name: from the catalogue, or (except the one
  /// being edited) among the user's own games. Only checked for new games.
  ({BoardGame game, bool yours})? _existing() {
    if (!_creating) return null;
    final title = _title.text.trim().toLowerCase();
    if (title.isEmpty) return null;
    for (final game in widget.store.customGames) {
      if (game.title.trim().toLowerCase() == title) {
        return (game: game, yours: true);
      }
    }
    final catalogue = catalogueGameNamed(title);
    return catalogue == null ? null : (game: catalogue, yours: false);
  }

  String? _validateMinutes(String? value) {
    final minutes = int.tryParse((value ?? '').trim());
    return minutes == null || minutes < 1
        ? AppLocalizations.of(context).detailPositiveNumber
        : null;
  }

  String? _validateYear(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final year = int.tryParse(text);
    return year == null || year < 1800 || year > DateTime.now().year + 1
        ? AppLocalizations.of(context).customGameYearInvalid
        : null;
  }

  /// The game as the form describes it so far, for the preview cover.
  BoardGame _draft() => BoardGame.custom(
    id: widget.game?.id ?? 'custom-draft',
    title: _title.text.trim(),
    minPlayers: _players(_minPlayers) ?? 1,
    maxPlayers: _players(_maxPlayers) ?? 1,
    playMinutes: int.tryParse(_minutes.text.trim()) ?? 0,
    year: int.tryParse(_year.text.trim()),
    coverPhotoId: _coverId,
  );

  Future<void> _pickCover() async {
    if (_saving || _picking) return;
    setState(() {
      _picking = true;
      _photoError = false;
    });
    try {
      final photo = await (widget.pickCover ?? PlayPhotoPicker.pickCover)();
      if (photo != null && mounted) setState(() => _newCover = photo);
    } catch (_) {
      if (mounted) setState(() => _photoError = true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removeCover() {
    setState(() {
      _newCover = null;
      _coverId = null;
    });
  }

  Future<void> _save() async {
    if (_saving || _picking) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final id = widget.game?.id ?? newCustomGameId();
    final game = BoardGame.custom(
      id: id,
      title: _title.text.trim(),
      minPlayers: _players(_minPlayers)!,
      maxPlayers: _players(_maxPlayers)!,
      playMinutes: int.parse(_minutes.text.trim()),
      year: int.tryParse(_year.text.trim()),
      description: _description.text.trim(),
      coverPhotoId: _coverId,
    );
    var saved = false;
    try {
      saved = await widget.store.saveCustomGame(
        game,
        cover: _newCover,
        addToShelf: _creating && widget.offerShelf && _addToShelf,
      );
    } catch (_) {
      // Keep the form filled in for a retry.
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(widget.store.gameById(id));
    } else {
      setState(() {
        _saving = false;
        _storageError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = Text(
      _creating ? l10n.customGameNewTitle : l10n.customGameEditTitle,
    );
    final saveLabel = Text(_saving ? l10n.detailSaving : l10n.save);
    final onSave = _saving || _picking ? null : _save;
    final onCancel = _saving ? null : () => Navigator.of(context).pop();
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: _fields(context, l10n),
      ),
    );
    // On phones the form is too long for a dialog, so it fills the screen.
    final fullScreen = MediaQuery.sizeOf(context).width < 600;
    return PopScope(
      canPop: !_saving,
      child: fullScreen
          ? Dialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(
                  leading: IconButton(
                    onPressed: onCancel,
                    tooltip: l10n.cancel,
                    icon: const Icon(Icons.close),
                  ),
                  title: title,
                  actions: [
                    TextButton(onPressed: onSave, child: saveLabel),
                    const SizedBox(width: 8),
                  ],
                ),
                body: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    child: form,
                  ),
                ),
              ),
            )
          : AlertDialog(
              scrollable: true,
              title: title,
              content: SizedBox(width: 440, child: form),
              actions: [
                TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
                FilledButton(onPressed: onSave, child: saveLabel),
              ],
            ),
    );
  }

  List<Widget> _fields(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final existing = _existing();
    final hasCover = _newCover != null || _coverId != null;
    final enabled = !_saving;
    return [
      const SizedBox(height: 8),
      TextFormField(
        controller: _title,
        enabled: enabled,
        autofocus: _title.text.isEmpty,
        decoration: InputDecoration(labelText: l10n.customGameName),
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        validator: _validateTitle,
      ),
      if (existing case (:final game, :final yours)) ...[
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    yours
                        ? l10n.customGameDuplicateYours(game.title)
                        : l10n.customGameDuplicate(game.title),
                  ),
                ),
                TextButton(
                  onPressed: enabled
                      ? () => Navigator.of(context).pop(game)
                      : null,
                  child: Text(l10n.customGameOpenExisting),
                ),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      FormField<void>(
        validator: _validatePlayers,
        builder: (field) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _NumberField(
                    controller: _minPlayers,
                    label: l10n.customGameMinPlayers,
                    enabled: enabled,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _NumberField(
                    controller: _maxPlayers,
                    label: l10n.customGameMaxPlayers,
                    enabled: enabled,
                  ),
                ),
              ],
            ),
            if (field.errorText case final error?)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, top: 6),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _NumberField(
        controller: _minutes,
        label: l10n.customGameMinutes,
        enabled: enabled,
        validator: _validateMinutes,
      ),
      const SizedBox(height: 16),
      _NumberField(
        controller: _year,
        label: l10n.customGameYear,
        enabled: enabled,
        validator: _validateYear,
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _description,
        enabled: enabled,
        decoration: InputDecoration(
          labelText: l10n.customGameDescription,
          alignLabelWithHint: true,
        ),
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
      ),
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: Text(l10n.customGameCover, style: theme.textTheme.titleSmall),
      ),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            height: 118,
            child: GameCover(game: _draft(), photo: _newCover),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlinedButton.icon(
                  onPressed: enabled && !_picking ? _pickCover : null,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(l10n.profileChoosePhoto),
                ),
                if (hasCover)
                  TextButton.icon(
                    onPressed: enabled && !_picking ? _removeCover : null,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.profileRemovePhoto),
                  ),
                const SizedBox(height: 4),
                Text(
                  l10n.customGameCoverHint,
                  style: theme.textTheme.bodySmall,
                ),
                if (_photoError) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l10n.profilePhotoError,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      if (_creating && widget.offerShelf) ...[
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.customGameAddToShelf),
          value: _addToShelf,
          onChanged: enabled
              ? (value) => setState(() => _addToShelf = value)
              : null,
        ),
      ],
      if (_storageError) ...[
        const SizedBox(height: 16),
        const StorageErrorText(),
      ],
    ];
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.enabled,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      decoration: InputDecoration(labelText: label, errorMaxLines: 3),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.next,
      validator: validator,
    );
  }
}
