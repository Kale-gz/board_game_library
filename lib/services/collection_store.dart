import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CollectionStore extends ChangeNotifier {
  CollectionStore({
    required Future<String?> Function() read,
    required Future<void> Function(String) write,
    required Future<void> Function(String) backup,
    PlayPhotoStorage? photoStorage,
  }) : photoStorage = photoStorage ?? MemoryPlayPhotoStorage(),
       _read = read,
       _write = write,
       _backup = backup;

  factory CollectionStore.local() {
    const key = 'meeple_shelf.collection';
    const backupKey = 'meeple_shelf.collection.backup';
    final preferences = SharedPreferencesAsync();
    return CollectionStore(
      read: () => preferences.getString(key),
      write: (value) => preferences.setString(key, value),
      backup: (value) => preferences.setString(backupKey, value),
      photoStorage: createPlayPhotoStorage(),
    );
  }

  final PlayPhotoStorage photoStorage;
  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;
  final Future<void> Function(String) _backup;
  _CollectionData _data = const _CollectionData();
  Future<void> _pendingWrite = Future<void>.value();
  bool _loaded = false;
  bool _disposed = false;

  String get language => _data.language;
  String get appearance => _data.appearance;
  ThemeColor get themeColor => _data.themeColor;

  /// The name the user gave their library, or empty for the default name.
  String get libraryName => _data.libraryName;

  /// The user's own name, as they enter it among a play's players; empty
  /// until they set it.
  String get profileName => _data.profileName;

  /// The photo shown as the user's avatar, if they chose one.
  String? get avatarPhotoId =>
      _data.avatarPhotoId.isEmpty ? null : _data.avatarPhotoId;
  List<GamePlay> get plays => List.unmodifiable(_data.plays);

  Future<void> load() async {
    if (_loaded) return;
    final saved = await _read();
    if (saved != null) {
      _data = _CollectionData.fromJson(
        jsonDecode(saved) as Map<String, dynamic>,
      );
    }
    _loaded = true;
  }

  /// Recovers from a failed [load]: copies the unreadable data to a backup,
  /// then saves an empty collection. Returns false, leaving the saved data in
  /// place, if the backup or the save fails.
  Future<bool> startFresh() async {
    assert(!_loaded, 'Only start fresh after load() fails.');
    const empty = _CollectionData();
    try {
      final saved = await _read();
      if (saved != null) await _backup(saved);
      await _write(jsonEncode(empty.toJson()));
    } catch (error) {
      debugPrint('Could not start a new collection: $error');
      return false;
    }
    _data = empty;
    _loaded = true;
    return true;
  }

  bool owns(String gameId) => _data.owned.contains(gameId);

  /// The games on the shelf, in the order they were added.
  List<String> get ownedIds => List.unmodifiable(_data.owned);

  List<GamePlay> playsFor(String gameId) =>
      _data.plays.where((play) => play.gameId == gameId).toList();

  Map<String, String> fieldsFor(String gameId) =>
      Map.unmodifiable(_data.fields[gameId] ?? const <String, String>{});

  Future<bool> toggleOwned(String gameId) {
    return _save((data) {
      final owned = {...data.owned};
      if (!owned.remove(gameId)) owned.add(gameId);
      return data.copyWith(owned: owned);
    });
  }

  /// Puts a removed game back on the shelf at its former [index], so Undo
  /// also restores its place in the "recently added" order.
  Future<bool> restoreOwned(String gameId, int index) {
    return _save((data) {
      final owned = data.owned.where((id) => id != gameId).toList();
      owned.insert(index.clamp(0, owned.length).toInt(), gameId);
      return data.copyWith(owned: owned.toSet());
    });
  }

  /// Adds [play], or replaces the saved play with the same [GamePlay.id].
  /// Plays stay sorted newest first; an edit that keeps the date also keeps
  /// its place among the plays of that day.
  Future<bool> savePlay(
    GamePlay play, {
    Map<String, Uint8List> newPhotos = const {},
  }) {
    final photosToWrite = Map<String, Uint8List>.of(newPhotos);
    if (!play.photoIds.toSet().containsAll(photosToWrite.keys)) {
      return Future.value(false);
    }
    return _save(
      (data) {
        final plays = [...data.plays];
        final index = plays.indexWhere((saved) => saved.id == play.id);
        if (index != -1 && plays[index].date.isAtSameMomentAs(play.date)) {
          plays[index] = play;
        } else {
          if (index != -1) plays.removeAt(index);
          _insertByDate(plays, play);
        }
        return data.copyWith(plays: plays);
      },
      newPhotos: photosToWrite,
      removeUnusedPhotos: true,
    );
  }

  Future<bool> deletePlay(String id) {
    return _save((data) {
      final plays = data.plays.where((play) => play.id != id).toList();
      return data.copyWith(plays: plays);
    });
  }

  /// Called after the delete snackbar closes without Undo. Until then the
  /// photo files stay in place so restoring the play restores its photos too.
  Future<void> discardUnreferencedPhotos(Iterable<String> ids) {
    if (ids.isEmpty) return Future.value();
    return _queue(() async {
      if (!_loaded || _disposed) return;
      await _deletePhotoFiles(ids.toSet().difference(_data.photoIds));
    });
  }

  /// Puts a deleted [play] back at its former [index] if that still keeps the
  /// newest-first order, so Undo restores it exactly where it was.
  Future<bool> restorePlay(GamePlay play, int index) {
    return _save((data) {
      final plays = data.plays.where((saved) => saved.id != play.id).toList();
      final fits =
          index >= 0 &&
          index <= plays.length &&
          (index == 0 || !plays[index - 1].date.isBefore(play.date)) &&
          (index == plays.length || !plays[index].date.isAfter(play.date));
      if (fits) {
        plays.insert(index, play);
      } else {
        _insertByDate(plays, play);
      }
      return data.copyWith(plays: plays);
    });
  }

  /// Inserts [play] before the first play that is not newer than it.
  static void _insertByDate(List<GamePlay> plays, GamePlay play) {
    final position = plays.indexWhere(
      (older) => !older.date.isAfter(play.date),
    );
    plays.insert(position == -1 ? plays.length : position, play);
  }

  Future<bool> setFields(String gameId, Map<String, String> fields) {
    final updated = Map<String, String>.of(fields);
    return _save((data) {
      final allFields = {...data.fields};
      if (updated.isEmpty) {
        allFields.remove(gameId);
      } else {
        allFields[gameId] = updated;
      }
      return data.copyWith(fields: allFields);
    });
  }

  /// Adds a field, or replaces [originalName] without moving it in the list.
  Future<bool> saveField(
    String gameId, {
    String? originalName,
    required String name,
    required String value,
  }) {
    return _save((data) {
      final current = data.fields[gameId] ?? const <String, String>{};
      final updated = <String, String>{};
      for (final field in current.entries) {
        // The edited field keeps its slot; a field with the new name merges.
        if (field.key == originalName || field.key == name) {
          updated[name] = value;
        } else {
          updated[field.key] = field.value;
        }
      }
      updated[name] = value;
      return data.copyWith(fields: {...data.fields, gameId: updated});
    });
  }

  Future<bool> setLanguage(String language) =>
      _save((data) => data.copyWith(language: language));

  Future<bool> setAppearance(String appearance) =>
      _save((data) => data.copyWith(appearance: appearance));

  Future<bool> setThemeColor(ThemeColor color) =>
      _save((data) => data.copyWith(themeColor: color));

  /// Saves the library's name; an empty name restores the default.
  Future<bool> setLibraryName(String name) =>
      _save((data) => data.copyWith(libraryName: name.trim()));

  Future<bool> setProfileName(String name) =>
      _save((data) => data.copyWith(profileName: name.trim()));

  /// Stores [photo] as the avatar; the previous avatar file is deleted.
  Future<bool> setAvatar(Uint8List photo) {
    final id = newPlayPhotoId();
    return _save(
      (data) => data.copyWith(avatarPhotoId: id),
      newPhotos: {id: photo},
      removeUnusedPhotos: true,
    );
  }

  Future<bool> removeAvatar() => _save(
    (data) => data.copyWith(avatarPhotoId: ''),
    removeUnusedPhotos: true,
  );

  Future<bool> _save(
    _CollectionData Function(_CollectionData) update, {
    Map<String, Uint8List> newPhotos = const {},
    bool removeUnusedPhotos = false,
  }) {
    // Calculate each change from the most recent successfully saved snapshot.
    // Any failure resolves to false: a thrown result would break every later
    // save in the chain and leave callers waiting on a disabled control.
    return _queue(() async {
      if (!_loaded || _disposed) return false;
      final previous = _data;
      final writtenPhotos = <String>[];
      try {
        final next = update(previous);
        if (newPhotos.isNotEmpty) {
          if (newPhotos.keys.any(previous.photoIds.contains)) {
            throw StateError('A new photo uses an existing photo ID.');
          }
          // Photos must be on disk before the collection points to them.
          for (final entry in newPhotos.entries) {
            writtenPhotos.add(entry.key);
            await photoStorage.write(entry.key, entry.value);
          }
        }
        await _write(jsonEncode(next.toJson()));
        _data = next;
      } catch (error) {
        await _deletePhotoFiles(writtenPhotos);
        debugPrint('Could not save the collection: $error');
        return false;
      }
      if (removeUnusedPhotos) {
        await _deletePhotoFiles(previous.photoIds.difference(_data.photoIds));
      }
      if (!_disposed) notifyListeners();
      return true;
    });
  }

  Future<T> _queue<T>(Future<T> Function() run) {
    final result = _pendingWrite.then((_) => run());
    _pendingWrite = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _deletePhotoFiles(Iterable<String> ids) async {
    for (final id in ids) {
      try {
        await photoStorage.delete(id);
      } catch (error) {
        debugPrint('Could not clean up a play photo: $error');
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _CollectionData {
  const _CollectionData({
    this.owned = const {},
    this.plays = const [],
    this.fields = const {},
    this.language = 'system',
    this.appearance = 'system',
    this.themeColor = ThemeColor.terracotta,
    this.libraryName = '',
    this.profileName = '',
    this.avatarPhotoId = '',
  });

  factory _CollectionData.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported collection version');
    }
    final plays = [
      for (final (index, play) in (json['plays'] as List<dynamic>).indexed)
        GamePlay.fromJson(
          play as Map<String, dynamic>,
          fallbackId: 'legacy-$index',
        ),
    ];
    return _CollectionData(
      owned: (json['owned'] as List<dynamic>).cast<String>().toSet(),
      plays: plays,
      fields: (json['fields'] as Map<String, dynamic>).map(
        (game, fields) => MapEntry(
          game,
          Map<String, String>.from(fields as Map<String, dynamic>),
        ),
      ),
      language: json['language'] as String,
      appearance: json['appearance'] as String,
      // Optional: collections saved before colours existed use the default.
      themeColor: ThemeColor.fromName(json['themeColor']),
      // Optional: collections saved before naming use the default name.
      libraryName: switch (json['libraryName']) {
        final String name => name,
        _ => '',
      },
      // Optional: collections saved before profiles start without one.
      profileName: switch (json['profileName']) {
        final String name => name,
        _ => '',
      },
      avatarPhotoId: switch (json['avatarPhotoId']) {
        final String id => id,
        _ => '',
      },
    );
  }

  final Set<String> owned;
  final List<GamePlay> plays;
  final Map<String, Map<String, String>> fields;
  final String language;
  final String appearance;
  final ThemeColor themeColor;
  final String libraryName;
  final String profileName;

  /// Empty without an avatar.
  final String avatarPhotoId;

  /// Every photo the collection uses, so none of them is cleaned up.
  Set<String> get photoIds => {
    for (final play in plays) ...play.photoIds,
    if (avatarPhotoId.isNotEmpty) avatarPhotoId,
  };

  _CollectionData copyWith({
    Set<String>? owned,
    List<GamePlay>? plays,
    Map<String, Map<String, String>>? fields,
    String? language,
    String? appearance,
    ThemeColor? themeColor,
    String? libraryName,
    String? profileName,
    String? avatarPhotoId,
  }) => _CollectionData(
    owned: owned ?? this.owned,
    plays: plays ?? this.plays,
    fields: fields ?? this.fields,
    language: language ?? this.language,
    appearance: appearance ?? this.appearance,
    themeColor: themeColor ?? this.themeColor,
    libraryName: libraryName ?? this.libraryName,
    profileName: profileName ?? this.profileName,
    avatarPhotoId: avatarPhotoId ?? this.avatarPhotoId,
  );

  Map<String, Object> toJson() => {
    'version': 1,
    'owned': owned.toList(),
    'plays': plays.map((play) => play.toJson()).toList(),
    'fields': fields,
    'language': language,
    'appearance': appearance,
    'themeColor': themeColor.name,
    'libraryName': libraryName,
    'profileName': profileName,
    'avatarPhotoId': avatarPhotoId,
  };
}
