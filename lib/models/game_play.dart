import 'package:my_boardgame_app/models/local_id.dart';

/// A result from the user's point of view.
enum PlayOutcome { unrecorded, win, loss, draw }

String newPlayPhotoId() => 'photo-${newLocalId()}';

class PlayParticipant {
  const PlayParticipant({this.name = '', this.score, this.won = false});

  factory PlayParticipant.fromJson(Map<String, dynamic> json) =>
      PlayParticipant(
        name: json['name'] as String? ?? '',
        score: json['score'] as num?,
        won: json['won'] == true,
      );

  final String name;
  final num? score;

  /// A play can have any number of winners, such as a tie or a co-op win.
  final bool won;

  Map<String, Object?> toJson() => {
    'name': name,
    'score': score,
    if (won) 'won': true,
  };
}

class GamePlay {
  /// Pass the [id] of an existing play to edit or restore it; otherwise a new
  /// one is generated.
  GamePlay({
    String? id,
    required this.gameId,
    required this.date,
    this.playerCount,
    List<PlayParticipant> participants = const [],
    List<String> photoIds = const [],
    this.durationMinutes,
    this.nobodyWon = false,
    this.legacyOutcome = PlayOutcome.unrecorded,
    this.notes = '',
    this.sharedId,
  }) : id = id ?? newLocalId(),
       participants = List.unmodifiable(participants),
       photoIds = List.unmodifiable(photoIds);

  /// Plays saved before IDs were introduced use [fallbackId], which must stay
  /// the same on every load until the next save stores it.
  factory GamePlay.fromJson(Map<String, dynamic> json, {String? fallbackId}) {
    return GamePlay(
      id: json['id'] as String? ?? fallbackId,
      gameId: json['gameId'] as String,
      date: DateTime.parse(json['date'] as String),
      playerCount: json['playerCount'] as int?,
      participants: [
        for (final participant in json['participants'] as List<dynamic>? ?? [])
          PlayParticipant.fromJson(participant as Map<String, dynamic>),
      ],
      photoIds: (json['photoIds'] as List<dynamic>? ?? []).cast<String>(),
      durationMinutes: json['durationMinutes'] as int?,
      nobodyWon: json['nobodyWon'] == true,
      legacyOutcome: PlayOutcome.values.byName(json['outcome'] as String),
      notes: json['notes'] as String,
      sharedId: json['sharedId'] as String?,
    );
  }

  /// Identifies the play for editing and deletion. Never shown to the user.
  final String id;
  final String gameId;
  final DateTime date;
  final int? playerCount;
  final List<PlayParticipant> participants;
  final List<String> photoIds;
  final int? durationMinutes;

  /// Recorded with no winner at all, such as a lost co-op game.
  final bool nobodyWon;

  /// The single result plays had before winners could be marked. It stays
  /// until the play is given winners or [nobodyWon]; new plays leave it
  /// unrecorded.
  final PlayOutcome legacyOutcome;
  final String notes;

  /// For a play imported from a friend's link: the ID it has on their phone.
  /// Importing the same link again updates this play. Plays the user logged
  /// have none, so an import never replaces them.
  final String? sharedId;

  bool get hasWinners => participants.any((player) => player.won);

  /// This play with the player called [key] (lowercase, without surrounding
  /// spaces) named [name] instead; the same play when nobody matches.
  GamePlay withPlayerRenamed(String key, String name) {
    bool matches(PlayParticipant player) =>
        player.name.trim().toLowerCase() == key;
    if (!participants.any(matches)) return this;
    return GamePlay(
      id: id,
      gameId: gameId,
      date: date,
      playerCount: playerCount,
      participants: [
        for (final player in participants)
          matches(player)
              ? PlayParticipant(
                  name: name,
                  score: player.score,
                  won: player.won,
                )
              : player,
      ],
      photoIds: photoIds,
      durationMinutes: durationMinutes,
      nobodyWon: nobodyWon,
      legacyOutcome: legacyOutcome,
      notes: notes,
      sharedId: sharedId,
    );
  }

  /// The players worth listing (named, scored or winners): the winners first,
  /// then the others in the order they were entered. The highest score is
  /// not assumed to win, since in some games the lowest does. [index] is the
  /// player's row, which names unnamed players ("Player 2").
  List<({int index, PlayParticipant player})> get leaderboard {
    final listed = [
      for (final (index, player) in participants.indexed)
        if (player.won || player.name.isNotEmpty || player.score != null)
          (index: index, player: player),
    ];
    return [
      ...listed.where((entry) => entry.player.won),
      ...listed.where((entry) => !entry.player.won),
    ];
  }

  /// The result for the player called [name] (the app's user), matched
  /// without regard to case or surrounding spaces. Once winners or
  /// [nobodyWon] are marked, a [name] that is missing or not among the
  /// players has no result, so plays never count only as losses or only as
  /// wins.
  PlayOutcome outcomeFor(String? name) {
    if (!nobodyWon && !hasWinners) return legacyOutcome;
    final you = name?.trim().toLowerCase() ?? '';
    final yours = [
      for (final player in participants)
        if (you.isNotEmpty && player.name.trim().toLowerCase() == you) player,
    ];
    if (yours.isEmpty) return PlayOutcome.unrecorded;
    return yours.any((player) => player.won)
        ? PlayOutcome.win
        : PlayOutcome.loss;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'gameId': gameId,
    'date': date.toIso8601String(),
    'playerCount': playerCount,
    if (participants.isNotEmpty)
      'participants': participants.map((player) => player.toJson()).toList(),
    if (photoIds.isNotEmpty) 'photoIds': photoIds,
    'durationMinutes': durationMinutes,
    if (nobodyWon) 'nobodyWon': true,
    // Always written, because older versions of the app require it.
    'outcome': legacyOutcome.name,
    'notes': notes,
    if (sharedId != null) 'sharedId': sharedId,
  };
}
