import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_actions.dart';

enum _PlayAction { edit, share, shareLink, delete }

/// Edit, share and delete actions for a logged play. Plays of a game that is
/// no longer in the catalogue ([game] is null) can only be deleted.
class PlayMenuButton extends StatelessWidget {
  const PlayMenuButton({
    super.key,
    required this.play,
    required this.game,
    required this.store,
  });

  final GamePlay play;
  final BoardGame? game;
  final CollectionStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = MaterialLocalizations.of(context).formatMediumDate(play.date);
    final game = this.game;
    return PopupMenuButton<_PlayAction>(
      tooltip: l10n.playOptions(game?.title ?? l10n.unavailableGame, date),
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _PlayAction.edit:
            if (game != null) {
              editPlay(context, game: game, play: play, store: store);
            }
          case _PlayAction.share:
            if (game != null) {
              sharePlay(context, game: game, play: play, store: store);
            }
          case _PlayAction.shareLink:
            if (game != null) {
              sharePlayLink(
                context,
                game: game,
                play: play,
                origin: shareOriginOf(context),
              );
            }
          case _PlayAction.delete:
            deletePlayWithUndo(context, play: play, store: store);
        }
      },
      itemBuilder: (context) => [
        if (game != null) ...[
          PopupMenuItem(value: _PlayAction.edit, child: Text(l10n.playEdit)),
          PopupMenuItem(
            value: _PlayAction.share,
            child: Text(l10n.playShareImage),
          ),
          PopupMenuItem(
            value: _PlayAction.shareLink,
            child: Text(l10n.playShareLink),
          ),
        ],
        PopupMenuItem(value: _PlayAction.delete, child: Text(l10n.playDelete)),
      ],
    );
  }
}
