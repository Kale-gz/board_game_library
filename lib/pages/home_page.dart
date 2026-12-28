import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/catalogue_page.dart';
import 'package:my_boardgame_app/pages/game_detail_page.dart';
import 'package:my_boardgame_app/pages/play_detail_page.dart';
import 'package:my_boardgame_app/pages/play_log_page.dart';
import 'package:my_boardgame_app/pages/settings_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_shelf.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});

  final CollectionStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _destination = 0;

  void _select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _destination = index);
  }

  void _openGame(BoardGame game) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'game_detail'),
        builder: (context) => GameDetailPage(game: game, store: widget.store),
      ),
    );
  }

  void _openPlay(GamePlay play) {
    FocusManager.instance.primaryFocus?.unfocus();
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 18,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.casino_outlined,
                color: colors.onPrimary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                l10n.appTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.settings,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'settings'),
                builder: (context) => SettingsPage(store: store),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final owned = boardGameCatalogue
              .where((game) => store.owns(game.id))
              .toList();
          return IndexedStack(
            index: _destination,
            children: [
              _ShelfPage(
                games: owned,
                onBrowse: () => _select(1),
                onGame: _openGame,
              ),
              CataloguePage(store: store, onGame: _openGame),
              PlayLogPage(
                store: store,
                onBrowse: () => _select(1),
                onPlay: _openPlay,
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destination,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.view_agenda_outlined),
            selectedIcon: const Icon(Icons.view_agenda_rounded),
            label: l10n.shelf,
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: l10n.catalogue,
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_today_outlined),
            selectedIcon: const Icon(Icons.calendar_today),
            label: l10n.playLog,
          ),
        ],
      ),
    );
  }
}

class _ShelfPage extends StatelessWidget {
  const _ShelfPage({
    required this.games,
    required this.onBrowse,
    required this.onGame,
  });

  final List<BoardGame> games;
  final VoidCallback onBrowse;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.myShelf, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.shelfCount(games.length),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (games.isNotEmpty)
              IconButton.filledTonal(
                tooltip: l10n.browseCatalogue,
                onPressed: onBrowse,
                icon: const Icon(Icons.add),
              ),
          ],
        ),
        const SizedBox(height: 20),
        GameShelf(games: games, onGame: onGame),
        if (games.isEmpty) ...[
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
              onPressed: onBrowse,
              icon: const Icon(Icons.add),
              label: Text(l10n.browseCatalogue),
            ),
          ),
        ],
      ],
    );
  }
}
