import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/game_stats_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

/// Every game the user has played, most recently played first. Tapping one
/// opens its stats.
class StatsPage extends StatelessWidget {
  const StatsPage({super.key, required this.store});

  final CollectionStore store;

  void _open(BuildContext context, BoardGame game) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'game_stats'),
        builder: (context) => GameStatsPage(game: game, store: store),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Plays are newest first, so each game's first play is its latest.
    final latest = <String, GamePlay>{};
    final counts = <String, int>{};
    for (final play in store.plays) {
      latest.putIfAbsent(play.gameId, () => play);
      counts.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
    }
    final games = [for (final id in latest.keys) ?catalogueGameById(id)];
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.stats, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.statsIntro,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (games.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.insights_rounded, size: 36, color: colors.primary),
                  const SizedBox(height: 12),
                  Text(l10n.statsEmpty, textAlign: TextAlign.center),
                ],
              ),
            ),
          )
        else
          for (final game in games)
            Padding(
              key: ValueKey(game.id),
              padding: const EdgeInsets.only(bottom: 8),
              child: _PlayedGameTile(
                game: game,
                plays: counts[game.id]!,
                lastPlayed: latest[game.id]!.date,
                onTap: () => _open(context, game),
              ),
            ),
      ],
    );
  }
}

class _PlayedGameTile extends StatelessWidget {
  const _PlayedGameTile({
    required this.game,
    required this.plays,
    required this.lastPlayed,
    required this.onTap,
  });

  final BoardGame game;
  final int plays;
  final DateTime lastPlayed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.yMMMd(locale).format(lastPlayed);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        // The title names the game for screen readers.
        leading: SizedBox.square(
          dimension: 44,
          child: ExcludeSemantics(child: GameCover(game: game)),
        ),
        title: Text(game.title),
        subtitle: Text(
          '${l10n.shelfPlays(plays)} · ${l10n.shelfLastPlayed(date)}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
