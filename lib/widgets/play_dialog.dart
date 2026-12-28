import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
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
  });

  final BoardGame game;
  final CollectionStore store;
  final GamePlay? play;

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
  bool _saving = false;
  bool _storageError = false;

  @override
  void dispose() {
    _players.dispose();
    _duration.dispose();
    _notes.dispose();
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final saved = await widget.store.savePlay(
      GamePlay(
        id: widget.play?.id,
        gameId: widget.game.id,
        date: _date,
        playerCount: int.tryParse(_players.text.trim()),
        durationMinutes: int.tryParse(_duration.text.trim()),
        outcome: _outcome,
        notes: _notes.text.trim(),
      ),
    );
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
    return PopScope(
      canPop: !_saving,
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
                  validator: _validateNumber,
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
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? l10n.detailSaving : l10n.detailSavePlay),
          ),
        ],
      ),
    );
  }
}
