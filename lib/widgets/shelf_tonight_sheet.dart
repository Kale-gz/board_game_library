import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';

/// Picks the player count and the time available for "What can we play
/// tonight?". Closes with the chosen filter; an empty filter clears it.
class ShelfTonightSheet extends StatefulWidget {
  const ShelfTonightSheet({super.key, required this.initial, this.title});

  final ShelfFilter initial;

  /// Replaces "What can we play tonight?", as in the catalogue.
  final String? title;

  /// The catalogue's games are for one to eight players.
  static const playerCounts = [1, 2, 3, 4, 5, 6, 7, 8];
  static const minuteLimits = [30, 45, 60, 90, 120];

  @override
  State<ShelfTonightSheet> createState() => _ShelfTonightSheetState();
}

class _ShelfTonightSheetState extends State<ShelfTonightSheet> {
  late int? _players = widget.initial.players;
  late int? _minutes = widget.initial.minutes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title ?? l10n.shelfTonightTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            Text(l10n.shelfTonightPlayers, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final count in ShelfTonightSheet.playerCounts)
                  ChoiceChip(
                    label: Text(
                      '$count',
                      semanticsLabel: l10n.detailPlayerCount(count),
                    ),
                    selected: _players == count,
                    onSelected: (selected) =>
                        setState(() => _players = selected ? count : null),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(l10n.shelfTonightTime, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(l10n.shelfTonightAnyTime),
                  selected: _minutes == null,
                  onSelected: (_) => setState(() => _minutes = null),
                ),
                for (final limit in ShelfTonightSheet.minuteLimits)
                  ChoiceChip(
                    label: Text(l10n.detailMinutes(limit)),
                    selected: _minutes == limit,
                    onSelected: (selected) =>
                        setState(() => _minutes = selected ? limit : null),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pop(const ShelfFilter()),
                  child: Text(l10n.shelfTonightClear),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(ShelfFilter(players: _players, minutes: _minutes)),
                  child: Text(l10n.shelfTonightShow),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
