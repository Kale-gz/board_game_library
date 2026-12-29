import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/catalogue_arrangement.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/custom_game_dialog.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/shelf_tonight_sheet.dart';

/// The user's own games, then the catalogue, with search, filters and sort
/// that stay at the top while the games scroll. Each card puts its game on
/// the shelf or takes it off. New games of the user's own are created here,
/// or from a search that finds nothing.
class CataloguePage extends StatefulWidget {
  const CataloguePage({super.key, required this.store, required this.onGame});

  final CollectionStore store;
  final ValueChanged<BoardGame> onGame;

  @override
  State<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends State<CataloguePage> {
  final _search = TextEditingController();
  String _query = '';
  // Sorting and filtering last for the session; they are not saved.
  var _sort = CatalogueSort.title;
  var _filter = const ShelfFilter();
  bool _hideOwned = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Opens the form for a new game, named as the search if there is one,
  /// then opens the saved game (or the catalogue game chosen instead).
  Future<void> _create() async {
    final game = await showCustomGameDialog(
      context,
      store: widget.store,
      initialTitle: _query,
    );
    if (game != null && mounted) widget.onGame(game);
  }

  Future<void> _chooseFilter() async {
    final l10n = AppLocalizations.of(context);
    final filter = await showModalBottomSheet<ShelfFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) =>
          ShelfTonightSheet(initial: _filter, title: l10n.catalogueFilterTitle),
    );
    if (filter != null && mounted) setState(() => _filter = filter);
  }

  void _clearAll() {
    _search.clear();
    setState(() {
      _query = '';
      _filter = const ShelfFilter();
      _hideOwned = false;
    });
  }

  /// Puts [game] on the shelf or takes it off, and offers Undo. Undoing a
  /// removal puts the game back in its place on the shelf.
  Future<void> _toggleShelf(BoardGame game) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Screen reader users keep Undo until they dismiss it.
    final persist = MediaQuery.accessibleNavigationOf(context);
    final store = widget.store;
    final wasOwned = store.owns(game.id);
    final index = store.ownedIds.indexOf(game.id);
    final changed = await store.toggleOwned(game.id);
    if (!messenger.mounted) return;
    messenger.hideCurrentSnackBar();
    if (!changed) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          wasOwned
              ? l10n.shelfRemoved(game.title)
              : l10n.shelfAdded(game.title),
        ),
        persist: persist,
        showCloseIcon: persist,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            final bool undone;
            if (wasOwned) {
              undone = await store.restoreOwned(game.id, index);
            } else {
              // Already off the shelf again: nothing to undo.
              undone = !store.owns(game.id) || await store.toggleOwned(game.id);
            }
            if (!undone && messenger.mounted) {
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
    final query = _query.trim();
    final hidden = _hideOwned ? store.ownedIds.toSet() : const <String>{};
    List<BoardGame> arrange(Iterable<BoardGame> games) => arrangeCatalogue(
      games,
      sort: _sort,
      query: _query,
      filter: _filter,
      hidden: hidden,
    );
    final yours = arrange(store.customGames);
    final games = arrange(boardGameCatalogue);
    final found = yours.length + games.length;
    final filtered = _filter.isActive || _hideOwned;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: CustomScrollView(
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                sliver: SliverToBoxAdapter(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.catalogue,
                      style: theme.textTheme.displaySmall,
                    ),
                  ),
                ),
              ),
              // The search and filters stay in view while the games scroll.
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: colors.surface,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _searchField(l10n, colors),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _SortButton(
                                sort: _sort,
                                onChanged: (sort) =>
                                    setState(() => _sort = sort),
                              ),
                              const SizedBox(width: 8),
                              FilterChip(
                                avatar: const Icon(Icons.tune),
                                label: Text(
                                  _filter.isActive
                                      ? _filterSummary(l10n)
                                      : l10n.catalogueFilter,
                                ),
                                selected: _filter.isActive,
                                onSelected: (_) => _chooseFilter(),
                                onDeleted: _filter.isActive
                                    ? () => setState(
                                        () => _filter = const ShelfFilter(),
                                      )
                                    : null,
                                deleteButtonTooltipMessage:
                                    l10n.shelfTonightClear,
                              ),
                              const SizedBox(width: 8),
                              FilterChip(
                                label: Text(l10n.catalogueNotOwned),
                                selected: _hideOwned,
                                onSelected: (selected) =>
                                    setState(() => _hideOwned = selected),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + bottomInset),
                sliver: SliverList.list(
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: query.isEmpty
                          ? OutlinedButton.icon(
                              onPressed: _create,
                              icon: const Icon(Icons.add_box_outlined),
                              label: Text(l10n.customGameAdd),
                            )
                          : FilledButton.tonalIcon(
                              onPressed: _create,
                              icon: const Icon(Icons.add_box_outlined),
                              label: Text(l10n.customGameCreate(query)),
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      found == 0
                          ? l10n.noSearchResults
                          : l10n.catalogueCount(found),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (found == 0 && filtered) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: _clearAll,
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          label: Text(l10n.catalogueClearFilters),
                        ),
                      ),
                    ],
                    if (yours.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _SectionHeading(l10n.customGameSection),
                      const SizedBox(height: 12),
                      _CatalogueGrid(
                        games: yours,
                        store: store,
                        onGame: widget.onGame,
                        onToggleShelf: _toggleShelf,
                      ),
                      if (games.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        _SectionHeading(l10n.customGameCatalogueSection),
                      ],
                    ],
                    if (games.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _CatalogueGrid(
                        games: games,
                        store: store,
                        onGame: widget.onGame,
                        onToggleShelf: _toggleShelf,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n, ColorScheme colors) {
    return TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      onChanged: (value) => setState(() => _query = value),
      decoration: InputDecoration(
        labelText: l10n.searchGames,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.clearSearch,
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close),
              ),
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }
}

