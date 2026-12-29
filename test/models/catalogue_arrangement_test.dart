import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/catalogue_arrangement.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';

void main() {
  const quick = BoardGame.custom(
    id: 'custom-quick',
    title: 'Quick',
    minPlayers: 2,
    maxPlayers: 6,
    playMinutes: 15,
    year: 2001,
  );
  const long = BoardGame.custom(
    id: 'custom-long',
    title: 'Long',
    minPlayers: 1,
    maxPlayers: 4,
    playMinutes: 240,
    year: 2024,
  );
  const ageless = BoardGame.custom(
    id: 'custom-ageless',
    title: 'Ageless',
    minPlayers: 2,
    maxPlayers: 2,
    playMinutes: 15,
  );
  const games = [quick, long, ageless];

  List<String> titles(List<BoardGame> games) => [
    for (final game in games) game.title,
  ];

  test('sorts by title, play time or year', () {
    expect(titles(arrangeCatalogue(games, sort: CatalogueSort.title)), [
      'Ageless',
      'Long',
      'Quick',
    ]);
    // Equal play times fall back to A–Z.
    expect(titles(arrangeCatalogue(games, sort: CatalogueSort.shortest)), [
      'Ageless',
      'Quick',
      'Long',
    ]);
    // Games without a year come last.
    expect(titles(arrangeCatalogue(games, sort: CatalogueSort.newest)), [
      'Long',
      'Quick',
      'Ageless',
    ]);
  });

  test('keeps the games that match the search, filter and shelf', () {
    List<String> kept({
      String query = '',
      ShelfFilter filter = const ShelfFilter(),
      Set<String> hidden = const {},
    }) => titles(
      arrangeCatalogue(
        games,
        sort: CatalogueSort.title,
        query: query,
        filter: filter,
        hidden: hidden,
      ),
    );

    expect(kept(query: 'LON'), ['Long']);
    expect(kept(filter: const ShelfFilter(players: 5)), ['Quick']);
    expect(kept(filter: const ShelfFilter(minutes: 30)), ['Ageless', 'Quick']);
    expect(kept(hidden: {'custom-quick'}), ['Ageless', 'Long']);
  });
}
