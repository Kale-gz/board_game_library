import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';

void main() {
  test('shares a play as a link and reads it back from a message', () {
    final play = GamePlay(
      id: 'abc-123',
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      durationMinutes: 45,
      playerCount: 3,
      participants: const [
        PlayParticipant(name: 'Ada', score: 87, won: true),
        PlayParticipant(name: 'Bruno', score: 74.5),
        PlayParticipant(),
      ],
      photoIds: const ['photo-1'],
      notes: 'Bruno took forever again',
    );
    final link = SharedPlay.link(play, catalogueGameById('azul')!);
    expect(link.toString(), startsWith('meepleshelf://play?d='));

    final shared = SharedPlay.parse('Look at this!\n$link\nSee you soon');
    final read = shared.play;
    // Imports find the play again by the sender's ID, but never take it on.
    expect(shared.sourceId, 'abc-123');
    expect(read.id, isNot('abc-123'));
    expect(read.gameId, 'azul');
    expect(read.date, DateTime(2026, 12, 20));
    expect(read.durationMinutes, 45);
    expect(read.playerCount, 3);
    expect(
      [for (final player in read.participants) player.name],
      ['Ada', 'Bruno', ''],
    );
    expect(
      [for (final player in read.participants) player.score],
      [87, 74.5, null],
    );
    expect(
      [for (final player in read.participants) player.won],
      [true, false, false],
    );
    // Notes and photos stay with the sender.
    expect(read.notes, isEmpty);
    expect(read.photoIds, isEmpty);
    expect(shared.customGame, isNull);
  });

  test('leaves out IDs that other phones use too', () {
    // Plays saved before IDs existed got the same IDs on every phone.
    final link = SharedPlay.link(
      GamePlay(id: 'legacy-3', gameId: 'azul', date: DateTime(2025, 1, 5)),
      catalogueGameById('azul')!,
    );

    expect(SharedPlay.parse(link.toString()).sourceId, isNull);
  });

  test('will not share a play it could not read back', () {
    final play = GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      participants: [PlayParticipant(name: 'A' * 201)],
    );

    expect(
      () => SharedPlay.link(play, catalogueGameById('azul')!),
      throwsFormatException,
    );
  });

  test("carries the sender's own game", () {
    const brass = BoardGame.custom(
      id: 'custom-brass',
      title: 'Brass',
      minPlayers: 2,
      maxPlayers: 4,
      playMinutes: 120,
      year: 2018,
    );
    final link = SharedPlay.link(
      GamePlay(
        id: 'abc-124',
        gameId: brass.id,
        date: DateTime(2026, 12, 21),
        nobodyWon: true,
      ),
      brass,
    );

    final shared = SharedPlay.parse(link.toString());
    expect(shared.play.gameId, 'custom-brass');
    expect(shared.play.nobodyWon, isTrue);
    final game = shared.customGame!;
    expect(game.title, 'Brass');
    expect(
      [game.minPlayers, game.maxPlayers, game.playMinutes, game.year],
      [2, 4, 120, 2018],
    );
  });

  test('rejects links that are missing, damaged or too new', () {
    String link(Map<String, Object?> json) {
      final data = base64Url.encode(utf8.encode(jsonEncode(json)));
      return 'meepleshelf://play?d=${data.replaceAll('=', '')}';
    }

    final valid = {'v': 1, 'i': 'abc-1', 'g': 'azul', 'd': '2026-12-20'};

    expect(SharedPlay.parse(link(valid)).play.gameId, 'azul');
    // The sender's ID is optional.
    expect(SharedPlay.parse(link({...valid}..remove('i'))).sourceId, isNull);
    expect(() => SharedPlay.parse('no link here'), throwsFormatException);
    expect(
      () => SharedPlay.parse('meepleshelf://play?d=bm90IGpzb24'),
      throwsFormatException,
    );
    for (final broken in [
      {...valid, 'v': 2},
      {...valid, 'i': '../photos'},
      {...valid, 'g': 'custom-brass'},
      {...valid, 'd': 'yesterday'},
      {...valid, 'd': '2026-02-31'},
      {...valid, 'd': '1850-06-01'},
      {...valid, 'm': -5},
      {
        ...valid,
        'p': [
          ['Ada', 'lots'],
        ],
      },
      {
        ...valid,
        'p': [
          ['A' * 201, 3],
        ],
      },
      {
        ...valid,
        'p': [
          ['Ada\u202e', 3],
        ],
      },
    ]) {
      expect(
        () => SharedPlay.parse(link(broken)),
        throwsFormatException,
        reason: '$broken',
      );
    }
  });
}
