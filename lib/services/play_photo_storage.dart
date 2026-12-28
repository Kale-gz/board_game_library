import 'package:my_boardgame_app/services/play_photo_storage_base.dart';
import 'package:my_boardgame_app/services/play_photo_storage_stub.dart'
    if (dart.library.io) 'package:my_boardgame_app/services/play_photo_storage_io.dart'
    if (dart.library.js_interop) 'package:my_boardgame_app/services/play_photo_storage_web.dart'
    as platform;

export 'package:my_boardgame_app/services/play_photo_storage_base.dart'
    show MemoryPlayPhotoStorage, PlayPhotoStorage;

/// Creates storage backed by the platform's durable local storage.
PlayPhotoStorage createPlayPhotoStorage() => platform.createPlayPhotoStorage();
