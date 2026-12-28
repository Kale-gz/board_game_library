import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';

/// How the shelf orders its games.
enum ShelfSort { title, recentlyAdded, mostPlayed }

/// "What can we play tonight?": games for [players] people that fit in
/// [minutes]. A null value leaves that criterion out.
class ShelfFilter {
  const ShelfFilter({this.players, this.minutes});

  final int? players;
  final int? minutes;

  bool get isActive => players != null || minutes != null;

  bool fits(BoardGame game) {
    final players = this.players;
    final minutes = this.minutes;
    final playerCountFits =
        players == null ||
        (game.minPlayers <= players && players <= game.maxPlayers);
    return playerCountFits && (minutes == null || game.playMinutes <= minutes);
  }
}

/// The [owned] games (oldest addition first) that pass [filter], in [sort]
/// order. [playCounts] maps game IDs to the number of logged plays.
List<BoardGame> arrangeShelf({
  required List<BoardGame> owned,
  required ShelfSort sort,
  ShelfFilter filter = const ShelfFilter(),
  Map<String, int> playCounts = const {},
}) {
  final games = [
    for (final game in owned)
      if (filter.fits(game)) game,
  ];
  int byTitle(BoardGame a, BoardGame b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());
  switch (sort) {
    case ShelfSort.title:
      games.sort(byTitle);
    case ShelfSort.recentlyAdded:
      return games.reversed.toList();
    case ShelfSort.mostPlayed:
      games.sort((a, b) {
        final plays = (playCounts[b.id] ?? 0).compareTo(playCounts[a.id] ?? 0);
        return plays != 0 ? plays : byTitle(a, b);
      });
  }
  return games;
}

/// How often each game was played, and when it was last played.
class ShelfPlayStats {
  ShelfPlayStats.of(Iterable<GamePlay> plays) {
    for (final play in plays) {
      _counts.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
      final last = _lastPlayed[play.gameId];
      if (last == null || play.date.isAfter(last)) {
        _lastPlayed[play.gameId] = play.date;
      }
    }
  }

  /// A game not played for this long counts as forgotten on the shelf.
  static const dormantAfter = Duration(days: 182);

  final _counts = <String, int>{};
  final _lastPlayed = <String, DateTime>{};

  Map<String, int> get counts => Map.unmodifiable(_counts);

  int count(String gameId) => _counts[gameId] ?? 0;

  DateTime? lastPlayed(String gameId) => _lastPlayed[gameId];

  /// Played before, but not in the last six months. A game that was never
  /// played is new rather than forgotten.
  bool isDormant(String gameId, DateTime now) {
    final last = _lastPlayed[gameId];
    return last != null && now.difference(last) > dormantAfter;
  }
}
