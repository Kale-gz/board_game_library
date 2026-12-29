import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

void main() {
  test(
    'round-trips independent plays, shelf ownership, fields and preferences',
    () async {
      String? saved;
      CollectionStore open() => CollectionStore(
        read: () async => saved,
        write: (value) async {
          saved = value;
        },
        backup: (_) async {},
      );

      final original = open();
      await original.load();
      final results = await Future.wait([
        original.savePlay(
          GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
        ),
        original.savePlay(
          GamePlay(
            gameId: 'azul',
            date: DateTime(2025, 10, 18),
            playerCount: 3,
            durationMinutes: 45,
            legacyOutcome: PlayOutcome.win,
            notes: 'Played with friends',
          ),
        ),
        original.toggleOwned('dixit'),
        original.setFields('azul', {'Edition': 'Travel'}),
        original.setLanguage('it'),
        original.setAppearance('dark'),
      ]);
      expect(results, everyElement(isTrue));
      original.dispose();

      final restored = open();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.owns('dixit'), isTrue);
      expect(restored.owns('azul'), isFalse);
      expect(restored.playsFor('azul').map((play) => play.date.day), [18, 11]);
      final recent = restored.playsFor('azul').first;
      expect(recent.playerCount, 3);
      expect(recent.durationMinutes, 45);
      expect(recent.legacyOutcome, PlayOutcome.win);
      expect(recent.notes, 'Played with friends');
      expect(restored.fieldsFor('azul'), {'Edition': 'Travel'});
      expect(restored.language, 'it');
      expect(restored.appearance, 'dark');

      await restored.toggleOwned('azul');
      await restored.toggleOwned('azul');
      expect(restored.playsFor('azul'), hasLength(2));
      expect(restored.fieldsFor('azul'), {'Edition': 'Travel'});
    },
  );

  test(
    'a failed write preserves the previous snapshot and allows retry',
    () async {
      var fail = true;
      final store = CollectionStore(
        read: () async => null,
        write: (_) async {
          if (fail) throw const FormatException('test write failure');
        },
        backup: (_) async {},
      );
      addTearDown(store.dispose);
      await store.load();
      expect(await store.toggleOwned('azul'), isFalse);
      expect(store.owns('azul'), isFalse);
      fail = false;
      expect(await store.toggleOwned('azul'), isTrue);
      expect(store.owns('azul'), isTrue);
    },
  );

  test('a write that throws an Error still allows later saves', () async {
    var fail = true;
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {
        if (fail) throw StateError('test write error');
      },
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    expect(await store.toggleOwned('azul'), isFalse);
    fail = false;
    expect(await store.toggleOwned('azul'), isTrue);
    expect(store.owns('azul'), isTrue);
  });

  test('editing a custom field keeps its position', () async {
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    for (final name in ['Edition', 'Location', 'Price']) {
      await store.saveField('azul', name: name, value: 'Original');
    }

    await store.saveField(
      'azul',
      originalName: 'Edition',
      name: 'Edition',
      value: 'Travel',
    );
    await store.saveField(
      'azul',
      originalName: 'Location',
      name: 'Room',
      value: 'Shelf B',
    );

    final fields = store.fieldsFor('azul');
    expect(fields.keys, ['Edition', 'Room', 'Price']);
    expect(fields, {
      'Edition': 'Travel',
      'Room': 'Shelf B',
      'Price': 'Original',
    });
  });

  test('starting fresh backs up unreadable data', () async {
    var saved = '{"version": 99}';
    String? backup;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (value) async {
        backup = value;
      },
    );

    final store = open();
    addTearDown(store.dispose);
    await expectLater(store.load(), throwsFormatException);
    expect(await store.startFresh(), isTrue);
    expect(backup, '{"version": 99}');
    expect(await store.toggleOwned('azul'), isTrue);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.owns('azul'), isTrue);
  });

  test('starting fresh keeps the saved data if the backup fails', () async {
    var saved = 'not json';
    final store = CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async => throw StateError('test backup error'),
    );
    addTearDown(store.dispose);
    await expectLater(store.load(), throwsFormatException);
    expect(await store.startFresh(), isFalse);
    expect(saved, 'not json');
    expect(await store.toggleOwned('azul'), isFalse);
  });

  test('gives each play an ID that survives a reload', () async {
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
    );

    final original = open();
    addTearDown(original.dispose);
    await original.load();
    for (var i = 0; i < 2; i++) {
      await original.savePlay(
        GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
      );
    }
    final ids = original.plays.map((play) => play.id).toSet();
    expect(ids, hasLength(2));
    expect(ids, everyElement(isNotEmpty));

    final restored = open();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.plays.map((play) => play.id).toSet(), ids);
  });

  test('gives plays saved before IDs existed stable IDs', () async {
    const legacy =
        '{"version": 1, "owned": [], "fields": {}, "language": "system", '
        '"appearance": "system", "plays": ['
        '{"gameId": "azul", "date": "2025-10-18T00:00:00.000", '
        '"playerCount": null, "durationMinutes": null, '
        '"outcome": "win", "notes": ""}, '
        '{"gameId": "azul", "date": "2025-10-11T00:00:00.000", '
        '"playerCount": null, "durationMinutes": null, '
        '"outcome": "unrecorded", "notes": ""}]}';
    Future<List<String>> loadIds() async {
      final store = CollectionStore(
        read: () async => legacy,
        write: (_) async {},
        backup: (_) async {},
      );
      addTearDown(store.dispose);
      await store.load();
      return store.plays.map((play) => play.id).toList();
    }

    final ids = await loadIds();
    expect(ids.toSet(), hasLength(2));
    expect(ids, everyElement(isNotEmpty));
    expect(await loadIds(), ids);
  });

  test('editing a play keeps its ID and the newest-first order', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    final first = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11));
    final second = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 18));
    await store.savePlay(first);
    await store.savePlay(second);

    final edited = GamePlay(
      id: first.id,
      gameId: 'azul',
      date: DateTime(2025, 10, 20),
      notes: 'Rematch',
    );
    expect(await store.savePlay(edited), isTrue);
    expect(store.plays.map((play) => play.id), [first.id, second.id]);
    expect(store.plays.first.date, DateTime(2025, 10, 20));
    expect(store.plays.first.notes, 'Rematch');
  });

  test('editing a play on the same date keeps its place', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    final night = DateTime(2025, 10, 11);
    for (var i = 0; i < 3; i++) {
      await store.savePlay(GamePlay(gameId: 'azul', date: night));
    }
    final order = store.plays.map((play) => play.id).toList();

    final edited = GamePlay(
      id: order[1],
      gameId: 'azul',
      date: night,
      notes: 'Close game',
    );
    expect(await store.savePlay(edited), isTrue);
    expect(store.plays.map((play) => play.id), order);
    expect(store.plays[1].notes, 'Close game');
  });

  test('restoring a deleted play puts it back in its place', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    final night = DateTime(2025, 10, 11);
    for (var i = 0; i < 3; i++) {
      await store.savePlay(GamePlay(gameId: 'azul', date: night));
    }
    final order = store.plays.map((play) => play.id).toList();
    final middle = store.plays[1];

    expect(await store.deletePlay(middle.id), isTrue);
    expect(await store.restorePlay(middle, 1), isTrue);
    expect(store.plays.map((play) => play.id), order);
  });

  test('a restored play falls back to date order when needed', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    final older = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11));
    final newer = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 18));
    await store.savePlay(older);
    await store.savePlay(newer);

    final restored = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 20));
    expect(await store.restorePlay(restored, 2), isTrue);
    expect(store.plays.map((play) => play.id), [
      restored.id,
      newer.id,
      older.id,
    ]);
  });

  test('a deleted play can be restored with the same ID', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    final first = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11));
    final second = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 18));
    await store.savePlay(first);
    await store.savePlay(second);

    expect(await store.deletePlay(first.id), isTrue);
    expect(store.plays.map((play) => play.id), [second.id]);
    expect(await store.savePlay(first), isTrue);
    expect(store.plays.map((play) => play.id), [second.id, first.id]);
  });

  test('keeps shelf games in the order they were added', () async {
    final store = _inMemoryStore();
    addTearDown(store.dispose);
    await store.load();
    for (final id in ['catan', 'azul', 'codenames']) {
      await store.toggleOwned(id);
    }
    expect(store.ownedIds, ['catan', 'azul', 'codenames']);

    await store.toggleOwned('azul');
    expect(store.ownedIds, ['catan', 'codenames']);
    expect(await store.restoreOwned('azul', 1), isTrue);
    expect(store.ownedIds, ['catan', 'azul', 'codenames']);
  });

  test('remembers the library name', () async {
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    // Empty means the app's default, translated name.
    expect(store.libraryName, isEmpty);
    expect(await store.setLibraryName('  Casa Rossi  '), isTrue);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.libraryName, 'Casa Rossi');
  });

  test('keeps your own games; deleting one removes its plays', () async {
    final photos = MemoryPlayPhotoStorage();
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
      photoStorage: photos,
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    final game = BoardGame.custom(
      id: newCustomGameId(),
      title: 'Brass',
      minPlayers: 2,
      maxPlayers: 4,
      playMinutes: 120,
    );
    final cover = Uint8List.fromList([1, 2]);
    expect(
      await store.saveCustomGame(game, cover: cover, addToShelf: true),
      isTrue,
    );
    final coverId = store.gameById(game.id)!.coverPhotoId!;
    expect(await photos.read(coverId), cover);
    expect(store.owns(game.id), isTrue);
    expect(store.customGames.single.title, 'Brass');
    // Catalogue games are found the same way.
    expect(store.gameById('azul')?.title, 'Azul');

    // An edit that keeps the cover keeps its file.
    expect(
      await store.saveCustomGame(
        BoardGame.custom(
          id: game.id,
          title: 'Brass: Birmingham',
          minPlayers: 2,
          maxPlayers: 4,
          playMinutes: 120,
          coverPhotoId: coverId,
        ),
      ),
      isTrue,
    );
    expect(await photos.read(coverId), cover);
    final photoId = newPlayPhotoId();
    await store.savePlay(
      GamePlay(
        gameId: game.id,
        date: DateTime(2026, 12, 1),
        photoIds: [photoId],
      ),
      newPhotos: {
        photoId: Uint8List.fromList([3]),
      },
    );
    await store.savePlay(GamePlay(gameId: 'azul', date: DateTime(2026, 12, 2)));

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.gameById(game.id)?.title, 'Brass: Birmingham');
    expect(reopened.gameById(game.id)?.coverPhotoId, coverId);

    // Catalogue games are never deleted this way.
    expect(await reopened.deleteCustomGame('azul'), isFalse);
    expect(await reopened.deleteCustomGame(game.id), isTrue);
    expect(reopened.gameById(game.id), isNull);
    expect(reopened.customGames, isEmpty);
    expect(reopened.owns(game.id), isFalse);
    expect([for (final play in reopened.plays) play.gameId], ['azul']);
    expect(await photos.read(coverId), isNull);
    expect(await photos.read(photoId), isNull);
  });

  test('renames a player in every play, merging into a name', () async {
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    final first = GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      participants: const [
        PlayParticipant(name: 'Ada L.', score: 40, won: true),
        PlayParticipant(name: 'Bruno', score: 30),
      ],
    );
    await store.savePlay(first);
    await store.savePlay(
      GamePlay(
        gameId: 'catan',
        date: DateTime(2026, 12, 10),
        participants: const [PlayParticipant(name: 'ada l.')],
      ),
    );

    expect(await store.renamePlayer(' ADA L. ', 'Ada'), isTrue);
    final renamed = store.plays.first;
    expect(renamed.id, first.id);
    expect(
      [for (final player in renamed.participants) player.name],
      ['Ada', 'Bruno'],
    );
    expect(renamed.participants.first.score, 40);
    expect(renamed.participants.first.won, isTrue);
    expect(store.plays.last.participants.single.name, 'Ada');
    expect(await store.renamePlayer('Bruno', '  '), isFalse);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.plays.last.participants.single.name, 'Ada');
  });

  group('imports a shared play', () {
    const brass = BoardGame.custom(
      id: 'custom-brass',
      title: 'Brass',
      minPlayers: 2,
      maxPlayers: 4,
      playMinutes: 120,
    );
    final shared = SharedPlay.parse(
      SharedPlay.link(
        GamePlay(
          id: 'ada-play-1',
          gameId: brass.id,
          date: DateTime(2026, 12, 20),
          participants: const [
            PlayParticipant(name: 'Ada', won: true),
            PlayParticipant(name: 'Bru', score: 74),
          ],
        ),
        brass,
      ).toString(),
    );

    Future<CollectionStore> open() async {
      final store = CollectionStore(
        read: () async => null,
        write: (_) async {},
        backup: (_) async {},
      );
      addTearDown(store.dispose);
      await store.load();
      await store.setProfileName('Bruno');
      return store;
    }

    test('as the chosen player, adding the game once', () async {
      final store = await open();
      expect(store.sharedGame(shared), isNull);
      expect(await store.importSharedPlay(shared, you: 1), isNotNull);

      expect(store.customGames.single.title, 'Brass');
      expect(store.owns(brass.id), isFalse);
      final play = store.plays.single;
      expect(play.gameId, brass.id);
      expect(
        [for (final player in play.participants) player.name],
        ['Ada', 'Bruno'],
      );
      expect(play.participants.last.score, 74);

      // The user's own note survives importing the same play again.
      await store.savePlay(
        GamePlay(
          id: play.id,
          gameId: play.gameId,
          date: play.date,
          participants: play.participants,
          notes: 'Rematch on Friday',
          sharedId: play.sharedId,
        ),
      );
      expect(store.importedPlay(shared)?.id, play.id);
      expect((await store.importSharedPlay(shared))?.id, play.id);
      expect(store.plays.single.notes, 'Rematch on Friday');
      expect(store.customGames, hasLength(1));
    });

    test("never over one of the user's own plays", () async {
      final store = await open();
      // A play of the user's that happens to have the sender's play ID.
      await store.savePlay(
        GamePlay(
          id: 'ada-play-1',
          gameId: 'catan',
          date: DateTime(2026, 11, 1),
          notes: 'Mine',
        ),
      );

      expect(store.importedPlay(shared), isNull);
      expect(await store.importSharedPlay(shared), isNotNull);
      expect(store.plays, hasLength(2));
      final mine = store.plays.singleWhere((play) => play.id == 'ada-play-1');
      expect(mine.gameId, 'catan');
      expect(mine.notes, 'Mine');
    });

    test('into a game of your own with the same title', () async {
      final store = await open();
      await store.saveCustomGame(
        BoardGame.custom(
          id: newCustomGameId(),
          title: 'brass',
          minPlayers: 3,
          maxPlayers: 4,
          playMinutes: 90,
        ),
      );
      final yours = store.customGames.single;
      expect(store.sharedGame(shared)?.id, yours.id);

      expect(await store.importSharedPlay(shared), isNotNull);
      expect(store.plays.single.gameId, yours.id);
      expect(store.customGames, hasLength(1));
    });

    test('but not of a game this version does not know', () async {
      final store = await open();
      final data = base64Url.encode(
        utf8.encode(
          jsonEncode({
            'v': 1,
            'i': 'abc-1',
            'g': 'future-game',
            'd': '2026-12-20',
          }),
        ),
      );
      final unknown = SharedPlay.parse(
        'meepleshelf://play?d=${data.replaceAll('=', '')}',
      );

      expect(store.sharedGame(unknown), isNull);
      expect(await store.importSharedPlay(unknown), isNull);
      expect(store.plays, isEmpty);
    });
  });

  test('keeps contacts and groups, renaming them with the player', () async {
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    await store.setProfileName('Ada');
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 20),
        participants: const [
          PlayParticipant(name: 'Ada'),
          PlayParticipant(name: 'Bruno'),
        ],
      ),
    );
    expect(await store.addContact('  Dario '), isTrue);
    // Saved already, in any case: nothing changes.
    expect(await store.addContact('dario'), isTrue);
    expect(await store.addContact('Zoe'), isTrue);
    expect(store.contacts, ['Dario', 'Zoe']);
    // Players first, most plays first; then contacts; never the user.
    expect(store.people, ['Bruno', 'Dario', 'Zoe']);
    expect(store.unplayedContacts, ['Dario', 'Zoe']);

    final group = PlayerGroup(
      id: newGroupId(),
      name: 'Friday crew',
      members: const ['Ada', 'Dario'],
    );
    expect(await store.saveGroup(group), isTrue);
    expect(store.groups.single.members, ['Ada', 'Dario']);

    expect(await store.renamePlayer('dario', 'Dario R.'), isTrue);
    expect(store.contacts, ['Dario R.', 'Zoe']);
    expect(store.groups.single.members, ['Ada', 'Dario R.']);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.contacts, ['Dario R.', 'Zoe']);
    expect(reopened.groups.single.name, 'Friday crew');
    expect(await reopened.removeContact(' DARIO R. '), isTrue);
    expect(reopened.contacts, ['Zoe']);
    expect(await reopened.deleteGroup(group.id), isTrue);
    expect(reopened.groups, isEmpty);
  });

  test('remembers the profile name and avatar photo', () async {
    final photos = MemoryPlayPhotoStorage();
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
      photoStorage: photos,
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    expect(store.profileName, isEmpty);
    expect(store.avatarPhotoId, isNull);
    expect(await store.setProfileName('  Ada  '), isTrue);
    final first = Uint8List.fromList([1, 2, 3]);
    expect(await store.setAvatar(first), isTrue);
    final firstId = store.avatarPhotoId!;
    expect(await photos.read(firstId), first);

    // Cleaning up after a deleted play never removes the avatar, and a new
    // avatar replaces the old file.
    await store.discardUnreferencedPhotos([firstId]);
    expect(await photos.read(firstId), first);
    expect(await store.setAvatar(Uint8List.fromList([4])), isTrue);
    expect(await photos.read(firstId), isNull);
    final secondId = store.avatarPhotoId!;

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.profileName, 'Ada');
    expect(reopened.avatarPhotoId, secondId);
    expect(await reopened.removeAvatar(), isTrue);
    expect(reopened.avatarPhotoId, isNull);
    expect(await photos.read(secondId), isNull);
  });

  test('remembers the chosen main colour', () async {
    String? saved;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async {},
    );

    final store = open();
    addTearDown(store.dispose);
    await store.load();
    expect(store.themeColor, ThemeColor.terracotta);
    expect(await store.setThemeColor(ThemeColor.ocean), isTrue);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.themeColor, ThemeColor.ocean);
  });

  test('falls back to the default colour', () async {
    for (final colour in ['', ', "themeColor": "neon"']) {
      final saved =
          '{"version": 1, "owned": [], "plays": [], "fields": {}, '
          '"language": "system", "appearance": "system"$colour}';
      final store = CollectionStore(
        read: () async => saved,
        write: (_) async {},
        backup: (_) async {},
      );
      addTearDown(store.dispose);
      await store.load();
      expect(store.themeColor, ThemeColor.terracotta);
    }
  });
}

CollectionStore _inMemoryStore() => CollectionStore(
  read: () async => null,
  write: (_) async {},
  backup: (_) async {},
);
