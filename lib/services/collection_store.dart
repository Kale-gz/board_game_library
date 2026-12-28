import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CollectionStore extends ChangeNotifier {
  CollectionStore({
    required Future<String?> Function() read,
    required Future<void> Function(String) write,
  }) : _read = read,
       _write = write;

  factory CollectionStore.local() {
    const key = 'meeple_shelf.collection';
    final preferences = SharedPreferencesAsync();
    return CollectionStore(
      read: () => preferences.getString(key),
      write: (value) => preferences.setString(key, value),
    );
  }

  final Future<String?> Function() _read;
  final Future<void> Function(String) _write;
  _CollectionData _data = const _CollectionData();
  Future<void> _pendingWrite = Future<void>.value();
  bool _loaded = false;
  bool _disposed = false;

  String get language => _data.language;
  String get appearance => _data.appearance;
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

  bool owns(String gameId) => _data.owned.contains(gameId);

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

  Future<bool> addPlay(GamePlay play) {
    return _save((data) {
      final plays = [...data.plays];
      final position = plays.indexWhere(
        (older) => !older.date.isAfter(play.date),
      );
      plays.insert(position == -1 ? plays.length : position, play);
      return data.copyWith(plays: plays);
    });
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

  Future<bool> setLanguage(String language) =>
      _save((data) => data.copyWith(language: language));

  Future<bool> setAppearance(String appearance) =>
      _save((data) => data.copyWith(appearance: appearance));

  Future<bool> _save(_CollectionData Function(_CollectionData) update) {
    // Calculate each change from the most recent successfully saved snapshot.
    final result = _pendingWrite.then((_) async {
      if (!_loaded || _disposed) return false;
      final next = update(_data);
      try {
        await _write(jsonEncode(next.toJson()));
      } on Exception {
        return false;
      }
      _data = next;
      if (!_disposed) notifyListeners();
      return true;
    });
    _pendingWrite = result.then<void>((_) {});
    return result;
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
  });

  factory _CollectionData.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported collection version');
    }
    final plays = (json['plays'] as List<dynamic>)
        .map((play) => GamePlay.fromJson(play as Map<String, dynamic>))
        .toList();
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
    );
  }

  final Set<String> owned;
  final List<GamePlay> plays;
  final Map<String, Map<String, String>> fields;
  final String language;
  final String appearance;

  _CollectionData copyWith({
    Set<String>? owned,
    List<GamePlay>? plays,
    Map<String, Map<String, String>>? fields,
    String? language,
    String? appearance,
  }) => _CollectionData(
    owned: owned ?? this.owned,
    plays: plays ?? this.plays,
    fields: fields ?? this.fields,
    language: language ?? this.language,
    appearance: appearance ?? this.appearance,
  );

  Map<String, Object> toJson() => {
    'version': 1,
    'owned': owned.toList(),
    'plays': plays.map((play) => play.toJson()).toList(),
    'fields': fields,
    'language': language,
    'appearance': appearance,
  };
}
