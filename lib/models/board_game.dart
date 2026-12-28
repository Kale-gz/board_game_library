/// A base game in the shelf catalogue. Play time is a typical session length.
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
  });

  final String id;
  final String title;
  final int year;
  final int minPlayers;
  final int maxPlayers;
  final int playMinutes;
  final String descriptionEn;
  final String descriptionIt;
  final List<String> aliases;

  /// Set only after the artwork is cleared for use and registered in pubspec.
  /// When absent, the cover widget paints an original thematic illustration.
  final String? publisherCoverAsset;
}
