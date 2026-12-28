import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';

void main() {
  testWidgets('saves and edits player names, scores and multiple photos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 830);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    final game = boardGameCatalogue.singleWhere((game) => game.id == 'azul');
    final first = image.encodePng(image.Image(width: 2, height: 2));
    final second = image.encodePng(image.Image(width: 4, height: 4));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => PlayDialog(
                  game: game,
                  store: store,
                  play: store.plays.firstOrNull,
                  pickPhotos: () async => [first, second],
                ),
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    );

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> enter(Finder finder, String value) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.enterText(finder, value);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Open editor'));
    await enter(
      find.widgetWithText(TextFormField, 'Number of players (optional)'),
      '3',
    );
    await tap(find.text('Add player details'));
    await enter(
      find.widgetWithText(TextFormField, 'Name (optional)').first,
      'Ada',
    );
    await enter(
      find.widgetWithText(TextFormField, 'Score (optional)').first,
      '-2.5',
    );
    await tap(find.text('Add player details'));
    await enter(
      find.widgetWithText(TextFormField, 'Name (optional)').last,
      'Bruno',
    );
    await enter(
      find.widgetWithText(TextFormField, 'Score (optional)').last,
      '0',
    );
    await tap(find.text('Add photos'));
    expect(find.byTooltip('Remove photo 1'), findsOneWidget);
    expect(find.byTooltip('Remove photo 2'), findsOneWidget);
    await tap(find.text('Save play'));

    final play = store.plays.single;
    expect(play.playerCount, 3);
    expect(play.participants.map((player) => player.name), ['Ada', 'Bruno']);
    expect(play.participants.map((player) => player.score), [-2.5, 0]);
    expect(play.photoIds, hasLength(2));
    expect(await store.photoStorage.read(play.photoIds.first), first);
    expect(await store.photoStorage.read(play.photoIds.last), second);

    await tap(find.text('Open editor'));
    expect(find.text('Edit play'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('-2.5'), findsOneWidget);
    await tap(find.byTooltip('Remove photo 1'));
    expect(await store.photoStorage.read(play.photoIds.first), first);
    await tap(find.text('Save play'));
    expect(store.plays.single.id, play.id);
    expect(store.plays.single.photoIds, [play.photoIds.last]);
    expect(await store.photoStorage.read(play.photoIds.first), isNull);
    expect(tester.takeException(), isNull);
  });
}
