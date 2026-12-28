import 'package:my_boardgame_app/models/game_play.dart';

/// Totals across every play, seen from the user's side. The user is the
/// player called by their profile name.
class ProfileStats {
  const ProfileStats._({
    required this.plays,
    required this.wins,
    required this.recorded,
    required this.minutes,
    required this.games,
    required this.topGameId,
    required this.topGamePlays,
    required this.topOpponent,
    required this.topOpponentPlays,
  });

  /// [plays] are newest first, as the store keeps them, so ties go to the
  /// most recent game or opponent.
  factory ProfileStats.of(List<GamePlay> plays, String name) {
    final you = name.trim().toLowerCase();
    var wins = 0;
    var recorded = 0;
    var minutes = 0;
    final gamePlays = <String, int>{};
    // Keyed by the lowercase name; the first spelling seen is the newest.
    final opponentPlays = <String, int>{};
    final opponentNames = <String, String>{};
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
      minutes += play.durationMinutes ?? 0;
      gamePlays.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
      // Opponents are the others in plays the user took part in.
      final played = play.participants.any(
        (player) => player.name.trim().toLowerCase() == you,
      );
      if (you.isEmpty || !played) continue;
      final opponents = <String>{};
      for (final player in play.participants) {
        final playerName = player.name.trim();
        final key = playerName.toLowerCase();
        if (key.isEmpty || key == you || !opponents.add(key)) continue;
        opponentNames.putIfAbsent(key, () => playerName);
        opponentPlays.update(key, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final topGame = _mostCounted(gamePlays);
    final topOpponent = _mostCounted(opponentPlays);
    return ProfileStats._(
      plays: plays.length,
      wins: wins,
      recorded: recorded,
      minutes: minutes,
      games: gamePlays.length,
      topGameId: topGame?.key,
      topGamePlays: topGame?.value ?? 0,
      topOpponent: opponentNames[topOpponent?.key],
      topOpponentPlays: topOpponent?.value ?? 0,
    );
  }

  final int plays;
  final int wins;

  /// Plays with a result for the user, which the win rate is based on.
  final int recorded;

  /// Recorded durations only.
  final int minutes;

  /// How many different games were played.
  final int games;
  final String? topGameId;
  final int topGamePlays;

  /// The name, other than the user's, found in the most plays the user is
  /// listed in. Unknown without the user's name.
  final String? topOpponent;
  final int topOpponentPlays;

  int? get winRatePercent =>
      recorded == 0 ? null : (wins * 100 / recorded).round();
}

/// The entry with the highest count; ties go to the one added first.
MapEntry<String, int>? _mostCounted(Map<String, int> counts) {
  MapEntry<String, int>? best;
  for (final entry in counts.entries) {
    if (best == null || entry.value > best.value) best = entry;
  }
  return best;
}
