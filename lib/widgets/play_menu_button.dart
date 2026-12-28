import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_share_preview.dart';

enum _PlayAction { edit, share, delete }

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

  void _edit(BuildContext context, BoardGame game) {
    showDialog<void>(
      context: context,
      builder: (context) => PlayDialog(game: game, store: store, play: play),
    );
  }

  void _share(BuildContext context, BoardGame game) {
    showDialog<void>(
      context: context,
      builder: (context) => PlaySharePreview(
        game: game,
        play: play,
        photoStorage: store.photoStorage,
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    // Captured first: deleting the play removes this button from the tree.
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Screen reader users keep Undo until they dismiss it.
    final persist = MediaQuery.accessibleNavigationOf(context);
    final index = store.plays.indexWhere((saved) => saved.id == play.id);
    if (!await store.deletePlay(play.id)) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      }
      return;
    }
    if (!messenger.mounted) {
      await store.discardUnreferencedPhotos(play.photoIds);
      return;
    }
    final snackbar = messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.playDeleted),
        persist: persist,
        showCloseIcon: persist,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            if (!await store.restorePlay(play, index) && messenger.mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text(l10n.storageError)),
              );
            }
          },
        ),
      ),
    );
    if (await snackbar.closed != SnackBarClosedReason.action) {
      await store.discardUnreferencedPhotos(play.photoIds);
    }
  }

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
            if (game != null) _edit(context, game);
          case _PlayAction.share:
            if (game != null) _share(context, game);
          case _PlayAction.delete:
            _delete(context);
        }
      },
      itemBuilder: (context) => [
        if (game != null) ...[
          PopupMenuItem(value: _PlayAction.edit, child: Text(l10n.playEdit)),
          PopupMenuItem(value: _PlayAction.share, child: Text(l10n.playShare)),
        ],
        PopupMenuItem(value: _PlayAction.delete, child: Text(l10n.playDelete)),
      ],
    );
  }
}
