import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/pages/catalogue_page.dart';
import 'package:my_boardgame_app/pages/game_detail_page.dart';
import 'package:my_boardgame_app/pages/import_play_page.dart';
import 'package:my_boardgame_app/pages/play_detail_page.dart';
import 'package:my_boardgame_app/pages/play_log_page.dart';
import 'package:my_boardgame_app/pages/profile_page.dart';
import 'package:my_boardgame_app/pages/settings_page.dart';
import 'package:my_boardgame_app/pages/shelf_page.dart';
import 'package:my_boardgame_app/pages/stats_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/create_menu_button.dart';
import 'package:my_boardgame_app/widgets/floating_navigation.dart';
import 'package:my_boardgame_app/widgets/game_picker_sheet.dart';
import 'package:my_boardgame_app/widgets/import_play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/profile_avatar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store, this.playLinks});

  final CollectionStore store;

  /// Links to shared plays that open the app; each opens the import preview.
  final Stream<Uri>? playLinks;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _destination = 0;
  StreamSubscription<Uri>? _links;
  String? _lastLink;
  DateTime? _lastLinkAt;

  @override
  void initState() {
    super.initState();
    _links = widget.playLinks?.listen(_openLink);
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  void _openLink(Uri uri) {
    final link = uri.toString();
    final now = DateTime.now();
    final last = _lastLinkAt;
    // The link that started the app can arrive twice.
    if (link == _lastLink &&
        last != null &&
        now.difference(last) < const Duration(seconds: 5)) {
      return;
    }
    _lastLink = link;
    _lastLinkAt = now;
    try {
      _showImport(SharedPlay.parse(link));
    } on FormatException {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).playImportInvalid)),
      );
    }
  }

  Future<void> _importPlay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final shared = await showDialog<SharedPlay>(
      context: context,
      builder: (context) => const ImportPlayDialog(),
    );
    if (shared != null && mounted) await _showImport(shared);
  }

  /// Shows the import preview, then the play once it is saved.
  Future<void> _showImport(SharedPlay shared) async {
    final play = await showImportPlay(
      context,
      store: widget.store,
      shared: shared,
    );
    if (play != null && mounted) _openPlay(play);
  }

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

  /// Logs a play from anywhere: first choose the game, then fill in the play.
  Future<void> _logPlay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final game = await showModalBottomSheet<BoardGame>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => GamePickerSheet(store: widget.store),
    );
    if (game == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PlayDialog(game: game, store: widget.store),
    );
  }

  /// Puts a game chosen from the catalogue on the shelf, with Undo.
  Future<void> _addGame() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final store = widget.store;
    final game = await showModalBottomSheet<BoardGame>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) =>
          GamePickerSheet(store: store, purpose: GamePickerPurpose.addToShelf),
    );
    if (game == null || !mounted) return;
    if (store.owns(game.id)) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Screen reader users keep Undo until they dismiss it.
    final persist = MediaQuery.accessibleNavigationOf(context);
    final added = await store.toggleOwned(game.id);
    if (!messenger.mounted) return;
    if (!added) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.shelfAdded(game.title)),
        persist: persist,
        showCloseIcon: persist,
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () async {
            if (!store.owns(game.id)) return;
            final undone = await store.toggleOwned(game.id);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final store = widget.store;
    return Scaffold(
      // Pages scroll behind the floating toolbar and end above it.
      extendBody: true,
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
              // The bar sits outside the part of the page that follows the
              // store, so the name listens itself and updates after a rename.
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) => Text(
                  store.libraryName.isEmpty ? l10n.myShelf : store.libraryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.profile,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: 'profile'),
                builder: (context) => ProfilePage(store: store),
              ),
            ),
            icon: ProfileAvatar(store: store, radius: 14),
          ),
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
          return IndexedStack(
            index: _destination,
            children: [
              ShelfPage(
                store: store,
                onBrowse: () => _select(1),
                onGame: _openGame,
              ),
              CataloguePage(store: store, onGame: _openGame),
              PlayLogPage(
                store: store,
                onBrowse: () => _select(1),
                onPlay: _openPlay,
              ),
              StatsPage(store: store),
            ],
          );
        },
      ),
      bottomNavigationBar: FloatingNavigation(
        selectedIndex: _destination,
        onSelected: _select,
        destinations: [
          FloatingDestination(
            icon: Icons.view_agenda_outlined,
            selectedIcon: Icons.view_agenda_rounded,
            label: l10n.shelf,
          ),
          FloatingDestination(
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            label: l10n.catalogue,
          ),
          FloatingDestination(
            icon: Icons.calendar_today_outlined,
            selectedIcon: Icons.calendar_today,
            label: l10n.playLog,
          ),
          FloatingDestination(
            icon: Icons.insights_outlined,
            selectedIcon: Icons.insights,
            label: l10n.stats,
          ),
        ],
        action: CreateMenuButton(
          onLogPlay: _logPlay,
          onAddGame: _addGame,
          onImportPlay: _importPlay,
        ),
      ),
    );
  }
}
