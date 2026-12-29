import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/models/board_game.dart';

void main() {
  test('saves your own games and reads them back', () {
    const game = BoardGame.custom(
      id: 'custom-1',
      title: 'Brass',
      minPlayers: 2,
      maxPlayers: 4,
      playMinutes: 120,
      year: 2018,
      description: 'Canals and railways.',
      coverPhotoId: 'photo-1',
    );
    final read = BoardGame.fromJson(game.toJson());

    expect(read.id, 'custom-1');
    expect(read.isCustom, isTrue);
    expect(read.title, 'Brass');
    expect(read.year, 2018);
    expect(read.minPlayers, 2);
    expect(read.maxPlayers, 4);
    expect(read.playMinutes, 120);
    // One description, whatever the app's language.
    expect(read.descriptionEn, 'Canals and railways.');
    expect(read.descriptionIt, 'Canals and railways.');
    expect(read.coverPhotoId, 'photo-1');
  });

  test('leaves out what was not given', () {
    final read = BoardGame.fromJson({
      'id': 'custom-2',
      'title': 'Napkin game',
      'minPlayers': 1,
      'maxPlayers': 1,
      'playMinutes': 10,
    });

    expect(read.year, isNull);
    expect(read.descriptionEn, isEmpty);
    expect(read.coverPhotoId, isNull);
    expect(read.withCoverPhoto('photo-2').coverPhotoId, 'photo-2');
  });

  test('tells your own games from the catalogue', () {
    expect(catalogueGameById('azul')!.isCustom, isFalse);
    expect(newCustomGameId(), startsWith('custom-'));
    expect(newCustomGameId(), isNot(newCustomGameId()));
  });
}
