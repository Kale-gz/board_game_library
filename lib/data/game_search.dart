import 'package:my_boardgame_app/models/board_game.dart';

/// Whether [game]'s title or one of its aliases contains [query], ignoring
/// case and common accents: "sette" finds 7 Wonders by its Italian alias.
/// An empty query matches every game.
bool gameMatchesSearch(BoardGame game, String query) {
  final wanted = _normalize(query.trim());
  return [
    game.title,
    ...game.aliases,
  ].any((name) => _normalize(name).contains(wanted));
}

String _normalize(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[àáâä]'), 'a')
    .replaceAll(RegExp('[èéêë]'), 'e')
    .replaceAll(RegExp('[ìíîï]'), 'i')
    .replaceAll(RegExp('[òóôö]'), 'o')
    .replaceAll(RegExp('[ùúûü]'), 'u');
