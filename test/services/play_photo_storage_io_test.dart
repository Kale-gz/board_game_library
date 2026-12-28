import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/services/play_photo_storage_io.dart';

void main() {
  test('app-owned photo files persist across storage instances', () async {
    final directory = await Directory.systemTemp.createTemp(
      'meeple_play_photos_',
    );
    addTearDown(() => directory.delete(recursive: true));
    final storage = FilePlayPhotoStorage(
      supportDirectory: () async => directory,
    );
    final reopened = FilePlayPhotoStorage(
      supportDirectory: () async => directory,
    );
    final bytes = Uint8List.fromList([1, 2, 3, 4]);

    await storage.write('photo-one', bytes);
    await storage.write('photo-two', bytes);
    expect(await reopened.read('photo-one'), bytes);
    expect(await reopened.read('photo-two'), bytes);
    await reopened.delete('photo-one');
    expect(await storage.read('photo-one'), isNull);
    expect(await storage.read('photo-two'), bytes);
  });
}
