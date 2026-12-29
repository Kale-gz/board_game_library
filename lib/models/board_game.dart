import 'package:my_boardgame_app/models/local_id.dart';

const _customIdPrefix = 'custom-';

/// An ID for a game the user adds themselves.
String newCustomGameId() => '$_customIdPrefix${newLocalId()}';

/// A base game: one from the shelf catalogue, or one the user added
/// themselves ([isCustom]). Play time is a typical session length.
class BoardGame {
  const BoardGame({
    required this.id,
    required this.title,
    required this.year,
    required this.minPlayers,
    required this.maxPlayers,
    required this.playMinutes,
    required this.descriptionEn,
    required this.descriptionIt,
    this.aliases = const [],
    this.publisherCoverAsset,
    this.coverPhotoId,
  });

  /// A game the user adds, with one description whatever the app's language.
  const BoardGame.custom({
    required this.id,
    required this.title,
    required this.minPlayers,
    required this.maxPlayers,
    required this.playMinutes,
    this.year,
    String description = '',
    this.coverPhotoId,
  }) : descriptionEn = description,
       descriptionIt = description,
       aliases = const [],
       publisherCoverAsset = null;

  factory BoardGame.fromJson(Map<String, dynamic> json) => BoardGame.custom(
    id: json['id'] as String,
    title: json['title'] as String,
    minPlayers: json['minPlayers'] as int,
    maxPlayers: json['maxPlayers'] as int,
    playMinutes: json['playMinutes'] as int,
    year: json['year'] as int?,
    description: json['description'] as String? ?? '',
    coverPhotoId: json['coverPhotoId'] as String?,
  );

  final String id;
  final String title;

  /// Unknown for some of the user's own games.
  final int? year;
  final int minPlayers;
  final int maxPlayers;
  final int playMinutes;
  final String descriptionEn;
  final String descriptionIt;
  final List<String> aliases;

  /// Set only after the artwork is cleared for use and registered in pubspec.
  /// When absent, the cover widget paints an original thematic illustration.
  final String? publisherCoverAsset;

  /// A photo of the box, for the user's own games.
  final String? coverPhotoId;

  bool get isCustom => id.startsWith(_customIdPrefix);

  /// This game with the box photo [id], or without a photo when null.
  BoardGame withCoverPhoto(String? id) => BoardGame.custom(
    id: this.id,
    title: title,
    minPlayers: minPlayers,
    maxPlayers: maxPlayers,
    playMinutes: playMinutes,
    year: year,
    description: descriptionEn,
    coverPhotoId: id,
  );

  /// Saves the user's own games; catalogue games are never stored.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'minPlayers': minPlayers,
    'maxPlayers': maxPlayers,
    'playMinutes': playMinutes,
    if (year != null) 'year': year,
    if (descriptionEn.isNotEmpty) 'description': descriptionEn,
    if (coverPhotoId != null) 'coverPhotoId': coverPhotoId,
  };
}
