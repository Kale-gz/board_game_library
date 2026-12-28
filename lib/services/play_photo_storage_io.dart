import 'dart:io';
import 'dart:typed_data';

import 'package:my_boardgame_app/services/play_photo_storage_base.dart';
import 'package:path_provider/path_provider.dart';

/// Stores photos in an app-owned folder under the application support path.
final class FilePlayPhotoStorage implements PlayPhotoStorage {
  const FilePlayPhotoStorage({
    Future<Directory> Function() supportDirectory =
        getApplicationSupportDirectory,
  }) : _supportDirectory = supportDirectory;

  static const _folderName = 'play_photos';
  final Future<Directory> Function() _supportDirectory;

  Future<File> _fileFor(String id) async {
    validatePlayPhotoId(id);
    final support = await _supportDirectory();
    return File(
      '${support.path}${Platform.pathSeparator}$_folderName'
      '${Platform.pathSeparator}$id.bin',
    );
  }

  @override
  Future<Uint8List?> read(String id) async {
    final file = await _fileFor(id);
    if (!await file.exists()) return null;
    try {
      return await file.readAsBytes();
    } on FileSystemException {
      // A concurrent delete should be observed as a missing photo.
      if (!await file.exists()) return null;
      rethrow;
    }
  }

  @override
  Future<void> write(String id, Uint8List bytes) async {
    final file = await _fileFor(id);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> delete(String id) async {
    final file = await _fileFor(id);
    if (await file.exists()) await file.delete();
  }
}

PlayPhotoStorage createPlayPhotoStorage() => const FilePlayPhotoStorage();
