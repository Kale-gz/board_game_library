import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_picker.dart';
import 'package:my_boardgame_app/widgets/play_editor_players.dart';
import 'package:my_boardgame_app/widgets/play_photo_gallery.dart';
import 'package:my_boardgame_app/widgets/player_group_dialog.dart';
import 'package:my_boardgame_app/widgets/storage_error_text.dart';

/// The single result saved before winners could be marked, if any.
String? _legacyOutcomeLabel(AppLocalizations l10n, PlayOutcome outcome) {
  return switch (outcome) {
    PlayOutcome.unrecorded => null,
    PlayOutcome.win => l10n.detailOutcomeWin,
    PlayOutcome.loss => l10n.detailOutcomeLoss,
    PlayOutcome.draw => l10n.detailOutcomeDraw,
  };
}

/// A result line for [play], or null when there is none or the trophies in
/// the player list already show it.
String? playResultLabel(AppLocalizations l10n, GamePlay play) {
  if (play.nobodyWon) return l10n.playNobodyWon;
  if (play.hasWinners) return null;
  return _legacyOutcomeLabel(l10n, play.legacyOutcome);
}

/// Logs a new play of [game], or edits [play] when one is given.
class PlayDialog extends StatefulWidget {
  const PlayDialog({
    super.key,
    required this.game,
    required this.store,
    this.play,
    this.pickPhotos,
  });

  final BoardGame game;
  final CollectionStore store;
  final GamePlay? play;
  final Future<List<Uint8List>> Function()? pickPhotos;

  @override
  State<PlayDialog> createState() => _PlayDialogState();
}