String _sortLabel(AppLocalizations l10n, CatalogueSort sort) => switch (sort) {
  CatalogueSort.title => l10n.shelfSortTitle,
  CatalogueSort.shortest => l10n.catalogueSortShortest,
  CatalogueSort.newest => l10n.catalogueSortNewest,
};

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final CatalogueSort sort;
  final ValueChanged<CatalogueSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<CatalogueSort>(
      initialValue: sort,
      tooltip: l10n.shelfSort,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final option in CatalogueSort.values)
          PopupMenuItem(value: option, child: Text(_sortLabel(l10n, option))),
      ],
      child: Chip(
        avatar: const Icon(Icons.sort),
        label: Text(_sortLabel(l10n, sort)),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Game cards, two or three across, or one with large text on a phone.
class _CatalogueGrid extends StatelessWidget {
  const _CatalogueGrid({
    required this.games,
    required this.store,
    required this.onGame,
    required this.onToggleShelf,
  });

  final List<BoardGame> games;
  final CollectionStore store;
  final ValueChanged<BoardGame> onGame;
  final ValueChanged<BoardGame> onToggleShelf;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
        final width = constraints.maxWidth;
        final columns = largeText && width < 400 ? 1 : (width >= 520 ? 3 : 2);
        final cardWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final game in games)
              SizedBox(
                width: cardWidth,
                child: _CatalogueCard(
                  game: game,
                  onTap: () => onGame(game),
                  owned: store.owns(game.id),
                  onToggleShelf: () => onToggleShelf(game),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CatalogueCard extends StatelessWidget {
  const _CatalogueCard({
    required this.game,
    required this.onTap,
    required this.owned,
    required this.onToggleShelf,
  });

  final BoardGame game;
  final VoidCallback onTap;
  final bool owned;
  final VoidCallback onToggleShelf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final playerRange = game.minPlayers == game.maxPlayers
        ? game.minPlayers.toString()
        : '${game.minPlayers}–${game.maxPlayers}';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: GameCover(game: game),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 2,
                      end: 2,
                      // Selected shows the game is on the shelf.
                      child: IconButton.filledTonal(
                        onPressed: onToggleShelf,
                        isSelected: owned,
                        tooltip: owned
                            ? l10n.catalogueRemoveFromShelf(game.title)
                            : l10n.catalogueAddToShelf(game.title),
                        icon: const Icon(Icons.add),
                        selectedIcon: const Icon(Icons.check),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                game.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                l10n.catalogueFacts(playerRange, game.playMinutes),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
