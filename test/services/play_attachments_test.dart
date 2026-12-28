import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

void main() {
  test('older plays keep their count without photo or player records', () {
    final legacyPlay = GamePlay.fromJson({
      'gameId': 'azul',
      'date': '2025-10-11T00:00:00.000',
      'playerCount': 4,
      'outcome': 'unrecorded',
      'notes': 'Original notes',
    }, fallbackId: 'legacy-0');

    expect(legacyPlay.id, 'legacy-0');
    expect(legacyPlay.playerCount, 4);
    expect(legacyPlay.participants, isEmpty);
    expect(legacyPlay.photoIds, isEmpty);
  });

  test(
    'reopens a play with its participant details and multiple photos',
    () async {
      final photos = MemoryPlayPhotoStorage();
      String? data;
      CollectionStore openStore() => CollectionStore(
        read: () async => data,
        write: (value) async {
          data = value;
        },
        backup: (_) async {},
        photoStorage: photos,
      );

      final store = openStore();
      addTearDown(store.dispose);
      await store.load();
      final first = Uint8List.fromList([1, 2, 3]);
      final second = Uint8List.fromList([4, 5]);
      final play = GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        playerCount: 3,
        participants: const [
          PlayParticipant(name: 'Ada', score: -2.5),
          PlayParticipant(score: 0),
        ],
        photoIds: const ['photo-first', 'photo-second'],
      );
      expect(
        await store.savePlay(
          play,
          newPhotos: {'photo-first': first, 'photo-second': second},
        ),
        isTrue,
      );
      final json = jsonDecode(data!) as Map<String, dynamic>;
      final saved =
          (json['plays'] as List<dynamic>).single as Map<String, dynamic>;
      expect(saved['photoIds'], ['photo-first', 'photo-second']);
      expect(saved.keys, isNot(contains('photos')));

      final reopened = openStore();
      addTearDown(reopened.dispose);
      await reopened.load();
      final restored = reopened.plays.single;
      expect(restored.id, play.id);
      expect(restored.playerCount, 3);
      expect(restored.participants.first.name, 'Ada');
      expect(restored.participants.first.score, -2.5);
      expect(restored.participants.last.score, 0);
      expect(await reopened.photoStorage.read(restored.photoIds.first), first);
      expect(await reopened.photoStorage.read(restored.photoIds.last), second);
    },
  );

  test(
    'failed edit preserves the saved photos and removes new files',
    () async {
      final photos = MemoryPlayPhotoStorage();
      var writeFails = false;
      final store = CollectionStore(
        read: () async => null,
        write: (_) async {
          if (writeFails) throw StateError('disk full');
        },
        backup: (_) async {},
        photoStorage: photos,
      );
      addTearDown(store.dispose);
      await store.load();
      final first = Uint8List.fromList([1]);
      final second = Uint8List.fromList([2]);
      final play = GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        photoIds: const ['photo-saved'],
      );
      expect(
        await store.savePlay(play, newPhotos: {'photo-saved': first}),
        isTrue,
      );
      final edit = GamePlay(
        id: play.id,
        gameId: play.gameId,
        date: play.date,
        photoIds: const ['photo-new'],
      );

      writeFails = true;
      expect(
        await store.savePlay(edit, newPhotos: {'photo-new': second}),
        isFalse,
      );
      expect(store.plays.single.photoIds, ['photo-saved']);
      expect(await photos.read('photo-saved'), first);
      expect(await photos.read('photo-new'), isNull);

      writeFails = false;
      expect(
        await store.savePlay(edit, newPhotos: {'photo-new': second}),
        isTrue,
      );
      expect(await photos.read('photo-saved'), isNull);
      expect(await photos.read('photo-new'), second);
    },
  );

  test('Undo keeps match photos and expired deletions release them', () async {
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    final play = GamePlay(
      gameId: 'azul',
      date: DateTime(2025, 10, 11),
      photoIds: const ['photo-undo'],
    );
    final bytes = Uint8List.fromList([1, 2, 3]);
    expect(
      await store.savePlay(play, newPhotos: {'photo-undo': bytes}),
      isTrue,
    );
    expect(await store.deletePlay(play.id), isTrue);
    expect(await store.photoStorage.read('photo-undo'), bytes);

    expect(await store.restorePlay(play, 0), isTrue);
    await store.discardUnreferencedPhotos(play.photoIds);
    expect(store.plays.single.photoIds, ['photo-undo']);
    expect(await store.photoStorage.read('photo-undo'), bytes);

    expect(await store.deletePlay(play.id), isTrue);
    await store.discardUnreferencedPhotos(play.photoIds);
    expect(await store.photoStorage.read('photo-undo'), isNull);
  });
}
