import 'package:flutter/material.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';

/// Controllers are allocated only for explicitly recorded participant rows.
class PlayEditorParticipantDraft {
  PlayEditorParticipantDraft([PlayParticipant? participant])
    : name = TextEditingController(text: participant?.name),
      score = TextEditingController(text: participant?.score?.toString());

  final TextEditingController name;
  final TextEditingController score;

  PlayParticipant toParticipant() => PlayParticipant(
    name: name.text.trim(),
    score: parsePlayEditorScore(score.text),
  );

  void dispose() {
    name.dispose();
    score.dispose();
  }
}

num? parsePlayEditorScore(String value) {
  final number = num.tryParse(value.trim().replaceAll(',', '.'));
  return number != null && number.isFinite ? number : null;
}

class PlayEditorPlayers extends StatelessWidget {
  const PlayEditorPlayers({
    super.key,
    required this.participants,
    required this.enabled,
    required this.canAdd,
    required this.onAdd,
    required this.onRemove,
  });

  final List<PlayEditorParticipantDraft> participants;
  final bool enabled;
  final bool canAdd;
  final VoidCallback onAdd;
  final ValueChanged<PlayEditorParticipantDraft> onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.playPlayerDetails),
        const SizedBox(height: 4),
        Text(
          l10n.playPlayerDetailsHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        for (final (index, participant) in participants.indexed)
          Padding(
            key: ObjectKey(participant),
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(l10n.playPlayerNumber(index + 1))),
                    IconButton(
                      onPressed: enabled ? () => onRemove(participant) : null,
                      tooltip: l10n.playRemovePlayerDetails(index + 1),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  ],
                ),
                TextFormField(
                  controller: participant.name,
                  enabled: enabled,
                  decoration: InputDecoration(
                    labelText: l10n.playPlayerNameOptional,
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: participant.score,
                  enabled: enabled,
                  decoration: InputDecoration(
                    labelText: l10n.playPlayerScoreOptional,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    return parsePlayEditorScore(value) == null
                        ? l10n.playPlayerScoreInvalid
                        : null;
                  },
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: enabled && canAdd ? onAdd : null,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text(l10n.playAddPlayerDetails),
        ),
      ],
    );
  }
}
