import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shelf_arrangement.dart';

void main() {
  final azul = catalogueGameById('azul')!;
  final catan = catalogueGameById('catan')!;
  final codenames = catalogueGameById('codenames')!;
  // In the order they were added to the shelf.
  final owned = [codenames, azul, catan];

  List<String> ids(List<BoardGame> games) => [
    for (final game in games) game.id,
  ];

  test('sorts by title, newest addition or plays', () {
    expect(ids(arrangeShelf(owned: owned, sort: ShelfSort.title)), [
      'azul',
      'catan',
      'codenames',
    ]);
    expect(ids(arrangeShelf(owned: owned, sort: ShelfSort.recentlyAdded)), [
      'catan',
      'azul',
      'codenames',
    ]);
    final mostPlayed = arrangeShelf(
      owned: owned,
      sort: ShelfSort.mostPlayed,
      playCounts: {'catan': 3, 'codenames': 3, 'azul': 1},
    );
    // Equal counts fall back to A–Z.
    expect(ids(mostPlayed), ['catan', 'codenames', 'azul']);
  });

  test('keeps only the games that fit tonight', () {
    List<String> fitting(ShelfFilter filter) => ids(
      arrangeShelf(owned: owned, sort: ShelfSort.title, filter: filter),
    );

    expect(fitting(const ShelfFilter(players: 2)), ['azul', 'codenames']);
    expect(fitting(const ShelfFilter(minutes: 45)), ['azul', 'codenames']);
    expect(fitting(const ShelfFilter(players: 4, minutes: 30)), ['codenames']);
    expect(fitting(const ShelfFilter()), ['azul', 'catan', 'codenames']);
    expect(const ShelfFilter().isActive, isFalse);
    expect(const ShelfFilter(minutes: 30).isActive, isTrue);
  });

  test('counts plays and spots games not played for months', () {
    final stats = ShelfPlayStats.of([
      GamePlay(gameId: 'azul', date: DateTime(2026, 3, 1)),
      GamePlay(gameId: 'azul', date: DateTime(2026, 11, 20)),
      GamePlay(gameId: 'catan', date: DateTime(2025, 1, 5)),
    ]);
    final now = DateTime(2026, 12, 28);

    expect(stats.count('azul'), 2);
    expect(stats.count('codenames'), 0);
    expect(stats.lastPlayed('azul'), DateTime(2026, 11, 20));
    expect(stats.isDormant('azul', now), isFalse);
    expect(stats.isDormant('catan', now), isTrue);
    // Never played is not the same as forgotten.
    expect(stats.isDormant('codenames', now), isFalse);
  });
}
