import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

/// A store with its own saved data and photos, reopened like the app does.
class _Device {
  String? saved;
  bool failWrites = false;
  final photos = MemoryPlayPhotoStorage();

  Future<CollectionStore> open() async {
    final store = CollectionStore(
      read: () async => saved,
      write: (value) async {
        if (failWrites) throw StateError('disk full');
        saved = value;
      },
      backup: (_) async {},
      photoStorage: photos,
    );
    addTearDown(store.dispose);
    await store.load();
    return store;
  }
}

void main() {
  final avatar = Uint8List.fromList([1]);
  final cover = Uint8List.fromList([2]);
  final matchPhoto = Uint8List.fromList([3]);
  const brass = BoardGame.custom(
    id: 'custom-brass',
    title: 'Brass',
    minPlayers: 2,
    maxPlayers: 4,
    playMinutes: 120,
  );

  /// A phone with a bit of everything on it.
  Future<CollectionStore> filledStore(_Device device) async {
    final store = await device.open();
    await store.setProfileName('Ada');
    await store.setAvatar(avatar);
    await store.setThemeColor(ThemeColor.values.last);
    await store.saveCustomGame(brass, cover: cover, addToShelf: true);
    await store.toggleOwned('azul');
    final photoId = newPlayPhotoId();
    await store.savePlay(
      GamePlay(
        gameId: brass.id,
        date: DateTime(2026, 12, 20),
        participants: const [PlayParticipant(name: 'Ada', won: true)],
        photoIds: [photoId],
      ),
      newPhotos: {photoId: matchPhoto},
    );
    return store;
  }

  test('restores everything from a backup, replacing what was there', () async {
    final source = await filledStore(_Device());
    final file = await source.createBackup(
      includePhotos: true,
      now: DateTime(2026, 12, 29, 10),
    );

    final contents = CollectionStore.readBackup(file);
    expect(contents.createdAt, DateTime(2026, 12, 29, 10));
    expect(contents.shelfGames, 2);
    expect(contents.plays, 1);
    expect(contents.photos, 3);

    final phone = _Device();
    final target = await phone.open();
    final oldPhoto = newPlayPhotoId();
    await target.savePlay(
      GamePlay(
        gameId: 'catan',
        date: DateTime(2025, 1, 1),
        photoIds: [oldPhoto],
      ),
      newPhotos: {
        oldPhoto: Uint8List.fromList([9]),
      },
    );
    expect(await target.restoreBackup(contents), isTrue);

    expect(target.profileName, 'Ada');
    expect(target.themeColor, ThemeColor.values.last);
    expect(target.ownedIds, [brass.id, 'azul']);
    expect(target.customGames.single.title, 'Brass');
    expect([for (final play in target.plays) play.gameId], [brass.id]);
    expect(await phone.photos.read(target.avatarPhotoId!), avatar);
    expect(
      await phone.photos.read(target.gameById(brass.id)!.coverPhotoId!),
      cover,
    );
    expect(
      await phone.photos.read(target.plays.single.photoIds.single),
      matchPhoto,
    );
    // What the backup replaced is gone, photos included.
    expect(await phone.photos.read(oldPhoto), isNull);
    // The phone now matches that backup.
    expect(target.lastBackupAt, DateTime(2026, 12, 29, 10));

    final reopened = await phone.open();
    expect(reopened.plays.single.gameId, brass.id);
    expect(reopened.lastBackupAt, DateTime(2026, 12, 29, 10));
  });

  test('restores a backup of the same device, keeping its photos', () async {
    final device = _Device();
    final store = await filledStore(device);
    final contents = CollectionStore.readBackup(
      await store.createBackup(includePhotos: true),
    );

    expect(await store.restoreBackup(contents), isTrue);
    expect(await device.photos.read(store.avatarPhotoId!), avatar);
    expect(
      await device.photos.read(store.plays.single.photoIds.single),
      matchPhoto,
    );
  });

  test('leaves the photos out when asked', () async {
    final source = await filledStore(_Device());
    final contents = CollectionStore.readBackup(
      await source.createBackup(includePhotos: false),
    );

    expect(contents.photos, 0);
    expect(contents.photosLeftOut, isTrue);
    final phone = _Device();
    final target = await phone.open();
    expect(await target.restoreBackup(contents), isTrue);
    // The data is all there; the photos simply are not.
    expect(target.plays.single.photoIds, hasLength(1));
    expect(
      await phone.photos.read(target.plays.single.photoIds.single),
      isNull,
    );
  });

  test('remembers when the last backup was made', () async {
    final device = _Device();
    final store = await device.open();
    expect(store.lastBackupAt, isNull);
    expect(await store.markBackedUp(DateTime(2026, 12, 29, 9)), isTrue);

    final reopened = await device.open();
    expect(reopened.lastBackupAt, DateTime(2026, 12, 29, 9));
  });

  test('rejects files that are not backups', () {
    Uint8List file(Object? json) => utf8.encode(jsonEncode(json));

    expect(
      () => CollectionStore.readBackup(utf8.encode('not json')),
      throwsFormatException,
    );
    expect(
      () => CollectionStore.readBackup(file({'app': 'other'})),
      throwsFormatException,
    );
    // A collection without photos has none to leave out.
    expect(
      CollectionStore.readBackup(
        utf8.encode(
          '{"app": "meeple_shelf", "backupVersion": 1, '
          '"createdAt": "2026-12-29T10:00:00.000", "collection": {'
          '"version": 1, "owned": [], "plays": [], "fields": {}, '
          '"language": "system", "appearance": "system"}}',
        ),
      ).photosLeftOut,
      isFalse,
    );
    // Your own games must have IDs of their own.
    expect(
      () => CollectionStore.readBackup(
        utf8.encode(
          '{"app": "meeple_shelf", "backupVersion": 1, '
          '"createdAt": "2026-12-29T10:00:00.000", "collection": {'
          '"version": 1, "owned": [], "plays": [], "fields": {}, '
          '"language": "system", "appearance": "system", "customGames": '
          '[{"id": "azul", "title": "Azul", "minPlayers": 2, '
          '"maxPlayers": 4, "playMinutes": 45}]}}',
        ),
      ),
      throwsFormatException,
    );
    // Made by a newer version of the app.
    expect(
      () => CollectionStore.readBackup(
        file({'app': 'meeple_shelf', 'backupVersion': 99}),
      ),
      throwsFormatException,
    );
    expect(
      () => CollectionStore.readBackup(
        file({
          'app': 'meeple_shelf',
          'backupVersion': 1,
          'createdAt': '2026-12-29T10:00:00.000',
          'collection': {'version': 1},
        }),
      ),
      throwsFormatException,
    );
  });

  test('keeps the current data when a restore cannot be saved', () async {
    final source = await filledStore(_Device());
    final contents = CollectionStore.readBackup(
      await source.createBackup(includePhotos: true),
    );
    final phone = _Device();
    final target = await phone.open();
    await target.setProfileName('Bruno');
    phone.failWrites = true;

    expect(await target.restoreBackup(contents), isFalse);
    expect(target.profileName, 'Bruno');
    expect(target.plays, isEmpty);
    // No photo from the backup is left behind.
    expect(
      await phone.photos.read(source.plays.single.photoIds.single),
      isNull,
    );
  });
}
