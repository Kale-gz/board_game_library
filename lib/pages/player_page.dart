import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_stats.dart';
import 'package:my_boardgame_app/pages/play_detail_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/profile_avatar.dart';
import 'package:my_boardgame_app/widgets/stat_grid.dart';
import 'package:my_boardgame_app/widgets/text_entry_dialog.dart';

/// Someone the user plays with: the head-to-head record, how they do, and
/// the recent plays they were in. Renaming them changes every play, and a
/// name already in use merges the two players.
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.store, required this.name});

  final CollectionStore store;
  final String name;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  /// Follows renames, so the page keeps showing the same person.
  late String _name = widget.name;
  bool _saving = false;

  Future<void> _rename(PlayerStats player) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TextEntryDialog(
        title: l10n.playerRename,
        initial: player.name,
        helper: l10n.playerRenameHelper(player.plays.length),
        capitalization: TextCapitalization.words,
      ),
    );
    if (name == null || name.isEmpty || name == player.name || !mounted) {
      return;
    }
    void explain(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    // The user is found by their profile name; another player cannot
    // become them.
    final you = widget.store.profileName.trim().toLowerCase();
    if (you.isNotEmpty && name.toLowerCase() == you) {
      explain(l10n.playerRenameIsYou);
      return;
    }
    var target = name;
    final existing = PlayerStats.of(widget.store.plays, '', name);
    if (existing != null && existing.key != player.key) {
      // Two people at the same table are not one person.
      final theirs = {for (final play in existing.plays) play.id};
      if (player.plays.any((play) => theirs.contains(play.id))) {
        explain(l10n.playerMergeShared(player.name, existing.name));
        return;
      }
      final merge = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.playerMergeTitle(existing.name)),
          content: Text(l10n.playerMergeBody(player.name, existing.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.playerMergeConfirm),
            ),
          ],
        ),
      );
      if (merge != true || !mounted) return;
      // The merged player keeps the spelling already in use.
      target = existing.name;
    }
    setState(() => _saving = true);
    final saved = await widget.store.renamePlayer(player.key, target);
    if (mounted) {
      setState(() {
        _saving = false;
        if (saved) _name = target;
      });
    }
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(saved ? l10n.playerRenamed : l10n.storageError),
        ),
      );
    }
  }

  void _openPlay(GamePlay play) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'play_detail'),
        builder: (context) => PlayDetailPage(play: play, store: widget.store),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        final player = PlayerStats.of(store.plays, store.profileName, _name);
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.playerTitle),
            actions: [
              if (player != null)
                IconButton(
                  onPressed: _saving ? null : () => _rename(player),
                  tooltip: l10n.playerRename,
                  icon: const Icon(Icons.edit_outlined),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: PageContent(
            children: player == null
                ? [Text(l10n.playerNoPlays)]
                : _content(context, l10n, player),
          ),
        );
      },
    );
  }

  List<Widget> _content(
    BuildContext context,
    AppLocalizations l10n,
    PlayerStats player,
  ) {
    final theme = Theme.of(context);
    final store = widget.store;
    final topGame = switch (player.topGameId) {
      final id? => store.gameById(id),
      null => null,
    };
    final winRate = player.winRatePercent;
    final hasName = store.profileName.trim().isNotEmpty;
    final format = DateFormat.yMMMd(Localizations.localeOf(context).toString());
    return [
      Row(
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 32,
              child: Text(
                profileInitials(player.name),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    player.name,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.shelfPlays(player.plays.length),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      StatGrid(
        values: [
          (label: l10n.detailTotalPlays, value: '${player.plays.length}'),
          if (hasName)
            (
              label: l10n.playerHeadToHead,
              value: '${player.winsAgainst}–${player.lossesAgainst}',
            ),
          (
            label: l10n.playerTheirWinRate,
            value: winRate == null
                ? l10n.detailNoRecordedOutcome
                : l10n.detailPercent(winRate),
          ),
          if (topGame != null)
            (
              label: l10n.profileTopGame(player.topGamePlays),
              value: topGame.title,
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(l10n.playerHint, style: theme.textTheme.bodySmall),
      const SizedBox(height: 28),
      Semantics(
        header: true,
        child: Text(l10n.playerRecent, style: theme.textTheme.titleLarge),
      ),
      const SizedBox(height: 12),
      for (final play in player.plays.take(10))
        Padding(
          key: ValueKey(play.id),
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              onTap: () => _openPlay(play),
              leading: switch (store.gameById(play.gameId)) {
                final game? => SizedBox(
                  width: 36,
                  height: 50,
                  child: ExcludeSemantics(child: GameCover(game: game)),
                ),
                null => const Icon(Icons.casino_outlined),
              },
              title: Text(
                store.gameById(play.gameId)?.title ?? l10n.unavailableGame,
              ),
              subtitle: Text(format.format(play.date)),
              trailing: _won(play, player.key)
                  ? Icon(
                      Icons.emoji_events,
                      color: theme.colorScheme.primary,
                      semanticLabel: l10n.playWinner,
                    )
                  : null,
            ),
          ),
        ),
    ];
  }

  bool _won(GamePlay play, String key) => play.participants.any(
    (participant) =>
        participant.won && participant.name.trim().toLowerCase() == key,
  );
}
