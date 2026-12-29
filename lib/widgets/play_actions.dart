import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_share_service.dart';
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

/// Shares [play] as a link a friend can import into the app, under a short
/// summary that people without the app can read. Notes and photos stay
/// private. [origin] anchors the share popover on tablets.
Future<void> sharePlayLink(
  BuildContext context, {
  required BoardGame game,
  required GamePlay play,
  Rect? origin,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final String message;
  try {
    message = sharedPlayMessage(
      l10n,
      Localizations.localeOf(context).toString(),
      game,
      play,
    );
  } on FormatException {
    messenger.showSnackBar(SnackBar(content: Text(l10n.playShareLinkError)));
    return;
  }
  try {
    await shareText(message, origin);
  } catch (_) {
    // The share sheet could not open; there is nothing to undo.
  }
}

/// The message [sharePlayLink] sends: the game and date, the players with
/// leaderboard order, an invitation and the link.
String sharedPlayMessage(
  AppLocalizations l10n,
  String locale,
  BoardGame game,
  GamePlay play,
) {
  final numbers = NumberFormat.decimalPattern(locale)
    ..maximumFractionDigits = 3;
  final players = [
    for (final (:index, :player) in play.leaderboard)
      [
        if (player.won) '🏆',
        player.name.isEmpty ? l10n.playPlayerNumber(index + 1) : player.name,
        if (player.score case final score?) numbers.format(score),
      ].join(' '),
  ];
  return [
    '🎲 ${game.title} · ${DateFormat.yMMMd(locale).format(play.date)}',
    if (players.isNotEmpty) players.join(' · '),
    if (play.nobodyWon) l10n.playNobodyWon,
    '',
    l10n.playLinkInvite,
    SharedPlay.link(play, game).toString(),
  ].join('\n');
}

/// The area of [context]'s widget on screen, for share popovers on tablets.
Rect? shareOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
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
