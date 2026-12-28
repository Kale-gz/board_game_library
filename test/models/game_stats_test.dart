import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/game_stats.dart';

void main() {
  // Plays of one game, newest first, as the store keeps them.
  final plays = [
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      durationMinutes: 60,
      playerCount: 4,
      participants: const [
        PlayParticipant(name: 'Ada', score: 87, won: true),
        PlayParticipant(name: 'Bruno', score: 74),
        PlayParticipant(name: 'Carla', score: 60),
        PlayParticipant(name: 'Dario', score: 50),
      ],
    ),
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 10),
      durationMinutes: 40,
      playerCount: 2,
      participants: const [
        PlayParticipant(name: 'ada', score: 55),
        PlayParticipant(name: 'Bruno', score: 70, won: true),
      ],
    ),
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 11, 2),
      playerCount: 3,
      legacyOutcome: PlayOutcome.win,
    ),
    GamePlay(gameId: 'azul', date: DateTime(2026, 10, 1), durationMinutes: 30),
    // Saved before winners existed: the loss is the user's alone.
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 9, 1),
      participants: const [
        PlayParticipant(name: 'Ada'),
        PlayParticipant(name: 'Bruno'),
      ],
      legacyOutcome: PlayOutcome.loss,
    ),
  ];

  test('works out dates, results and averages', () {
    final stats = GameStats.of(plays, 'Ada');

    expect(stats.plays, 5);
    expect(stats.firstPlayed, DateTime(2026, 9, 1));
    expect(stats.lastPlayed, DateTime(2026, 12, 20));
    expect(stats.wins, 2);
    expect(stats.winRatePercent, 50);
    expect(stats.averageMinutes, 43);
    // 60 min for 4 players and 40 min for 2: 15 and 20 min per player.
    expect(stats.averageMinutesPerPlayer, 18);
    // Without a count, the listed players are the count.
    expect(stats.averagePlayers, 2.75);
    expect(stats.totalMinutes, 130);
  });

  test('finds the best and the average winning scores', () {
    final stats = GameStats.of(plays, 'Ada');

    expect(stats.highestScore?.score, 87);
    expect(stats.highestScore?.name, 'Ada');
    expect(stats.highestScore?.date, DateTime(2026, 12, 20));
    expect(stats.averageWinningScore, 78.5);
  });

  test('ranks the players by wins, then plays', () {
    final players = GameStats.of(plays, 'Ada').players;

    expect([for (final player in players) player.name], [
      'Ada',
      'Bruno',
      'Carla',
      'Dario',
    ]);
    expect([for (final player in players) player.isYou], [
      true,
      false,
      false,
      false,
    ]);
    // The user's row matches "your win rate": it includes the play saved
    // before winners existed that lists nobody.
    expect([for (final player in players) player.plays], [4, 3, 1, 1]);
    expect([for (final player in players) player.wins], [2, 1, 0, 0]);
    // Only the user has a result in the plays saved before winners existed.
    expect([for (final player in players) player.winRatePercent], [
      50,
      50,
      0,
      0,
    ]);
  });

  test('counts an earlier single win for the user only', () {
    final players = GameStats.of([
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 5, 1),
        participants: const [
          PlayParticipant(name: 'Bruno'),
          PlayParticipant(name: 'Ada'),
        ],
        legacyOutcome: PlayOutcome.win,
      ),
    ], 'Ada').players;

    expect([for (final player in players) player.name], ['Ada', 'Bruno']);
    expect([for (final player in players) player.wins], [1, 0]);
    expect([for (final player in players) player.winRatePercent], [100, null]);
  });

  test('has no figures before the first play', () {
    final stats = GameStats.of(const [], 'Ada');

    expect(stats.plays, 0);
    expect(stats.firstPlayed, isNull);
    expect(stats.winRatePercent, isNull);
    expect(stats.averageMinutes, isNull);
    expect(stats.averageMinutesPerPlayer, isNull);
    expect(stats.averagePlayers, isNull);
    expect(stats.highestScore, isNull);
    expect(stats.averageWinningScore, isNull);
    expect(stats.players, isEmpty);
  });
}
