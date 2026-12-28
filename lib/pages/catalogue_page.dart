import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _normalize(_query.trim());
    final games = boardGameCatalogue
        .where(
          (game) => [
            game.title,
            ...game.aliases,
          ].any((name) => _normalize(name).contains(query)),
        )
        .toList();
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
        const SizedBox(height: 20),
        Text(
          games.isEmpty
              ? l10n.noSearchResults
              : l10n.catalogueCount(games.length),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (games.isNotEmpty) ...[
          const SizedBox(height: 12),
          LayoutBuilder(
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
                        onTap: () => widget.onGame(game),
                        owned: widget.store.owns(game.id),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp('[àáâä]'), 'a')
      .replaceAll(RegExp('[èéêë]'), 'e')
      .replaceAll(RegExp('[ìíîï]'), 'i')
      .replaceAll(RegExp('[òóôö]'), 'o')
      .replaceAll(RegExp('[ùúûü]'), 'u');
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
