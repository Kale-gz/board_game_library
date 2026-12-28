import 'package:flutter/material.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

final _gamesById = {for (final game in boardGameCatalogue) game.id: game};

class PlayLogPage extends StatelessWidget {
  const PlayLogPage({
    super.key,
    required this.plays,
    required this.onBrowse,
    required this.onGame,
  });

  final List<GamePlay> plays;
  final VoidCallback onBrowse;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateFormat = MaterialLocalizations.of(context);
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.playLogTitle, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.playCount(plays.length),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (plays.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.event_note_rounded,
                    size: 36,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.emptyLog,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.emptyLogBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonal(
                    onPressed: onBrowse,
                    child: Text(l10n.browseCatalogue),
                  ),
                ],
              ),
            ),
          )
        else
          for (final play in plays)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: _PlayLogTile(
                  game: _gamesById[play.gameId],
                  date: dateFormat.formatMediumDate(play.date),
                  onGame: onGame,
                ),
              ),
            ),
      ],
    );
  }
}

class _PlayLogTile extends StatelessWidget {
  const _PlayLogTile({
    required this.game,
    required this.date,
    required this.onGame,
  });

  final BoardGame? game;
  final String date;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    final game = this.game;
    final l10n = AppLocalizations.of(context);
    return ListTile(
      onTap: game == null ? null : () => onGame(game),
      leading: game == null
          ? const Icon(Icons.casino_outlined)
          : SizedBox.square(dimension: 44, child: GameCover(game: game)),
      title: Text(game?.title ?? l10n.unavailableGame),
      subtitle: Text(date),
      trailing: game == null ? null : const Icon(Icons.chevron_right),
    );
  }
}
