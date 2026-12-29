import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';

void main() {
  GamePlay play({
    List<PlayParticipant> participants = const [],
    bool nobodyWon = false,
    PlayOutcome legacyOutcome = PlayOutcome.unrecorded,
  }) => GamePlay(
    gameId: 'azul',
    date: DateTime(2026, 12, 20),
    participants: participants,
    nobodyWon: nobodyWon,
    legacyOutcome: legacyOutcome,
  );

  test('lists the players in the order the user put them in', () {
    final board = play(
      participants: const [
        PlayParticipant(name: 'Ada', score: 90),
        PlayParticipant(name: 'Bruno', score: 40, won: true),
        PlayParticipant(),
        PlayParticipant(name: 'Carla', score: 60),
        PlayParticipant(won: true),
      ],
    ).leaderboard;

    // The order is the leaderboard. Unnamed players are listed only when
    // they won; their row index lets the app call them "Player 5".
    expect([for (final entry in board) entry.index], [0, 1, 3, 4]);
    expect(
      [for (final entry in board) entry.player.won],
      [false, true, false, true],
    );
  });

  test('gives the result from the point of view of the named player', () {
    final match = play(
      participants: const [
        PlayParticipant(name: 'Ada', won: true),
        PlayParticipant(name: 'Bruno', won: true),
        PlayParticipant(name: 'Carla'),
      ],
    );

    expect(match.outcomeFor(' ada '), PlayOutcome.win);
    expect(match.outcomeFor('Carla'), PlayOutcome.loss);
    // Someone who did not play, or no name yet, has no result.
    expect(match.outcomeFor('Dario'), PlayOutcome.unrecorded);
    expect(match.outcomeFor(null), PlayOutcome.unrecorded);
    // Nobody winning is a loss for every player, as in a lost co-op game,
    // but only for someone found among the players.
    final lostTogether = play(
      participants: const [PlayParticipant(name: 'Ada')],
      nobodyWon: true,
    );
    expect(lostTogether.outcomeFor('Ada'), PlayOutcome.loss);
    expect(lostTogether.outcomeFor(null), PlayOutcome.unrecorded);
    // Plays saved before winners existed keep their single result.
    expect(
      play(legacyOutcome: PlayOutcome.draw).outcomeFor('Ada'),
      PlayOutcome.draw,
    );
    expect(play().outcomeFor('Ada'), PlayOutcome.unrecorded);
  });

  test('saves winners and "nobody won" and reads older plays', () {
    final saved = GamePlay.fromJson(
      play(
        participants: const [PlayParticipant(name: 'Ada', won: true)],
        nobodyWon: true,
      ).toJson(),
    );
    expect(saved.participants.single.won, isTrue);
    expect(saved.nobodyWon, isTrue);

    final older = GamePlay.fromJson({
      'id': 'old',
      'gameId': 'azul',
      'date': '2025-01-05T00:00:00.000',
      'participants': [
        {'name': 'Ada', 'score': 3},
      ],
      'outcome': 'win',
      'notes': '',
    });
    expect(older.legacyOutcome, PlayOutcome.win);
    expect(older.nobodyWon, isFalse);
    expect(older.participants.single.won, isFalse);
    // Older versions of the app still find the single result they expect.
    expect(older.toJson()['outcome'], 'win');
    expect(play().toJson().containsKey('nobodyWon'), isFalse);
  });
}
