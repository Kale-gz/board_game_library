import 'package:my_boardgame_app/data/game_search.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';

/// How the catalogue orders its games.
enum CatalogueSort { title, shortest, newest }

/// The [games] that match [query] and pass [filter], leaving out the IDs in
/// [hidden] (such as the games on the shelf), in [sort] order. Equal games
/// keep A–Z, and games without a year come last when sorting by year.
List<BoardGame> arrangeCatalogue(
  Iterable<BoardGame> games, {
  required CatalogueSort sort,
  String query = '',
  ShelfFilter filter = const ShelfFilter(),
  Set<String> hidden = const {},
}) {
  final kept = [
    for (final game in games)
      if (!hidden.contains(game.id) &&
          filter.fits(game) &&
          gameMatchesSearch(game, query))
        game,
  ];
  int byTitle(BoardGame a, BoardGame b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());
  kept.sort(switch (sort) {
    CatalogueSort.title => byTitle,
    CatalogueSort.shortest => (a, b) {
      final byTime = a.playMinutes.compareTo(b.playMinutes);
      return byTime != 0 ? byTime : byTitle(a, b);
    },
    CatalogueSort.newest => (a, b) {
      final yearA = a.year ?? -1;
      final yearB = b.year ?? -1;
      return yearA != yearB ? yearB.compareTo(yearA) : byTitle(a, b);
    },
  });
  return kept;
}
