import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/data/game_search.dart';

void main() {
  test('matches titles and aliases, ignoring case and accents', () {
    final wonders = catalogueGameById('7-wonders')!;

    expect(gameMatchesSearch(wonders, 'WONDERS'), isTrue);
    expect(gameMatchesSearch(wonders, 'sette'), isTrue);
    expect(gameMatchesSearch(wonders, 'mèravig'), isTrue);
    expect(gameMatchesSearch(wonders, '  '), isTrue);
    expect(gameMatchesSearch(wonders, 'azul'), isFalse);
  });

  test('finds the catalogue game with exactly that name', () {
    expect(catalogueGameNamed('  AZUL ')?.id, 'azul');
    // A partial name is a different game.
    expect(catalogueGameNamed('Azu'), isNull);
    expect(catalogueGameNamed(''), isNull);
  });
}
