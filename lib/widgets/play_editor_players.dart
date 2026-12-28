import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';

/// One editable player row. Every row counts as a player; the name, score
/// and win stay optional.
class PlayEditorParticipantDraft {
  PlayEditorParticipantDraft([PlayParticipant? participant])
    : name = TextEditingController(text: participant?.name),
      score = TextEditingController(text: participant?.score?.toString()),
      won = participant?.won ?? false;

  final TextEditingController name;
  final TextEditingController score;
  final nameFocus = FocusNode();
  bool won;

  bool get isBlank =>
      !won && name.text.trim().isEmpty && score.text.trim().isEmpty;

  PlayParticipant toParticipant() => PlayParticipant(
    name: name.text.trim(),
    score: parsePlayEditorScore(score.text),
    won: won,
  );

  void dispose() {
    name.dispose();
    score.dispose();
    nameFocus.dispose();
  }
}

num? parsePlayEditorScore(String value) {
  final number = num.tryParse(value.trim().replaceAll(',', '.'));
  return number != null && number.isFinite ? number : null;
}

/// The number of rows is the player count. Without rows, shortcuts for the
/// game's player range add that many blank rows in one tap. A trophy on each
/// row marks the winners.
class PlayEditorPlayers extends StatelessWidget {
  const PlayEditorPlayers({
    super.key,
    required this.participants,
    required this.suggestions,
    required this.minPlayers,
    required this.maxPlayers,
    required this.enabled,
    required this.onAdd,
    required this.onRemove,
    required this.onToggleWinner,
    required this.onCountSelected,
  });

  final List<PlayEditorParticipantDraft> participants;

  /// Names from earlier plays, most recent first.
  final List<String> suggestions;
  final int minPlayers;
  final int maxPlayers;
  final bool enabled;
  final VoidCallback onAdd;
  final ValueChanged<PlayEditorParticipantDraft> onRemove;
  final ValueChanged<PlayEditorParticipantDraft> onToggleWinner;
  final ValueChanged<int> onCountSelected;

  /// Suggestions that start with [text], leaving out names used in other rows.
  Iterable<String> _options(PlayEditorParticipantDraft row, String text) {
    final query = text.trim().toLowerCase();
    final taken = {
      for (final other in participants)
        if (other != row) other.name.text.trim().toLowerCase(),
    };
    return suggestions.where((name) {
      final candidate = name.toLowerCase();
      return candidate.startsWith(query) &&
          candidate != query &&
          !taken.contains(candidate);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (participants.isEmpty) ...[
          Text(
            l10n.playPlayerCountPrompt,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var count = minPlayers; count <= maxPlayers; count++)
                ActionChip(
                  label: Text(
                    '$count',
                    semanticsLabel: l10n.detailPlayerCount(count),
                  ),
                  onPressed: enabled ? () => onCountSelected(count) : null,
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        for (final (index, participant) in participants.indexed)
          Padding(
            key: ObjectKey(participant),
            padding: const EdgeInsets.only(bottom: 12),
            child: _PlayerRow(
              participant: participant,
              number: index + 1,
              enabled: enabled,
              options: (text) => _options(participant, text),
              onRemove: () => onRemove(participant),
              onToggleWinner: () => onToggleWinner(participant),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: enabled ? onAdd : null,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: Text(l10n.playAddPlayer),
          ),
        ),
      ],
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.participant,
    required this.number,
    required this.enabled,
    required this.options,
    required this.onRemove,
    required this.onToggleWinner,
  });

  final PlayEditorParticipantDraft participant;
  final int number;
  final bool enabled;
  final Iterable<String> Function(String text) options;
  final VoidCallback onRemove;
  final VoidCallback onToggleWinner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Autocomplete<String>(
            textEditingController: participant.name,
            focusNode: participant.nameFocus,
            optionsBuilder: (value) => options(value.text),
            fieldViewBuilder: (context, controller, focusNode, _) {
              return TextFormField(
                controller: controller,
                focusNode: focusNode,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: l10n.playPlayerNumber(number),
                  hintText: l10n.playPlayerNameOptional,
                ),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 96,
          child: TextFormField(
            controller: participant.score,
            enabled: enabled,
            decoration: InputDecoration(
              label: Text(
                l10n.playPlayerScore,
                semanticsLabel: l10n.playPlayerScoreFor(number),
              ),
              errorMaxLines: 3,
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
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton(
            onPressed: enabled ? onToggleWinner : null,
            // Screen readers announce whether the toggle is selected.
            isSelected: participant.won,
            tooltip: l10n.playWinnerToggle(number),
            icon: const Icon(Icons.emoji_events_outlined),
            // Material 3 already shows a selected icon in the primary colour.
            selectedIcon: const Icon(Icons.emoji_events),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton(
            onPressed: enabled ? onRemove : null,
            tooltip: l10n.playRemovePlayer(number),
            icon: const Icon(Icons.remove_circle_outline),
          ),
        ),
      ],
    );
  }
}
