import 'package:my_boardgame_app/models/game_play.dart';

/// The best score recorded for a game. [index] is the player's row, which
/// names an unnamed player ("Player 2").
typedef HighScore = ({num score, String name, int index, DateTime date});

/// How one person has done at a game, matched by name without regard to
/// case.
class PlayerRecord {
  const PlayerRecord({
    required this.name,
    required this.isYou,
    required this.plays,
    required this.wins,
    required this.results,
  });

  /// The newest spelling of the name.
  final String name;
  final bool isYou;
  final int plays;
  final int wins;

  /// Plays with a result for this person, which the win rate is based on.
  final int results;

  int? get winRatePercent =>
      results == 0 ? null : (wins * 100 / results).round();
}

/// Figures for one game's plays. The user is the player called by their
/// profile name.
class GameStats {
  const GameStats._({
    required this.plays,
    required this.firstPlayed,
    required this.lastPlayed,
    required this.wins,
    required this.recorded,
    required this.averageMinutes,
    required this.averageMinutesPerPlayer,
    required this.averagePlayers,
    required this.totalMinutes,
    required this.highestScore,
    required this.averageWinningScore,
    required this.players,
  });

  /// [plays] are newest first, as the store keeps them, so ties go to the
  /// most recent score or player.
  factory GameStats.of(List<GamePlay> plays, String profileName) {
    final you = profileName.trim().toLowerCase();
    var wins = 0;
    var recorded = 0;
    var totalMinutes = 0;
    final durations = <int>[];
    final perPlayer = <double>[];
    final playerCounts = <int>[];
    final winningScores = <num>[];
    HighScore? highestScore;
    final records = <String, _Tally>{};
    for (final play in plays) {
      switch (play.outcomeFor(you)) {
        case PlayOutcome.unrecorded:
          break;
        case PlayOutcome.win:
          wins++;
          recorded++;
        case PlayOutcome.loss || PlayOutcome.draw:
          recorded++;
      }
      final duration = play.durationMinutes;
      // Without a count, the listed players are the count.
      final players =
          play.playerCount ??
          (play.participants.isEmpty ? null : play.participants.length);
      if (duration != null) {
        totalMinutes += duration;
        durations.add(duration);
        if (players != null && players > 0) {
          perPlayer.add(duration / players);
        }
      }
      if (players != null) playerCounts.add(players);
      final resultMarked = play.hasWinners || play.nobodyWon;
      final counted = <String>{};
      for (final (index, player) in play.participants.indexed) {
        final score = player.score;
        if (score != null) {
          if (player.won) winningScores.add(score);
          if (highestScore == null || score > highestScore.score) {
            highestScore = (
              score: score,
              name: player.name.trim(),
              index: index,
              date: play.date,
            );
          }
        }
        final name = player.name.trim();
        final key = name.toLowerCase();
        // Someone listed twice in a play still played it once.
        if (key.isEmpty || !counted.add(key)) continue;
        final tally = records.putIfAbsent(key, () => _Tally(name, key == you));
        // Results saved before winners existed are the user's alone.
        _count(
          tally,
          resultMarked || tally.isYou
              ? play.outcomeFor(name)
              : PlayOutcome.unrecorded,
        );
      }
      // A play saved before winners existed may list nobody, yet have a
      // result for the user, who keeps a journal of the games they played.
      if (you.isNotEmpty && !counted.contains(you)) {
        final outcome = play.outcomeFor(you);
        if (outcome != PlayOutcome.unrecorded) {
          final name = profileName.trim();
          _count(records.putIfAbsent(you, () => _Tally(name, true)), outcome);
        }
      }
    }
    final players = [
      for (final tally in records.values)
        PlayerRecord(
          name: tally.name,
          isYou: tally.isYou,
          plays: tally.plays,
          wins: tally.wins,
          results: tally.results,
        ),
    ];
    _rank(players);
    return GameStats._(
      plays: plays.length,
      firstPlayed: plays.isEmpty ? null : plays.last.date,
      lastPlayed: plays.isEmpty ? null : plays.first.date,
      wins: wins,
      recorded: recorded,
      averageMinutes: _average(durations)?.round(),
      averageMinutesPerPlayer: _average(perPlayer)?.round(),
      averagePlayers: _average(playerCounts)?.toDouble(),
      totalMinutes: totalMinutes,
      highestScore: highestScore,
      averageWinningScore: _average(winningScores)?.toDouble(),
      players: players,
    );
  }

  final int plays;
  final DateTime? firstPlayed;
  final DateTime? lastPlayed;

  /// The user's wins, out of [recorded] plays with a result for them.
  final int wins;
  final int recorded;

  /// Averages of the plays that recorded what they need.
  final int? averageMinutes;
  final int? averageMinutesPerPlayer;
  final double? averagePlayers;
  final int totalMinutes;
  final HighScore? highestScore;

  /// Of the players marked as winners, so it also suits games where the
  /// lowest score wins.
  final double? averageWinningScore;

  /// Most wins first, then most plays.
  final List<PlayerRecord> players;

  int? get winRatePercent =>
      recorded == 0 ? null : (wins * 100 / recorded).round();
}

/// Adds one play, with [outcome] for that person, to [tally].
void _count(_Tally tally, PlayOutcome outcome) {
  tally.plays++;
  if (outcome == PlayOutcome.unrecorded) return;
  tally.results++;
  if (outcome == PlayOutcome.win) tally.wins++;
}

/// Sorts [records] by wins, then plays. Equals keep their order, so the most
/// recently seen comes first.
void _rank(List<PlayerRecord> records) {
  final indexed = [...records.indexed];
  indexed.sort((a, b) {
    final byWins = b.$2.wins.compareTo(a.$2.wins);
    if (byWins != 0) return byWins;
    final byPlays = b.$2.plays.compareTo(a.$2.plays);
    return byPlays != 0 ? byPlays : a.$1.compareTo(b.$1);
  });
  records
    ..clear()
    ..addAll([for (final (_, record) in indexed) record]);
}

class _Tally {
  _Tally(this.name, this.isYou);

  final String name;
  final bool isYou;
  int plays = 0;
  int wins = 0;
  int results = 0;
}

num? _average(List<num> values) => values.isEmpty
    ? null
    : values.fold<num>(0, (total, value) => total + value) / values.length;