class _PlayDialogState extends State<PlayDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _duration = TextEditingController(
    text: widget.play?.durationMinutes?.toString(),
  );
  late final _notes = TextEditingController(text: widget.play?.notes);
  late DateTime _date = widget.play?.date ?? DateUtils.dateOnly(DateTime.now());
  late bool _nobodyWon = widget.play?.nobodyWon ?? false;
  late PlayOutcome _legacyOutcome =
      widget.play?.legacyOutcome ?? PlayOutcome.unrecorded;
  late final _participants = _initialParticipants();
  late final _knownNames = _namesFromEarlierPlays();
  late final _photoIds = [...?widget.play?.photoIds];
  final _newPhotos = <String, Uint8List>{};
  bool _saving = false;
  bool _storageError = false;
  bool _pickingPhotos = false;
  bool _checkingRecovery = false;
  bool _hasRecoveredPhotos = false;
  bool _photoError = false;

  bool get _photoBusy => _pickingPhotos || _checkingRecovery;

  @override
  void initState() {
    super.initState();
    if (widget.pickPhotos == null) {
      _checkingRecovery = true;
      unawaited(_checkRecoveredPhotos());
    }
  }

  /// One row per player: a play may count more players than it names.
  List<PlayEditorParticipantDraft> _initialParticipants() {
    final play = widget.play;
    if (play == null) return [];
    final count = play.playerCount ?? 0;
    return [
      for (final participant in play.participants)
        PlayEditorParticipantDraft(participant),
      for (var row = play.participants.length; row < count; row++)
        PlayEditorParticipantDraft(),
    ];
  }

  /// Names from earlier plays, most recent first, then saved people, without
  /// case duplicates.
  List<String> _namesFromEarlierPlays() {
    final names = <String, String>{};
    for (final play in widget.store.plays) {
      for (final participant in play.participants) {
        final name = participant.name.trim();
        if (name.isNotEmpty) names.putIfAbsent(name.toLowerCase(), () => name);
      }
    }
    for (final name in widget.store.contacts) {
      names.putIfAbsent(name.toLowerCase(), () => name);
    }
    return names.values.toList();
  }

  Future<void> _checkRecoveredPhotos() async {
    try {
      final available = await PlayPhotoPicker.hasRecoveredSelection();
      if (!mounted) return;
      setState(() => _hasRecoveredPhotos = available);
    } catch (_) {
      if (!mounted) return;
      setState(() => _photoError = true);
    } finally {
      if (mounted) setState(() => _checkingRecovery = false);
    }
  }

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    for (final participant in _participants) {
      participant.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      // Keeps a play dated after today (e.g. after travel) editable.
      lastDate: _date.isAfter(today) ? _date : today,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  String? _validateNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final number = int.tryParse(text);
    return number == null || number <= 0
        ? AppLocalizations.of(context).detailPositiveNumber
        : null;
  }

  void _addParticipant() {
    setState(() => _participants.add(PlayEditorParticipantDraft()));
  }

  /// Puts each of [names] not in a row yet in the first empty row, or in a
  /// new row. A row with a score or a trophy belongs to someone else.
  void _addPeople(List<String> names) {
    String key(String name) => name.trim().toLowerCase();
    setState(() {
      for (final name in names) {
        final listed = _participants.any(
          (participant) => key(participant.name.text) == key(name),
        );
        if (key(name).isEmpty || listed) continue;
        final row = _participants
            .where((participant) => participant.isBlank)
            .firstOrNull;
        if (row == null) {
          _participants.add(
            PlayEditorParticipantDraft(PlayParticipant(name: name.trim())),
          );
        } else {
          row.name.text = name.trim();
        }
      }
    });
  }

  void _addMe() => _addPeople([widget.store.profileName]);

  /// Saves the named players, in their order, as a group for next time.
  Future<void> _saveGroup() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final members = [
      for (final participant in _participants)
        if (participant.name.text.trim() case final name when name.isNotEmpty)
          name,
    ];
    final group = await showDialog<PlayerGroup>(
      context: context,
      builder: (context) =>
          PlayerGroupDialog(store: widget.store, initialMembers: members),
    );
    if (group != null && messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.playGroupSaved(group.name))),
      );
    }
  }

  void _selectPlayerCount(int count) {
    setState(() {
      while (_participants.length < count) {
        _participants.add(PlayEditorParticipantDraft());
      }
    });
  }

  /// The rows' order is the play's leaderboard.
  void _reorderParticipant(int oldIndex, int newIndex) {
    setState(() {
      _participants.insert(newIndex, _participants.removeAt(oldIndex));
    });
  }

  /// Winners and "nobody won" replace each other.
  void _toggleWinner(PlayEditorParticipantDraft participant) {
    setState(() {
      participant.won = !participant.won;
      if (participant.won) _nobodyWon = false;
    });
  }

  void _setNobodyWon(bool nobodyWon) {
    setState(() {
      _nobodyWon = nobodyWon;
      if (nobodyWon) {
        for (final participant in _participants) {
          participant.won = false;
        }
      }
    });
  }

  void _removeLegacyOutcome() {
    setState(() => _legacyOutcome = PlayOutcome.unrecorded);
  }

  /// Whether this edit records its own result, replacing an earlier one.
  bool get _resultMarked =>
      _nobodyWon || _participants.any((participant) => participant.won);

  void _removeParticipant(PlayEditorParticipantDraft participant) {
    setState(() => _participants.remove(participant));
    // The removed row can remain mounted until this frame is rebuilt.
    WidgetsBinding.instance.addPostFrameCallback((_) => participant.dispose());
  }

  Future<void> _pickPhotos({bool recovered = false}) async {
    if (_saving || _photoBusy) return;
    setState(() {
      _pickingPhotos = true;
      _photoError = false;
    });
    try {
      final photos = await (recovered
          ? PlayPhotoPicker.takeRecoveredPhotos()
          : (widget.pickPhotos ?? PlayPhotoPicker.pickPhotos)());
      if (!mounted) return;
      setState(() {
        for (final bytes in photos) {
          final id = newPlayPhotoId();
          _photoIds.add(id);
          _newPhotos[id] = bytes;
        }
        if (recovered) _hasRecoveredPhotos = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _photoError = true);
    } finally {
      if (mounted) setState(() => _pickingPhotos = false);
    }
  }

  void _removePhoto(String id) {
    setState(() {
      _photoIds.remove(id);
      _newPhotos.remove(id);
    });
  }

  Future<void> _save() async {
    if (_saving || _photoBusy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final namedRows = _participants.lastIndexWhere((row) => !row.isBlank) + 1;
    var saved = false;
    try {
      saved = await widget.store.savePlay(
        GamePlay(
          id: widget.play?.id,
          gameId: widget.game.id,
          date: _date,
          playerCount: _participants.isEmpty ? null : _participants.length,
          participants: [
            for (final participant in _participants.take(namedRows))
              participant.toParticipant(),
          ],
          photoIds: List<String>.of(_photoIds),
          durationMinutes: int.tryParse(_duration.text.trim()),
          nobodyWon: _nobodyWon,
          legacyOutcome: _resultMarked
              ? PlayOutcome.unrecorded
              : _legacyOutcome,
          notes: _notes.text.trim(),
          // An imported play stays linked to the friend's play.
          sharedId: widget.play?.sharedId,
        ),
        newPhotos: Map<String, Uint8List>.of(_newPhotos),
      );
    } catch (_) {
      // Keep every draft attachment and field available for a retry.
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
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
      widget.play == null ? l10n.detailLogPlay : l10n.playEditTitle,
    );
    final saveLabel = Text(_saving ? l10n.detailSaving : l10n.detailSavePlay);
    final onSave = _saving || _photoBusy ? null : _save;
    final onCancel = _saving || _pickingPhotos
        ? null
        : () => Navigator.of(context).pop();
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
      canPop: !_saving && !_pickingPhotos,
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
                FilledButton.icon(
                  onPressed: onSave,
                  icon: const Icon(Icons.check),
                  label: saveLabel,
                ),
              ],
            ),
    );
  }

  List<Widget> _fields(BuildContext context, AppLocalizations l10n) {
    final textTheme = Theme.of(context).textTheme;
    final photosLocked = _saving || _photoBusy;
    // An earlier single result stays until this edit marks a new one.
    final earlier = _resultMarked
        ? null
        : _legacyOutcomeLabel(l10n, _legacyOutcome);
    return [
      Text(widget.game.title, style: textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(l10n.detailLogPlayHint, style: textTheme.bodySmall),
      _SectionTitle(l10n.playSectionWhen),
      Text(l10n.detailPlayDate),
      const SizedBox(height: 4),
      OutlinedButton.icon(
        onPressed: _saving ? null : _pickDate,
        icon: const Icon(Icons.calendar_today_outlined),
        label: Text(MaterialLocalizations.of(context).formatFullDate(_date)),
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _duration,
        enabled: !_saving,
        decoration: InputDecoration(labelText: l10n.detailDurationOptional),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textInputAction: TextInputAction.next,
        validator: _validateNumber,
      ),
      _SectionTitle(l10n.playSectionPlayers),
      PlayEditorPlayers(
        participants: _participants,
        suggestions: _knownNames,
        profileName: widget.store.profileName,
        people: widget.store.people,
        groups: widget.store.groups,
        minPlayers: widget.game.minPlayers,
        maxPlayers: widget.game.maxPlayers,
        enabled: !_saving,
        onAdd: _addParticipant,
        onAddMe: _addMe,
        onAddPeople: _addPeople,
        onSaveGroup: _saveGroup,
        onRemove: _removeParticipant,
        onToggleWinner: _toggleWinner,
        onReorder: _reorderParticipant,
        onCountSelected: _selectPlayerCount,
      ),
      _SectionTitle(l10n.playSectionResult),
      Text(
        _participants.isEmpty ? l10n.playResultNoPlayers : l10n.playResultHint,
        style: textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilterChip(
          label: Text(l10n.playNobodyWon),
          selected: _nobodyWon,
          onSelected: _saving ? null : _setNobodyWon,
        ),
      ),
      if (earlier != null) ...[
        const SizedBox(height: 8),
        Text(l10n.playEarlierResult(earlier), style: textTheme.bodySmall),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _saving ? null : _removeLegacyOutcome,
            child: Text(l10n.playEarlierResultRemove),
          ),
        ),
      ],
      _SectionTitle(l10n.playSectionNotes),
      TextFormField(
        controller: _notes,
        enabled: !_saving,
        decoration: InputDecoration(
          labelText: l10n.detailNotesOptional,
          alignLabelWithHint: true,
        ),
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        keyboardType: TextInputType.multiline,
      ),
      const SizedBox(height: 16),
      if (_photoIds.isNotEmpty) ...[
        Text(l10n.playPhotoHint, style: textTheme.bodySmall),
        const SizedBox(height: 8),
        PlayPhotoGallery(
          photoIds: _photoIds,
          storage: widget.store.photoStorage,
          newPhotos: _newPhotos,
          onRemove: photosLocked ? null : _removePhoto,
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton.icon(
        onPressed: photosLocked ? null : () => _pickPhotos(),
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(_photoBusy ? l10n.playPhotosLoading : l10n.playAddPhotos),
      ),
      if (_hasRecoveredPhotos) ...[
        const SizedBox(height: 8),
        Text(l10n.playRecoveredPhotosHint),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: photosLocked ? null : () => _pickPhotos(recovered: true),
          icon: const Icon(Icons.restore),
          label: Text(l10n.playAddRecoveredPhotos),
        ),
      ],
      if (_photoError) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.playPhotoPickError,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
      if (_storageError) ...[
        const SizedBox(height: 16),
        const StorageErrorText(),
      ],
    ];
  }
}

/// Groups the form into short, scannable parts.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
