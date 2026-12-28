import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/profile_stats.dart';

void main() {
  // Newest first, as the store keeps them.
  final plays = [
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      durationMinutes: 40,
      participants: const [
        PlayParticipant(name: 'Ada', won: true),
        PlayParticipant(name: 'Bruno'),
      ],
    ),
    GamePlay(
      gameId: 'catan',
      date: DateTime(2026, 12, 10),
      durationMinutes: 90,
      participants: const [
        PlayParticipant(name: 'ada'),
        PlayParticipant(name: 'Carla', won: true),
      ],
    ),
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 11, 2),
      legacyOutcome: PlayOutcome.win,
    ),
    // A play the user is not listed in has no result for them, and its
    // players are not their opponents.
    GamePlay(
      gameId: 'codenames',
      date: DateTime(2026, 10, 1),
      durationMinutes: 20,
      participants: const [
        PlayParticipant(name: 'Carla'),
        PlayParticipant(name: 'Dario', won: true),
      ],
    ),
  ];

  test('sums up every play from the named player\'s point of view', () {
    final stats = ProfileStats.of(plays, 'Ada');

    expect(stats.plays, 4);
    expect(stats.wins, 2);
    expect(stats.winRatePercent, 67);
    expect(stats.minutes, 150);
    expect(stats.games, 3);
    expect(stats.topGameId, 'azul');
    expect(stats.topGamePlays, 2);
    // Bruno and Carla each played once with Ada; the more recent comes
    // first. Carla's play without Ada does not count.
    expect(stats.topOpponent, 'Bruno');
    expect(stats.topOpponentPlays, 1);
  });

  test('without a name, counts only results saved before winners', () {
    final stats = ProfileStats.of(plays, '  ');

    expect(stats.plays, 4);
    expect(stats.wins, 1);
    expect(stats.winRatePercent, 100);
    expect(stats.topOpponent, isNull);
  });

  test('has nothing to rank before the first play', () {
    final stats = ProfileStats.of(const [], 'Ada');

    expect(stats.plays, 0);
    expect(stats.winRatePercent, isNull);
    expect(stats.topGameId, isNull);
    expect(stats.topOpponent, isNull);
  });
}
