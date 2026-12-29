import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_share_preview.dart';

/// Opens the editor for an existing play.
Future<void> editPlay(
  BuildContext context, {
  required BoardGame game,
  required GamePlay play,
  required CollectionStore store,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => PlayDialog(game: game, store: store, play: play),
  );
}

/// Opens the share preview for a play.
Future<void> sharePlay(
  BuildContext context, {
  required BoardGame game,
  required GamePlay play,
  required CollectionStore store,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => PlaySharePreview(
      game: game,
      play: play,
      photoStorage: store.photoStorage,
    ),
  );
}

/// Deletes [play] and offers Undo in a snack bar; its photos are discarded
/// once Undo is no longer possible. Returns false, after telling the user, if
/// the play could not be deleted.
Future<bool> deletePlayWithUndo(
  BuildContext context, {
  required GamePlay play,
  required CollectionStore store,
}) async {
  // Captured first: deleting the play can remove the caller from the tree.
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // Screen reader users keep Undo until they dismiss it.
  final persist = MediaQuery.accessibleNavigationOf(context);
  final index = store.plays.indexWhere((saved) => saved.id == play.id);
  if (!await store.deletePlay(play.id)) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
    return false;
  }
  if (!messenger.mounted) {
    await store.discardUnreferencedPhotos(play.photoIds);
    return true;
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
            messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
          }
        },
      ),
    ),
  );
  unawaited(_discardPhotosUnlessRestored(store, play, snackbar.closed));
  return true;
}

Future<void> _discardPhotosUnlessRestored(
  CollectionStore store,
  GamePlay play,
  Future<SnackBarClosedReason> closed,
) async {
  if (await closed != SnackBarClosedReason.action) {
    await store.discardUnreferencedPhotos(play.photoIds);
  }
}
