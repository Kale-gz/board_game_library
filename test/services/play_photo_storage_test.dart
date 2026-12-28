import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

void main() {
  test('memory storage round-trips independent byte copies', () async {
    final storage = MemoryPlayPhotoStorage();
    final source = Uint8List.fromList([1, 2, 3]);

    await storage.write('play-1', source);
    source[0] = 9;
    final saved = await storage.read('play-1');
    expect(saved, [1, 2, 3]);

    saved![1] = 9;
    expect(await storage.read('play-1'), [1, 2, 3]);
  });

  test('missing photos read as null and delete only the selected ID', () async {
    final storage = MemoryPlayPhotoStorage();
    expect(await storage.read('missing'), isNull);

    await storage.write('play-1', Uint8List.fromList([1]));
    await storage.write('play-2', Uint8List.fromList([2]));
    await storage.delete('play-1');

    expect(await storage.read('play-1'), isNull);
    expect(await storage.read('play-2'), [2]);
    await storage.delete('missing');
  });

  test('rejects IDs that could escape the photo namespace', () async {
    final storage = MemoryPlayPhotoStorage();
    await expectLater(
      storage.write('../other-asset', Uint8List.fromList([1])),
      throwsArgumentError,
    );
  });
}
