import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/game_search.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/custom_game_dialog.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';

/// What a game is being chosen for in [GamePickerSheet].
enum GamePickerPurpose {
  /// Every game, the ones on the shelf first.
  logPlay,

  /// Only the games that are not on the shelf yet.
  addToShelf,
}

/// Chooses a game, with search. For a new play the shelf comes first, most
/// recently played at the top, then the rest of the games. A search can
/// also create a new game of the user's own. Closes with the chosen game.
class GamePickerSheet extends StatefulWidget {
  const GamePickerSheet({
    super.key,
    required this.store,
    this.purpose = GamePickerPurpose.logPlay,
  });

  final CollectionStore store;
  final GamePickerPurpose purpose;

  @override
  State<GamePickerSheet> createState() => _GamePickerSheetState();
}

class _GamePickerSheetState extends State<GamePickerSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<BoardGame> _shelfGames() {
    final store = widget.store;
    final stats = ShelfPlayStats.of(store.plays);
    final games = [
      for (final id in store.ownedIds)
        if (store.gameById(id) case final game?)
          if (gameMatchesSearch(game, _query)) game,
    ];
    // Most recently played first; games never played follow, A–Z.
    games.sort((a, b) {
      final lastA = stats.lastPlayed(a.id);
      final lastB = stats.lastPlayed(b.id);
      if (lastA != lastB) {
        if (lastA == null) return 1;
        if (lastB == null) return -1;
        return lastB.compareTo(lastA);
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return games;
  }

  /// Creates a game called as the search, then closes with it. When adding
  /// to the shelf, the caller puts the new game there.
  Future<void> _create() async {
    final navigator = Navigator.of(context);
    final game = await showCustomGameDialog(
      context,
      store: widget.store,
      initialTitle: _query,
      offerShelf: widget.purpose == GamePickerPurpose.logPlay,
    );
    if (game != null && navigator.mounted) navigator.pop(game);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final store = widget.store;
    final adding = widget.purpose == GamePickerPurpose.addToShelf;
    final query = _query.trim();
    final shelf = adding ? const <BoardGame>[] : _shelfGames();
    final others = [
      for (final game in store.allGames)
        if (!store.owns(game.id) && gameMatchesSearch(game, _query)) game,
    ];
    void pick(BoardGame game) => Navigator.of(context).pop(game);

    return Padding(
      // Keeps the search field above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      adding ? l10n.addGameTitle : l10n.detailLogPlay,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      adding ? l10n.addGameHint : l10n.gamePickerHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        labelText: l10n.searchGames,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    if (shelf.isNotEmpty) ...[
                      _SectionLabel(l10n.onYourShelf),
                      for (final game in shelf)
                        _GameTile(game: game, onTap: () => pick(game)),
                    ],
                    if (others.isNotEmpty) ...[
                      if (!adding) _SectionLabel(l10n.gamePickerAllGames),
                      for (final game in others)
                        _GameTile(game: game, onTap: () => pick(game)),
                    ],
                    if (shelf.isEmpty && others.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          adding && query.isEmpty
                              ? l10n.addGameAllOwned
                              : l10n.noSearchResults,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (query.isNotEmpty)
                      ListTile(
                        onTap: _create,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 24,
                        ),
                        leading: const SizedBox(
                          width: 36,
                          child: Icon(Icons.add_box_outlined),
                        ),
                        title: Text(l10n.customGameCreate(query)),
                        subtitle: Text(l10n.customGameCreateHint),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({required this.game, required this.onTap});

  final BoardGame game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final players = game.minPlayers == game.maxPlayers
        ? '${game.minPlayers}'
        : '${game.minPlayers}–${game.maxPlayers}';
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: SizedBox(
        width: 36,
        height: 50,
        child: ExcludeSemantics(child: GameCover(game: game)),
      ),
      title: Text(game.title),
      subtitle: Text(l10n.catalogueFacts(players, game.playMinutes)),
    );
  }
}
