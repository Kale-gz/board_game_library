import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';
import 'package:my_boardgame_app/services/play_photo_storage_base.dart';

/// Stores photos as byte arrays in a persistent IndexedDB object store.
final class IndexedDbPlayPhotoStorage implements PlayPhotoStorage {
  Future<Database>? _database;

  static const _databaseName = 'meeple_shelf_play_photos';
  static const _storeName = 'photos';

  Future<Database> get _openDatabase => _database ??= _createDatabase();

  Future<Database> _createDatabase() async {
    final factory = getIdbFactory();
    if (factory == null) {
      throw UnsupportedError('IndexedDB is unavailable in this browser.');
    }
    return factory.open(
      _databaseName,
      version: 1,
      onUpgradeNeeded: (event) {
        event.database.createObjectStore(_storeName);
      },
    );
  }

  @override
  Future<Uint8List?> read(String id) async {
    validatePlayPhotoId(id);
    final database = await _openDatabase;
    final transaction = database.transaction(_storeName, idbModeReadOnly);
    final value = await transaction.objectStore(_storeName).getObject(id);
    await transaction.completed;
    if (value == null) return null;
    if (value is Uint8List) return Uint8List.fromList(value);
    if (value is List) return Uint8List.fromList(value.cast<int>());
    throw const FormatException('Stored play photo is not a byte array.');
  }

  @override
  Future<void> write(String id, Uint8List bytes) async {
    validatePlayPhotoId(id);
    final database = await _openDatabase;
    final transaction = database.transaction(_storeName, idbModeReadWrite);
    await transaction
        .objectStore(_storeName)
        .put(Uint8List.fromList(bytes), id);
    await transaction.completed;
  }

  @override
  Future<void> delete(String id) async {
    validatePlayPhotoId(id);
    final database = await _openDatabase;
    final transaction = database.transaction(_storeName, idbModeReadWrite);
    await transaction.objectStore(_storeName).delete(id);
    await transaction.completed;
  }
}

PlayPhotoStorage createPlayPhotoStorage() => IndexedDbPlayPhotoStorage();
