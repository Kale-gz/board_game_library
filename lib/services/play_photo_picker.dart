import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class PlayPhotoPicker {
  static Future<List<XFile>>? _recoveredSelection;

  /// Android can restart the app while its photo picker is open. Recovered
  /// images stay separate until the user adds them to an open play.
  static Future<void> recoverInterruptedSelection() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await (_recoveredSelection ??= _recover());
  }

  static Future<List<XFile>> _recover() async {
    try {
      final result = await ImagePicker().retrieveLostData();
      return result.files ?? [];
    } catch (error) {
      debugPrint('Could not recover the interrupted photo selection: $error');
      return [];
    }
  }

  static Future<bool> hasRecoveredSelection() async {
    final selection = _recoveredSelection;
    return selection != null && (await selection).isNotEmpty;
  }

  static Future<List<Uint8List>> takeRecoveredPhotos() async {
    final selection = _recoveredSelection;
    if (selection == null) return [];
    _recoveredSelection = Future.value(const []);
    try {
      return await _readImages(await selection);
    } catch (_) {
      _recoveredSelection = selection;
      rethrow;
    }
  }

  static Future<List<Uint8List>> pickPhotos() async {
    final selection = await ImagePicker().pickMultiImage(
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    return _readImages(selection);
  }

  /// One photo for the profile avatar, small since it is shown in a circle.
  /// Null when the user cancels.
  static Future<Uint8List?> pickAvatar() => _pickOne(512);

  /// One photo of a game box, used as the cover of the user's own game.
  static Future<Uint8List?> pickCover() => _pickOne(1024);

  static Future<Uint8List?> _pickOne(double maxSize) async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: maxSize,
      maxHeight: maxSize,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    return file == null ? null : _readImage(file);
  }

  static Future<List<Uint8List>> _readImages(List<XFile> files) async {
    return [for (final file in files) await _readImage(file)];
  }

  static Future<Uint8List> _readImage(XFile file) async {
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 1,
      targetHeight: 1,
    );
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
      return bytes;
    } finally {
      codec.dispose();
    }
  }
}
