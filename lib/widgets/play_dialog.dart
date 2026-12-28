import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_picker.dart';
import 'package:my_boardgame_app/widgets/play_editor_players.dart';
import 'package:my_boardgame_app/widgets/play_photo_gallery.dart';
import 'package:my_boardgame_app/widgets/storage_error_text.dart';

String playOutcomeLabel(AppLocalizations l10n, PlayOutcome outcome) {
  return switch (outcome) {
    PlayOutcome.unrecorded => l10n.detailOutcomeUnrecorded,
    PlayOutcome.win => l10n.detailOutcomeWin,
    PlayOutcome.loss => l10n.detailOutcomeLoss,
    PlayOutcome.draw => l10n.detailOutcomeDraw,
  };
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
  late final _players = TextEditingController(
    text: widget.play?.playerCount?.toString(),
  );
  late final _duration = TextEditingController(
    text: widget.play?.durationMinutes?.toString(),
  );
  late final _notes = TextEditingController(text: widget.play?.notes);
  late DateTime _date = widget.play?.date ?? DateUtils.dateOnly(DateTime.now());
  late PlayOutcome _outcome = widget.play?.outcome ?? PlayOutcome.unrecorded;
  late final _participants = [
    for (final participant in widget.play?.participants ?? <PlayParticipant>[])
      PlayEditorParticipantDraft(participant),
  ];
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
    _players.addListener(_playerCountChanged);
    if (widget.pickPhotos == null) {
      _checkingRecovery = true;
      unawaited(_checkRecoveredPhotos());
    }
  }

  void _playerCountChanged() => setState(() {});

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
    _players.removeListener(_playerCountChanged);
    _players.dispose();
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

  String? _validatePlayerCount(String? value) {
    final error = _validateNumber(value);
    if (error != null) return error;
    final count = int.tryParse(value?.trim() ?? '');
    return count != null && count < _participants.length
        ? AppLocalizations.of(context).playPlayerCountTooSmall
        : null;
  }

  void _addParticipant() {
    final count = int.tryParse(_players.text.trim());
    if (count != null && _participants.length >= count) return;
    setState(() => _participants.add(PlayEditorParticipantDraft()));
  }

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
    var saved = false;
    try {
      saved = await widget.store.savePlay(
        GamePlay(
          id: widget.play?.id,
          gameId: widget.game.id,
          date: _date,
          playerCount:
              int.tryParse(_players.text.trim()) ??
              (_participants.isEmpty ? null : _participants.length),
          participants: [
            for (final participant in _participants)
              participant.toParticipant(),
          ],
          photoIds: List<String>.of(_photoIds),
          durationMinutes: int.tryParse(_duration.text.trim()),
          outcome: _outcome,
          notes: _notes.text.trim(),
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
    final playerCount = int.tryParse(_players.text.trim());
    return PopScope(
      canPop: !_saving && !_pickingPhotos,
      child: AlertDialog(
        scrollable: true,
        title: Text(
          widget.play == null ? l10n.detailLogPlay : l10n.playEditTitle,
        ),
        content: SizedBox(
          width: 440,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.game.title),
                const SizedBox(height: 12),
                Text(
                  l10n.detailLogPlayHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Text(l10n.detailPlayDate),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    MaterialLocalizations.of(context).formatFullDate(_date),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _players,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.detailPlayersOptional,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  validator: _validatePlayerCount,
                ),
                const SizedBox(height: 16),
                PlayEditorPlayers(
                  participants: _participants,
                  enabled: !_saving,
                  canAdd:
                      playerCount == null || _participants.length < playerCount,
                  onAdd: _addParticipant,
                  onRemove: _removeParticipant,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _duration,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.detailDurationOptional,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  validator: _validateNumber,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<PlayOutcome>(
                  initialValue: _outcome,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.detailOutcomeOptional,
                  ),
                  items: PlayOutcome.values.map((outcome) {
                    return DropdownMenuItem(
                      value: outcome,
                      child: Text(playOutcomeLabel(l10n, outcome)),
                    );
                  }).toList(),
                  onChanged: _saving
                      ? null
                      : (outcome) {
                          if (outcome != null) {
                            setState(() => _outcome = outcome);
                          }
                        },
                ),
                const SizedBox(height: 16),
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
                Text(l10n.playPhotoSection),
                const SizedBox(height: 4),
                Text(
                  l10n.playPhotoHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                if (_photoIds.isNotEmpty) ...[
                  PlayPhotoGallery(
                    photoIds: _photoIds,
                    storage: widget.store.photoStorage,
                    newPhotos: _newPhotos,
                    onRemove: _saving || _photoBusy ? null : _removePhoto,
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: _saving || _photoBusy ? null : () => _pickPhotos(),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(
                    _photoBusy ? l10n.playPhotosLoading : l10n.playAddPhotos,
                  ),
                ),
                if (_hasRecoveredPhotos) ...[
                  const SizedBox(height: 8),
                  Text(l10n.playRecoveredPhotosHint),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: _saving || _photoBusy
                        ? null
                        : () => _pickPhotos(recovered: true),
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
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
                if (_storageError) ...[
                  const SizedBox(height: 16),
                  const StorageErrorText(),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving || _pickingPhotos
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            onPressed: _saving || _photoBusy ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? l10n.detailSaving : l10n.detailSavePlay),
          ),
        ],
      ),
    );
  }
}
