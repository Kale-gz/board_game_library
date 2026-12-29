import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';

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
/// row marks the winners, and a "me" chip adds the user by their profile
/// name.
class PlayEditorPlayers extends StatelessWidget {
  const PlayEditorPlayers({
    super.key,
    required this.participants,
    required this.suggestions,
    required this.profileName,
    required this.people,
    required this.groups,
    required this.minPlayers,
    required this.maxPlayers,
    required this.enabled,
    required this.onAdd,
    required this.onAddMe,
    required this.onAddPeople,
    required this.onSaveGroup,
    required this.onRemove,
    required this.onToggleWinner,
    required this.onReorder,
    required this.onCountSelected,
  });

  final List<PlayEditorParticipantDraft> participants;

  /// Names from earlier plays, most recent first.
  final List<String> suggestions;

  /// The user's name, or empty when they have not set one.
  final String profileName;

  /// Everyone the user plays with, most plays first, offered as chips.
  final List<String> people;

  /// Groups of people, each added in one tap.
  final List<PlayerGroup> groups;
  final int minPlayers;
  final int maxPlayers;
  final bool enabled;
  final VoidCallback onAdd;
  final VoidCallback onAddMe;

  /// Adds the named people who are not in a row yet.
  final ValueChanged<List<String>> onAddPeople;

  /// Saves the named players as a group.
  final VoidCallback onSaveGroup;
  final ValueChanged<PlayEditorParticipantDraft> onRemove;
  final ValueChanged<PlayEditorParticipantDraft> onToggleWinner;

  /// Moves the row at the first index to the second: the rows' order is the
  /// play's leaderboard.
  final void Function(int oldIndex, int newIndex) onReorder;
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

  bool get _userListed {
    final you = profileName.trim().toLowerCase();
    return participants.any(
      (participant) => participant.name.text.trim().toLowerCase() == you,
    );
  }

  String _rowName(AppLocalizations l10n, int index) {
    final name = participants[index].name.text.trim();
    return name.isEmpty ? l10n.playPlayerNumber(index + 1) : name;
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
        if (participants.length > 1) ...[
          Text(
            l10n.playOrderHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        if (participants.isNotEmpty)
          ReorderableListView(
            shrinkWrap: true,
            // The form scrolls; the rows only move within it.
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: enabled ? onReorder : (_, _) {},
            // The row being dragged shows as a simple card, so its text
            // fields are never built twice.
            proxyDecorator: (child, index, animation) => Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                leading: const Icon(Icons.drag_indicator),
                title: Text(_rowName(l10n, index)),
              ),
            ),
            children: [
              for (final (index, participant) in participants.indexed)
                Padding(
                  key: ObjectKey(participant),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _PlayerRow(
                    participant: participant,
                    number: index + 1,
                    enabled: enabled,
                    canMove: enabled && participants.length > 1,
                    options: (text) => _options(participant, text),
                    onRemove: () => onRemove(participant),
                    onToggleWinner: () => onToggleWinner(participant),
                  ),
                ),
            ],
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: enabled ? onAdd : null,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(l10n.playAddPlayer),
            ),
            if (profileName.trim().isNotEmpty)
              // Goes away as soon as the user's name is in a row, even while
              // it is still being typed.
              ListenableBuilder(
                listenable: Listenable.merge([
                  for (final participant in participants) participant.name,
                ]),
                builder: (context, _) => _userListed
                    ? const SizedBox.shrink()
                    : ActionChip(
                        avatar: const Icon(Icons.person_outline),
                        label: Text(l10n.playAddMe),
                        onPressed: enabled ? onAddMe : null,
                      ),
              ),
          ],
        ),
        _QuickAdd(
          participants: participants,
          people: people,
          groups: groups,
          enabled: enabled,
          onAddPeople: onAddPeople,
          onSaveGroup: onSaveGroup,
        ),
      ],
    );
  }
}

/// One-tap chips for groups and people not in a row yet, and a way to save
/// the named players as a group. Follows the names as they are typed.
class _QuickAdd extends StatefulWidget {
  const _QuickAdd({
    required this.participants,
    required this.people,
    required this.groups,
    required this.enabled,
    required this.onAddPeople,
    required this.onSaveGroup,
  });

  final List<PlayEditorParticipantDraft> participants;
  final List<String> people;
  final List<PlayerGroup> groups;
  final bool enabled;
  final ValueChanged<List<String>> onAddPeople;
  final VoidCallback onSaveGroup;

  /// People chips shown before "more".
  static const shortList = 8;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  bool _showAll = false;

  static String _key(String name) => name.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        for (final participant in widget.participants) participant.name,
      ]),
      builder: (context, _) {
        final listed = {
          for (final participant in widget.participants)
            if (participant.name.text.trim().isNotEmpty)
              _key(participant.name.text),
        };
        bool missing(String name) => !listed.contains(_key(name));
        final groups = [
          for (final group in widget.groups)
            if (group.members.any(missing)) group,
        ];
        final people = widget.people.where(missing).toList();
        final hidden = _showAll ? 0 : people.length - _QuickAdd.shortList;
        final shown = hidden > 0
            ? people.take(_QuickAdd.shortList)
            : people;
        final onAdd = widget.enabled ? widget.onAddPeople : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (groups.isNotEmpty || people.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l10n.playQuickAdd,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final group in groups)
                    ActionChip(
                      avatar: const Icon(Icons.groups_outlined),
                      label: Text(group.name),
                      onPressed: onAdd == null
                          ? null
                          : () => onAdd(group.members),
                    ),
                  for (final name in shown)
                    ActionChip(
                      label: Text(name),
                      onPressed: onAdd == null ? null : () => onAdd([name]),
                    ),
                  if (hidden > 0)
                    ActionChip(
                      avatar: const Icon(Icons.expand_more),
                      label: Text(l10n.playQuickAddMore(hidden)),
                      onPressed: () => setState(() => _showAll = true),
                    ),
                ],
              ),
            ],
            if (listed.length > 1) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: widget.enabled ? widget.onSaveGroup : null,
                icon: const Icon(Icons.group_add_outlined),
                label: Text(l10n.playSaveGroup),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.participant,
    required this.number,
    required this.enabled,
    required this.canMove,
    required this.options,
    required this.onRemove,
    required this.onToggleWinner,
  });

  final PlayEditorParticipantDraft participant;

  /// The row's place in the leaderboard, from 1.
  final int number;
  final bool enabled;
  final bool canMove;
  final Iterable<String> Function(String text) options;
  final VoidCallback onRemove;
  final VoidCallback onToggleWinner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Screen readers move rows with the list's own actions instead.
        ExcludeSemantics(
          child: ReorderableDragStartListener(
            index: number - 1,
            enabled: canMove,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: 16, end: 4),
              child: Icon(
                Icons.drag_indicator,
                color: canMove
                    ? colors.onSurfaceVariant
                    : colors.onSurface.withValues(alpha: 0.38),
              ),
            ),
          ),
        ),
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
          width: 80,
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
