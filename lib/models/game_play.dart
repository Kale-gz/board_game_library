import 'dart:math' as math;

enum PlayOutcome { unrecorded, win, loss, draw }

final _random = math.Random();

/// Unique on one device: a microsecond timestamp plus a random suffix.
String _newPlayId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
    '${_random.nextInt(0x7fffffff).toRadixString(36)}';

class GamePlay {
  /// Pass the [id] of an existing play to edit or restore it; otherwise a new
  /// one is generated.
  GamePlay({
    String? id,
    required this.gameId,
    required this.date,
    this.playerCount,
    this.durationMinutes,
    this.outcome = PlayOutcome.unrecorded,
    this.notes = '',
  }) : id = id ?? _newPlayId();

  /// Plays saved before IDs were introduced use [fallbackId], which must stay
  /// the same on every load until the next save stores it.
  factory GamePlay.fromJson(Map<String, dynamic> json, {String? fallbackId}) {
    return GamePlay(
      id: json['id'] as String? ?? fallbackId,
      gameId: json['gameId'] as String,
      date: DateTime.parse(json['date'] as String),
      playerCount: json['playerCount'] as int?,
      durationMinutes: json['durationMinutes'] as int?,
      outcome: PlayOutcome.values.byName(json['outcome'] as String),
      notes: json['notes'] as String,
    );
  }

  /// Identifies the play for editing and deletion. Never shown to the user.
  final String id;
  final String gameId;
  final DateTime date;
  final int? playerCount;
  final int? durationMinutes;
  final PlayOutcome outcome;
  final String notes;

  Map<String, Object?> toJson() => {
    'id': id,
    'gameId': gameId,
    'date': date.toIso8601String(),
    'playerCount': playerCount,
    'durationMinutes': durationMinutes,
    'outcome': outcome.name,
    'notes': notes,
  };
}
