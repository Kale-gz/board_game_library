import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/game_shelf.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/shelf_tonight_sheet.dart';

/// The games the user owns, on a wooden shelf they can sort and filter.
/// Long-pressing a game offers quick actions.
class ShelfPage extends StatefulWidget {
  const ShelfPage({
    super.key,
    required this.store,
    required this.onBrowse,
    required this.onGame,
  });

  final CollectionStore store;
  final VoidCallback onBrowse;
  final ValueChanged<BoardGame> onGame;

  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

class _ShelfPageState extends State<ShelfPage> {
  // Sorting and filtering last for the session; they are not saved.
  var _sort = ShelfSort.title;
  var _filter = const ShelfFilter();

  Future<void> _chooseFilter() async {
    final filter = await showModalBottomSheet<ShelfFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ShelfTonightSheet(initial: _filter),
    );
    if (filter != null && mounted) setState(() => _filter = filter);
  }

  void _clearFilter() => setState(() => _filter = const ShelfFilter());

  void _showActions(BoardGame game, ShelfPlayStats stats) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _GameActionsSheet(
        game: game,
        plays: stats.count(game.id),
        lastPlayed: stats.lastPlayed(game.id),
        onLogPlay: () => _logPlay(game),
        onOpen: () => widget.onGame(game),
        onRemove: () => _remove(game),
      ),
    );
  }

  void _logPlay(BoardGame game) {
    showDialog<void>(
      context: context,
      builder: (context) => PlayDialog(game: game, store: widget.store),
    );
  }

  /// Takes [game] off the shelf and offers Undo, which puts it back in its
  /// place.
  Future<void> _remove(BoardGame game) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Screen reader users keep Undo until they dismiss it.
    final persist = MediaQuery.accessibleNavigationOf(context);
    final store = widget.store;
    if (!store.owns(game.id)) return;
    final index = store.ownedIds.indexOf(game.id);
    final removed = await store.toggleOwned(game.id);
    if (!messenger.mounted) return;
    if (!removed) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.shelfRemoved(game.title)),
        persist: persist,
        showCloseIcon: persist,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            final restored = await store.restoreOwned(game.id, index);
            if (!restored && messenger.mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text(l10n.storageError)),
              );
            }
          },
        ),
      ),
    );
  }

  String _filterSummary(AppLocalizations l10n) {
    final players = _filter.players;
    final minutes = _filter.minutes;
    return [
      if (players != null) l10n.detailPlayerCount(players),
      if (minutes != null) l10n.shelfTonightUpTo(minutes),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final store = widget.store;
    final owned = [for (final id in store.ownedIds) ?catalogueGameById(id)];
    final stats = ShelfPlayStats.of(store.plays);
    final now = DateTime.now();
    final games = arrangeShelf(
      owned: owned,
      sort: _sort,
      filter: _filter,
      playCounts: stats.counts,
    );
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.myShelf,
            style: theme.textTheme.displaySmall?.copyWith(
              color: colors.primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                _filter.isActive && owned.isNotEmpty
                    ? l10n.shelfFitCount(games.length)
                    : l10n.shelfCount(owned.length),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (owned.isNotEmpty)
              FilledButton.tonalIcon(
                onPressed: widget.onBrowse,
                icon: const Icon(Icons.add),
                label: Text(l10n.addGames),
              ),
          ],
        ),
        if (owned.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _SortButton(
                sort: _sort,
                onChanged: (sort) => setState(() => _sort = sort),
              ),
              FilterChip(
                avatar: const Icon(Icons.nightlight_outlined),
                label: Text(
                  _filter.isActive ? _filterSummary(l10n) : l10n.shelfTonight,
                ),
                selected: _filter.isActive,
                onSelected: (_) => _chooseFilter(),
                onDeleted: _filter.isActive ? _clearFilter : null,
                deleteButtonTooltipMessage: l10n.shelfTonightClear,
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        if (owned.isNotEmpty && games.isEmpty)
          _NothingFits(onClear: _clearFilter)
        else
          GameShelf(
            games: games,
            onGame: widget.onGame,
            onGameMenu: (game) => _showActions(game, stats),
            playCounts: stats.counts,
            dormant: {
              for (final game in games)
                if (stats.isDormant(game.id, now)) game.id,
            },
          ),
        if (owned.isEmpty) ...[
          const SizedBox(height: 28),
          Center(
            child: Text(
              l10n.emptyShelf,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              l10n.emptyShelfBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: FilledButton.icon(
              onPressed: widget.onBrowse,
              icon: const Icon(Icons.add),
              label: Text(l10n.browseCatalogue),
            ),
          ),
        ],
      ],
    );
  }
}

String _sortLabel(AppLocalizations l10n, ShelfSort sort) => switch (sort) {
  ShelfSort.title => l10n.shelfSortTitle,
  ShelfSort.recentlyAdded => l10n.shelfSortRecent,
  ShelfSort.mostPlayed => l10n.shelfSortMostPlayed,
};

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final ShelfSort sort;
  final ValueChanged<ShelfSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<ShelfSort>(
      initialValue: sort,
      tooltip: l10n.shelfSort,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final option in ShelfSort.values)
          PopupMenuItem(value: option, child: Text(_sortLabel(l10n, option))),
      ],
      child: Chip(
        avatar: const Icon(Icons.sort),
        label: Text(_sortLabel(l10n, sort)),
      ),
    );
  }
}

class _NothingFits extends StatelessWidget {
  const _NothingFits({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(l10n.shelfNothingFits, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(onPressed: onClear, child: Text(l10n.shelfTonightClear)),
          ],
        ),
      ),
    );
  }
}

/// Quick actions for a game on the shelf, opened by a long press.
class _GameActionsSheet extends StatelessWidget {
  const _GameActionsSheet({
    required this.game,
    required this.plays,
    required this.lastPlayed,
    required this.onLogPlay,
    required this.onOpen,
    required this.onRemove,
  });

  final BoardGame game;
  final int plays;
  final DateTime? lastPlayed;
  final VoidCallback onLogPlay;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final lastPlayed = this.lastPlayed;
    final details = [
      if (plays > 0) l10n.shelfPlays(plays),
      if (lastPlayed != null)
        l10n.shelfLastPlayed(DateFormat.yMMMd(locale).format(lastPlayed)),
    ];
    // Each action first closes this sheet.
    void run(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              // The title below already names the game for screen readers.
              leading: SizedBox(
                width: 40,
                height: 56,
                child: ExcludeSemantics(child: GameCover(game: game)),
              ),
              title: Text(
                game.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: details.isEmpty ? null : Text(details.join(' · ')),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: Text(l10n.detailLogPlay),
              onTap: () => run(onLogPlay),
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new),
              title: Text(l10n.playOpenGame),
              onTap: () => run(onOpen),
            ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline),
              title: Text(l10n.detailRemoveFromShelf),
              onTap: () => run(onRemove),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
