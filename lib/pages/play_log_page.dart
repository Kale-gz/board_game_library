import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/play_menu_button.dart';
import 'package:my_boardgame_app/widgets/play_recorded_details.dart';

class PlayLogPage extends StatelessWidget {
  const PlayLogPage({
    super.key,
    required this.store,
    required this.onBrowse,
    required this.onPlay,
  });

  final CollectionStore store;
  final VoidCallback onBrowse;

  /// Opens the page of a play.
  final ValueChanged<GamePlay> onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final plays = store.plays;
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
              key: ValueKey(play.id),
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: _PlayLogTile(
                  play: play,
                  game: catalogueGameById(play.gameId),
                  store: store,
                  onTap: () => onPlay(play),
                ),
              ),
            ),
      ],
    );
  }
}

class _PlayLogTile extends StatelessWidget {
  const _PlayLogTile({
    required this.play,
    required this.game,
    required this.store,
    required this.onTap,
  });

  final GamePlay play;
  final BoardGame? game;
  final CollectionStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final game = this.game;
    final l10n = AppLocalizations.of(context);
    final date = MaterialLocalizations.of(context).formatMediumDate(play.date);
    final playerCount = play.playerCount;
    // The whole card opens the play; photos and the menu keep their own taps.
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: game == null
                ? const Icon(Icons.casino_outlined)
                : SizedBox.square(dimension: 44, child: GameCover(game: game)),
            title: Text(game?.title ?? l10n.unavailableGame),
            subtitle: Text(
              playerCount == null
                  ? date
                  : '$date · ${l10n.detailPlayerCount(playerCount)}',
            ),
            trailing: PlayMenuButton(play: play, game: game, store: store),
          ),
          PlayRecordedDetails(
            play: play,
            photoStorage: store.photoStorage,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          ),
        ],
      ),
    );
  }
}
