enum PlayOutcome { unrecorded, win, loss, draw }

class GamePlay {
  const GamePlay({
    required this.gameId,
    required this.date,
    this.playerCount,
    this.durationMinutes,
    this.outcome = PlayOutcome.unrecorded,
    this.notes = '',
  });

  factory GamePlay.fromJson(Map<String, dynamic> json) {
    return GamePlay(
      gameId: json['gameId'] as String,
      date: DateTime.parse(json['date'] as String),
      playerCount: json['playerCount'] as int?,
      durationMinutes: json['durationMinutes'] as int?,
      outcome: PlayOutcome.values.byName(json['outcome'] as String),
      notes: json['notes'] as String,
    );
  }

  final String gameId;
  final DateTime date;
  final int? playerCount;
  final int? durationMinutes;
  final PlayOutcome outcome;
  final String notes;

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'date': date.toIso8601String(),
    'playerCount': playerCount,
    'durationMinutes': durationMinutes,
    'outcome': outcome.name,
    'notes': notes,
  };
}
