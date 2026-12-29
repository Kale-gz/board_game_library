import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/data/game_search.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/custom_game_dialog.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

/// The user's own games, then the catalogue, with search. New games of the
/// user's own are created here, or from a search that finds nothing.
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _query.trim();
    final yours = [
      for (final game in widget.store.customGames)
        if (gameMatchesSearch(game, _query)) game,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final games = boardGameCatalogue
        .where((game) => gameMatchesSearch(game, _query))
        .toList();
    final found = yours.length + games.length;
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.catalogue, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 16),
        TextField(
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
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 20),
        Text(
          found == 0 ? l10n.noSearchResults : l10n.catalogueCount(found),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (yours.isNotEmpty) ...[
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              l10n.customGameSection,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 12),
          _CatalogueGrid(
            games: yours,
            store: widget.store,
            onGame: widget.onGame,
          ),
          if (games.isNotEmpty) ...[
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(
                l10n.customGameCatalogueSection,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ],
        if (games.isNotEmpty) ...[
          const SizedBox(height: 12),
          _CatalogueGrid(
            games: games,
            store: widget.store,
            onGame: widget.onGame,
          ),
        ],
      ],
    );
  }
}

/// Game cards, two or three across, or one with large text on a phone.
class _CatalogueGrid extends StatelessWidget {
  const _CatalogueGrid({
    required this.games,
    required this.store,
    required this.onGame,
  });

  final List<BoardGame> games;
  final CollectionStore store;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
        final width = constraints.maxWidth;
        final columns = largeText && width < 400
            ? 1
            : (width >= 520 ? 3 : 2);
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
  });

  final BoardGame game;
  final VoidCallback onTap;
  final bool owned;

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
                    if (owned)
                      PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: Tooltip(
                          message: l10n.onYourShelf,
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: colors.secondaryContainer,
                            foregroundColor: colors.onSecondaryContainer,
                            child: const Icon(Icons.check_rounded, size: 15),
                          ),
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
