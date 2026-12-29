import 'package:my_boardgame_app/models/game_play.dart';

String _key(String name) => name.trim().toLowerCase();

/// How someone the user plays with has done, matched by name without regard
/// to case. The user is the player called by their profile name.
class PlayerStats {
  const PlayerStats._({
    required this.key,
    required this.name,
    required this.plays,
    required this.winsAgainst,
    required this.lossesAgainst,
    required this.wins,
    required this.results,
    required this.topGameId,
    required this.topGamePlays,
  });

  /// Everyone named in [plays] except the user, most plays first; equals
  /// keep the most recently seen first. [plays] are newest first.
  static List<PlayerStats> all(List<GamePlay> plays, String profileName) {
    final you = _key(profileName);
    final keys = <String>{
      for (final play in plays)
        for (final player in play.participants)
          if (_key(player.name) case final key when key.isNotEmpty)
            if (key != you) key,
    };
    final players = [for (final key in keys) ?_build(plays, you, key)];
    final ranked = [...players.indexed]
      ..sort((a, b) {
        final byPlays = b.$2.plays.length.compareTo(a.$2.plays.length);
        return byPlays != 0 ? byPlays : a.$1.compareTo(b.$1);
      });
    return [for (final (_, player) in ranked) player];
  }

  /// The player called [name], or null when no play lists them.
  static PlayerStats? of(
    List<GamePlay> plays,
    String profileName,
    String name,
  ) => _build(plays, _key(profileName), _key(name));

  static PlayerStats? _build(List<GamePlay> plays, String you, String key) {
    if (key.isEmpty) return null;
    String? name;
    final shared = <GamePlay>[];
    final games = <String, int>{};
    var winsAgainst = 0;
    var lossesAgainst = 0;
    var wins = 0;
    var results = 0;
    for (final play in plays) {
      final theirs = [
        for (final player in play.participants)
          if (_key(player.name) == key) player,
      ];
      if (theirs.isEmpty) continue;
      name ??= theirs.first.name.trim();
      shared.add(play);
      games.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
      if (!play.hasWinners && !play.nobodyWon) continue;
      final theyWon = theirs.any((player) => player.won);
      results++;
      if (theyWon) wins++;
      if (you.isEmpty || you == key) continue;
      final yours = [
        for (final player in play.participants)
          if (_key(player.name) == you) player,
      ];
      if (yours.isEmpty) continue;
      final youWon = yours.any((player) => player.won);
      // A win the two shared, or a loss to someone else, counts for neither.
      if (youWon && !theyWon) winsAgainst++;
      if (theyWon && !youWon) lossesAgainst++;
    }
    if (name == null) return null;
    MapEntry<String, int>? topGame;
    for (final entry in games.entries) {
      if (topGame == null || entry.value > topGame.value) topGame = entry;
    }
    return PlayerStats._(
      key: key,
      name: name,
      plays: shared,
      winsAgainst: winsAgainst,
      lossesAgainst: lossesAgainst,
      wins: wins,
      results: results,
      topGameId: topGame?.key,
      topGamePlays: topGame?.value ?? 0,
    );
  }

  /// The name, lowercase and without surrounding spaces.
  final String key;

  /// The newest spelling of the name.
  final String name;

  /// The plays that list this player, newest first.
  final List<GamePlay> plays;

  /// The user's wins and losses in plays they were both in, with a result.
  final int winsAgainst;
  final int lossesAgainst;

  /// This player's wins, out of [results] plays with a result marked.
  final int wins;
  final int results;

  /// The game this player was in most often; ties go to the most recent.
  final String? topGameId;
  final int topGamePlays;

  DateTime get lastPlayed => plays.first.date;

  int? get winRatePercent =>
      results == 0 ? null : (wins * 100 / results).round();
}
