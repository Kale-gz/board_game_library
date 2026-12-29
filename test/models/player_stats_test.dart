import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_stats.dart';

void main() {
  // Newest first, as the store keeps them. The user is Ada.
  final plays = [
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      participants: const [
        PlayParticipant(name: 'Ada', won: true),
        PlayParticipant(name: 'Bruno'),
      ],
    ),
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 10),
      participants: const [
        PlayParticipant(name: 'ada'),
        PlayParticipant(name: 'bruno', won: true),
        PlayParticipant(name: 'Carla'),
      ],
    ),
    // A win the two shared counts for neither side.
    GamePlay(
      gameId: 'catan',
      date: DateTime(2026, 11, 1),
      participants: const [
        PlayParticipant(name: 'Ada', won: true),
        PlayParticipant(name: 'Bruno', won: true),
      ],
    ),
    // Without Ada there is no head-to-head.
    GamePlay(
      gameId: 'catan',
      date: DateTime(2026, 10, 1),
      participants: const [
        PlayParticipant(name: 'Bruno'),
        PlayParticipant(name: 'Carla', won: true),
      ],
    ),
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 9, 1),
      participants: const [PlayParticipant(name: 'Bruno')],
    ),
  ];

  test('lists everyone but the user, most plays first', () {
    final players = PlayerStats.all(plays, 'Ada');

    expect([for (final player in players) player.name], ['Bruno', 'Carla']);
    expect([for (final player in players) player.plays.length], [5, 2]);
    expect(players.first.lastPlayed, DateTime(2026, 12, 20));
  });

  test('works out the head-to-head and how each player does', () {
    final bruno = PlayerStats.all(plays, 'Ada').first;

    expect(bruno.key, 'bruno');
    expect(bruno.winsAgainst, 1);
    expect(bruno.lossesAgainst, 1);
    // Won 2 of the 4 plays with a result.
    expect(bruno.winRatePercent, 50);
    expect(bruno.topGameId, 'azul');
    expect(bruno.topGamePlays, 3);

    final carla = PlayerStats.of(plays, 'Ada', 'CARLA')!;
    expect(carla.winsAgainst, 0);
    expect(carla.lossesAgainst, 0);
    expect(carla.winRatePercent, 50);
    // Tied plays go to the most recent game.
    expect(carla.topGameId, 'azul');
  });

  test('without the user\'s name, lists everyone with no head-to-head', () {
    final players = PlayerStats.all(plays, '');

    expect([for (final player in players) player.name], [
      'Bruno',
      'Ada',
      'Carla',
    ]);
    expect(players.first.winsAgainst, 0);
    expect(PlayerStats.of(plays, '', 'Dario'), isNull);
  });
}
