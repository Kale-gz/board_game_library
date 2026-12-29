import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/models/player_stats.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/services/play_photo_storage_base.dart'
    show validatePlayPhotoId;
import 'package:shared_preferences/shared_preferences.dart';

/// What a backup file holds, read and checked by
/// [CollectionStore.readBackup], so the user can confirm before
/// [CollectionStore.restoreBackup] replaces their data with it.
class CollectionBackup {
  CollectionBackup._(this.createdAt, this._data, this._photos);

  final DateTime createdAt;
  final _CollectionData _data;
  final Map<String, Uint8List> _photos;

  int get shelfGames => _data.owned.length;
  int get plays => _data.plays.length;

  /// Zero when the backup was made without photos.
  int get photos => _photos.length;

  /// Whether the collection uses photos that the backup does not hold.
  bool get photosLeftOut => _photos.isEmpty && _data.photoIds.isNotEmpty;
}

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

  /// When the user last shared a backup, or when the backup their data was
  /// restored from was made.
  DateTime? get lastBackupAt => _data.lastBackupAt;

  /// The user's own name, as they enter it among a play's players; empty
  /// until they set it.
  String get profileName => _data.profileName;

  /// The photo shown as the user's avatar, if they chose one.
  String? get avatarPhotoId =>
      _data.avatarPhotoId.isEmpty ? null : _data.avatarPhotoId;
  List<GamePlay> get plays => List.unmodifiable(_data.plays);

  /// The games the user added, in the order they were added.
  List<BoardGame> get customGames => List.unmodifiable(_data.customGames);

  /// People the user saved, including some who have not played yet.
  List<String> get contacts => List.unmodifiable(_data.contacts);

  List<PlayerGroup> get groups => List.unmodifiable(_data.groups);

  /// Everyone the user plays with, without the user: the players of their
  /// plays (most plays first), then the saved people who have not played.
  List<String> get people => [
    for (final player in PlayerStats.all(_data.plays, profileName)) player.name,
    ...unplayedContacts,
  ];

  /// Saved people who are in no play yet, A–Z, without the user.
  List<String> get unplayedContacts {
    final played = {
      for (final play in _data.plays)
        for (final player in play.participants) _nameKey(player.name),
      _nameKey(profileName),
    };
    return [
      for (final name in _data.contacts)
        if (!played.contains(_nameKey(name))) name,
    ]..sort((a, b) => _nameKey(a).compareTo(_nameKey(b)));
  }

  static String _nameKey(String name) => name.trim().toLowerCase();

  /// Saves a person. A name already saved, in any case, stays as it is.
  Future<bool> addContact(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return Future.value(false);
    final key = _nameKey(trimmed);
    if (_data.contacts.any((contact) => _nameKey(contact) == key)) {
      return Future.value(true);
    }
    return _save(
      (data) => data.copyWith(contacts: [...data.contacts, trimmed]),
    );
  }

  /// Forgets a saved person; their plays, if any, stay as they are.
  Future<bool> removeContact(String name) {
    final key = _nameKey(name);
    return _save(
      (data) => data.copyWith(
        contacts: [
          for (final contact in data.contacts)
            if (_nameKey(contact) != key) contact,
        ],
      ),
    );
  }

  /// Adds [group], or replaces the group with its ID.
  Future<bool> saveGroup(PlayerGroup group) {
    return _save((data) {
      final groups = [...data.groups];
      final index = groups.indexWhere((saved) => saved.id == group.id);
      if (index == -1) {
        groups.add(group);
      } else {
        groups[index] = group;
      }
      return data.copyWith(groups: groups);
    });
  }

  Future<bool> deleteGroup(String id) => _save(
    (data) => data.copyWith(
      groups: [
        for (final group in data.groups)
          if (group.id != id) group,
      ],
    ),
  );

  /// The user's own games, then the catalogue.
  List<BoardGame> get allGames => [..._data.customGames, ...boardGameCatalogue];

  /// The game with [id], from the user's own games or the catalogue; null
  /// once it is deleted or no longer listed.
  BoardGame? gameById(String id) {
    for (final game in _data.customGames) {
      if (game.id == id) return game;
    }
    return catalogueGameById(id);
  }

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

  /// Adds or edits one of the user's own games. A new [cover] replaces the
  /// box photo; the previous photo file is deleted once unused. New games
  /// can go straight onto the shelf.
  Future<bool> saveCustomGame(
    BoardGame game, {
    Uint8List? cover,
    bool addToShelf = false,
  }) {
    if (!game.isCustom) return Future.value(false);
    final coverId = cover == null ? null : newPlayPhotoId();
    final saved = coverId == null ? game : game.withCoverPhoto(coverId);
    return _save(
      (data) {
        final games = [...data.customGames];
        final index = games.indexWhere((custom) => custom.id == game.id);
        if (index == -1) {
          games.add(saved);
        } else {
          games[index] = saved;
        }
        return data.copyWith(
          customGames: games,
          owned: addToShelf ? {...data.owned, game.id} : null,
        );
      },
      newPhotos: {if (coverId != null && cover != null) coverId: cover},
      removeUnusedPhotos: true,
    );
  }

  /// Deletes one of the user's own games with everything recorded about it:
  /// its plays and their photos, its box photo, its custom fields and its
  /// place on the shelf.
  Future<bool> deleteCustomGame(String id) {
    if (!_data.customGames.any((game) => game.id == id)) {
      return Future.value(false);
    }
    return _save((data) {
      return data.copyWith(
        customGames: [
          for (final game in data.customGames)
            if (game.id != id) game,
        ],
        plays: [
          for (final play in data.plays)
            if (play.gameId != id) play,
        ],
        owned: {
          for (final owned in data.owned)
            if (owned != id) owned,
        },
        fields: {...data.fields}..remove(id),
      );
    }, removeUnusedPhotos: true);
  }

  static const _backupApp = 'meeple_shelf';
  static const _backupVersion = 1;

  /// The whole collection, settings included, as a backup file: JSON with
  /// the photos embedded, unless [includePhotos] is false.
  Future<Uint8List> createBackup({
    required bool includePhotos,
    DateTime? now,
  }) async {
    final data = _data;
    final photos = <String, String>{};
    if (includePhotos) {
      for (final id in data.photoIds) {
        try {
          final bytes = await photoStorage.read(id);
          if (bytes != null) photos[id] = base64Encode(bytes);
        } catch (error) {
          debugPrint('Could not add a photo to the backup: $error');
        }
      }
    }
    // Encodes straight to bytes, without a second copy as one long string.
    final bytes = JsonUtf8Encoder().convert({
      'app': _backupApp,
      'backupVersion': _backupVersion,
      'createdAt': (now ?? DateTime.now()).toIso8601String(),
      'collection': data.toJson(),
      if (photos.isNotEmpty) 'photos': photos,
    });
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }

  /// Reads and checks a backup file. Throws a [FormatException] when it is
  /// not a backup, or was made by a newer version of the app.
  static CollectionBackup readBackup(Uint8List file) {
    try {
      // Decodes straight from the bytes, without a copy as one long string.
      final json =
          utf8.decoder.fuse(const JsonDecoder()).convert(file)
              as Map<String, dynamic>;
      if (json['app'] != _backupApp) {
        throw const FormatException('Not a Meeple Shelf backup');
      }
      final version = json['backupVersion'];
      if (version is! int || version > _backupVersion) {
        throw const FormatException('Unsupported backup version');
      }
      final createdAt = DateTime.parse(json['createdAt'] as String);
      final data = _CollectionData.fromJson(
        json['collection'] as Map<String, dynamic>,
      );
      final used = data.photoIds;
      used.forEach(validatePlayPhotoId);
      if (!data.customGames.every((game) => game.isCustom)) {
        throw const FormatException('A game of your own needs its own ID');
      }
      final photos = <String, Uint8List>{};
      final saved = json['photos'] as Map<String, dynamic>? ?? const {};
      for (final MapEntry(:key, :value) in saved.entries) {
        validatePlayPhotoId(key);
        // Photos the data does not use are left out.
        if (used.contains(key)) photos[key] = base64Decode(value as String);
      }
      return CollectionBackup._(createdAt, data, photos);
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Unreadable backup: $error');
    }
  }

  /// Replaces the whole collection, settings included, with [backup]. Its
  /// photos are written first, and the photos only the replaced data used
  /// are deleted afterwards. When saving fails, nothing changes.
  Future<bool> restoreBackup(CollectionBackup backup) {
    return _save(
      (_) => backup._data.copyWith(lastBackupAt: backup.createdAt),
      newPhotos: backup._photos,
      // A backup of this device brings back photos it still has.
      keepExistingPhotos: true,
      removeUnusedPhotos: true,
    );
  }

  /// Remembers that a backup made [at] was shared.
  Future<bool> markBackedUp(DateTime at) =>
      _save((data) => data.copyWith(lastBackupAt: at));

  /// The game [shared] is of, on this device: the same game when it is here,
  /// else one of the user's own games with the same title. Null when it
  /// would be added as a new game, or is a game this version does not know.
  BoardGame? sharedGame(SharedPlay shared) => _sharedGameIn(_data, shared);

  static BoardGame? _sharedGameIn(_CollectionData data, SharedPlay shared) {
    final id = shared.play.gameId;
    for (final game in data.customGames) {
      if (game.id == id) return game;
    }
    final catalogue = catalogueGameById(id);
    if (catalogue != null) return catalogue;
    final title = shared.customGame?.title.toLowerCase();
    if (title == null) return null;
    for (final game in data.customGames) {
      if (game.title.trim().toLowerCase() == title) return game;
    }
    return null;
  }

  /// The play an earlier import of [shared] saved, if there is one.
  GamePlay? importedPlay(SharedPlay shared) =>
      _importedPlayIn(_data, shared.sourceId);

  static GamePlay? _importedPlayIn(_CollectionData data, String? sourceId) {
    if (sourceId == null) return null;
    for (final play in data.plays) {
      if (play.sharedId == sourceId) return play;
    }
    return null;
  }

  /// Adds [shared] to the plays, or updates the play an earlier import of it
  /// saved, keeping that play's notes and photos; plays the user logged are
  /// never replaced. The player at index [you] gets the user's profile name,
  /// so the play counts as theirs. The sender's own game is added when it is
  /// not here yet, though not to the shelf. Returns the saved play, or null.
  Future<GamePlay?> importSharedPlay(SharedPlay shared, {int? you}) async {
    final name = profileName;
    final play = shared.play;
    final participants = [
      for (final (index, player) in play.participants.indexed)
        index == you && name.isNotEmpty
            ? PlayParticipant(name: name, score: player.score, won: player.won)
            : player,
    ];
    GamePlay? imported;
    final saved = await _save((data) {
      // Decided from the latest data, so two imports never add a game twice.
      final here = _sharedGameIn(data, shared);
      final added = here == null ? shared.customGame : null;
      final game = here ?? added;
      if (game == null) throw StateError('A game this version does not know');
      final earlier = _importedPlayIn(data, shared.sourceId);
      final result = GamePlay(
        id: earlier?.id,
        gameId: game.id,
        date: play.date,
        playerCount: play.playerCount,
        participants: participants,
        photoIds: earlier?.photoIds ?? const [],
        durationMinutes: play.durationMinutes,
        nobodyWon: play.nobodyWon,
        notes: earlier?.notes ?? '',
        sharedId: shared.sourceId,
      );
      imported = result;
      final plays = [
        for (final other in data.plays)
          if (other.id != earlier?.id) other,
      ];
      _insertByDate(plays, result);
      return data.copyWith(
        plays: plays,
        customGames: added == null ? null : [...data.customGames, added],
      );
    });
    return saved ? imported : null;
  }

  /// Gives the player called [from] (ignoring case and surrounding spaces)
  /// the name [to] in every play. Renaming to a name already in use merges
  /// the two players.
  Future<bool> renamePlayer(String from, String to) {
    final key = from.trim().toLowerCase();
    final name = to.trim();
    if (key.isEmpty || name.isEmpty) return Future.value(false);
    return _save(
      (data) => data.copyWith(
        plays: [
          for (final play in data.plays) play.withPlayerRenamed(key, name),
        ],
        contacts: _renamed(data.contacts, key, name),
        groups: [
          for (final group in data.groups)
            group.withMembers(_renamed(group.members, key, name)),
        ],
      ),
    );
  }

  /// [names] with [key] named [name], keeping one of any names that now match.
  static List<String> _renamed(List<String> names, String key, String name) {
    final seen = <String>{};
    final renamed = <String>[];
    for (final original in names) {
      final next = _nameKey(original) == key ? name : original;
      if (seen.add(_nameKey(next))) renamed.add(next);
    }
    return renamed;
  }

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
    bool keepExistingPhotos = false,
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
          final reused = newPhotos.keys.any(previous.photoIds.contains);
          if (reused && !keepExistingPhotos) {
            throw StateError('A new photo uses an existing photo ID.');
          }
          // Photos must be on disk before the collection points to them.
          for (final entry in newPhotos.entries) {
            // The same ID is the same photo: the file already there stays.
            if (previous.photoIds.contains(entry.key)) continue;
            writtenPhotos.add(entry.key);
            await photoStorage.write(entry.key, entry.value);
          }
        }
        await _write(jsonEncode(next.toJson()));
        _data = next;
      } catch (error) {
        // Photos the previous data uses stay, even when they were rewritten.
        await _deletePhotoFiles(
          writtenPhotos.where((id) => !previous.photoIds.contains(id)),
        );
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
    this.customGames = const [],
    this.lastBackupAt,
    this.contacts = const [],
    this.groups = const [],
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
      // Optional: collections saved before the user's own games have none.
      customGames: [
        for (final game in json['customGames'] as List<dynamic>? ?? [])
          BoardGame.fromJson(game as Map<String, dynamic>),
      ],
      lastBackupAt: switch (json['lastBackupAt']) {
        final String value => DateTime.tryParse(value),
        _ => null,
      },
      // Optional: collections saved before contacts have none.
      contacts: (json['contacts'] as List<dynamic>? ?? []).cast<String>(),
      groups: [
        for (final group in json['groups'] as List<dynamic>? ?? [])
          PlayerGroup.fromJson(group as Map<String, dynamic>),
      ],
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
  final List<BoardGame> customGames;
  final DateTime? lastBackupAt;
  final List<String> contacts;
  final List<PlayerGroup> groups;

  /// Every photo the collection uses, so none of them is cleaned up.
  Set<String> get photoIds => {
    for (final play in plays) ...play.photoIds,
    if (avatarPhotoId.isNotEmpty) avatarPhotoId,
    for (final game in customGames) ?game.coverPhotoId,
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
    List<BoardGame>? customGames,
    DateTime? lastBackupAt,
    List<String>? contacts,
    List<PlayerGroup>? groups,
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
    customGames: customGames ?? this.customGames,
    lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    contacts: contacts ?? this.contacts,
    groups: groups ?? this.groups,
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
    'customGames': [for (final game in customGames) game.toJson()],
    if (lastBackupAt case final at?) 'lastBackupAt': at.toIso8601String(),
    'contacts': contacts,
    'groups': [for (final group in groups) group.toJson()],
  };
}
