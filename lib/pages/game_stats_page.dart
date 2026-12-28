import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_stats.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/stat_grid.dart';

/// Figures for one game's plays: results, durations, scores and how each
/// player has done.
class GameStatsPage extends StatelessWidget {
  const GameStatsPage({super.key, required this.game, required this.store});

  final BoardGame game;
  final CollectionStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.statsGameTitle)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final stats = GameStats.of(
            store.playsFor(game.id),
            store.profileName,
          );
          return PageContent(
            children: [
              _Header(game: game, stats: stats),
              const SizedBox(height: 24),
              if (stats.plays == 0)
                Text(l10n.statsNoPlays)
              else
                ..._sections(context, l10n, stats),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _sections(
    BuildContext context,
    AppLocalizations l10n,
    GameStats stats,
  ) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    // More than 18 fraction digits overflow inside intl on mobile.
    final scores = NumberFormat.decimalPattern(locale)
      ..maximumFractionDigits = 3;
    final averages = NumberFormat.decimalPattern(locale)
      ..maximumFractionDigits = 1;
    final none = l10n.detailNoRecordedOutcome;
    String time(int? minutes) =>
        minutes == null ? none : formatPlayTime(l10n, minutes);
    String percent(int? value) =>
        value == null ? none : l10n.detailPercent(value);
    final averagePlayers = stats.averagePlayers;
    final highest = stats.highestScore;
    final winning = stats.averageWinningScore;
    return [
      StatGrid(
        values: [
          (label: l10n.detailTotalPlays, value: '${stats.plays}'),
          (label: l10n.statsYourWinRate, value: percent(stats.winRatePercent)),
          (label: l10n.statsAverageDuration, value: time(stats.averageMinutes)),
          (
            label: l10n.statsAveragePerPlayer,
            value: time(stats.averageMinutesPerPlayer),
          ),
          (
            label: l10n.statsAveragePlayers,
            value: averagePlayers == null
                ? none
                : averages.format(averagePlayers),
          ),
          (label: l10n.detailRecordedTime, value: time(stats.totalMinutes)),
        ],
      ),
      const SizedBox(height: 8),
      Text(l10n.statsAveragesHint, style: theme.textTheme.bodySmall),
      if (highest != null) ...[
        const SizedBox(height: 28),
        _Heading(l10n.statsScores),
        const SizedBox(height: 12),
        StatGrid(
          values: [
            (
              label: l10n.statsHighestScore(
                highest.name.isEmpty
                    ? l10n.playPlayerNumber(highest.index + 1)
                    : highest.name,
                DateFormat.yMMMd(locale).format(highest.date),
              ),
              value: scores.format(highest.score),
            ),
            if (winning != null)
              (
                label: l10n.statsAverageWinningScore,
                value: averages.format(winning),
              ),
          ],
        ),
      ],
      if (stats.players.isNotEmpty) ...[
        const SizedBox(height: 28),
        _Heading(l10n.statsPlayers),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (final player in stats.players)
                ListTile(
                  title: Text(
                    player.isYou ? l10n.statsYou(player.name) : player.name,
                  ),
                  subtitle: Text(
                    '${l10n.shelfPlays(player.plays)} · '
                    '${l10n.statsWins(player.wins)}',
                  ),
                  trailing: Text(
                    percent(player.winRatePercent),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.game, required this.stats});

  final BoardGame game;
  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final format = DateFormat.yMMMd(Localizations.localeOf(context).toString());
    final firstPlayed = stats.firstPlayed;
    final lastPlayed = stats.lastPlayed;
    final dateStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          height: 118,
          child: ExcludeSemantics(child: GameCover(game: game)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(game.title, style: theme.textTheme.headlineSmall),
              ),
              if (firstPlayed != null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.statsFirstPlayed(format.format(firstPlayed)),
                  style: dateStyle,
                ),
              ],
              if (lastPlayed != null) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.shelfLastPlayed(format.format(lastPlayed)),
                  style: dateStyle,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
