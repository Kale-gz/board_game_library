import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  Future<CollectionStore> startApp(WidgetTester tester, Locale locale) async {
    String? data;
    final store = CollectionStore(
      read: () async => data,
      write: (value) async {
        data = value;
      },
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    tester.binding.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(MeepleShelfApp(store: store));
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('uses English on an unsupported device language', (tester) async {
    await startApp(tester, const Locale('fr'));
    expect(find.text('My library'), findsOneWidget);
    expect(find.text('Browse the catalogue'), findsOneWidget);
  });

  testWidgets('uses Italian when the device language is Italian', (
    tester,
  ) async {
    await startApp(tester, const Locale('it', 'IT'));
    expect(find.text('La mia libreria'), findsOneWidget);
    expect(find.text('Catalogo'), findsOneWidget);
  });

  testWidgets('saves language and appearance changes from Settings', (
    tester,
  ) async {
    final store = await startApp(tester, const Locale('en'));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Device language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Italiano').last);
    await tester.pumpAndSettle();
    expect(find.text('Impostazioni'), findsOneWidget);
    expect(store.language, 'it');

    await tester.tap(find.text('Sistema'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scuro').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(store.appearance, 'dark');
  });

  testWidgets(
    'logs an unowned game, edits its details and adds it to the shelf',
    (tester) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = await startApp(tester, const Locale('en'));

      await tester.tap(find.text('Browse the catalogue'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'azul');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Azul'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log a play'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Duration in minutes (optional)'),
        '45',
      );
      await tester.tap(find.text('Save play'));
      await tester.pumpAndSettle();
      expect(store.owns('azul'), isFalse);
      expect(store.playsFor('azul').single.durationMinutes, 45);

      await tester.scrollUntilVisible(
        find.text('Add a field').hitTestable(),
        180,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a field'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Field name'),
        'Edition',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Value'),
        'Travel',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(store.fieldsFor('azul'), {'Edition': 'Travel'});

      await tester.scrollUntilVisible(
        find.text('Add to my shelf').hitTestable(),
        -180,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to my shelf'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Azul'), findsOneWidget);
      expect(find.text('1 game on your shelf'), findsOneWidget);
      await tester.tap(find.text('Plays'));
      await tester.pumpAndSettle();
      expect(find.text('Azul'), findsOneWidget);
      expect(find.text('1 play logged'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shows a fixed player count without a range', (tester) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await startApp(tester, const Locale('en'));

    await tester.tap(find.text('Browse the catalogue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'jaipur');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jaipur'));
    await tester.pumpAndSettle();
    expect(find.text('2 players'), findsOneWidget);
    expect(find.text('2–2 players'), findsNothing);
  });

  testWidgets('edits a play from the journal', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    final play = GamePlay(
      gameId: 'azul',
      date: DateTime(2025, 10, 11),
      notes: 'Close game',
    );
    await store.savePlay(play);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit play'), findsOneWidget);
    expect(find.text('Close game'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duration in minutes (optional)'),
      '50',
    );
    await tester.tap(find.text('Save play'));
    await tester.pumpAndSettle();
    expect(store.plays.single.id, play.id);
    expect(store.plays.single.durationMinutes, 50);
  });

  testWidgets('deletes a play from the journal and undoes it', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    final play = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11));
    await store.savePlay(play);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(store.plays, isEmpty);
    expect(find.text('Play deleted'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.plays.single.id, play.id);
  });

  testWidgets('offers only Delete for unlisted games', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'retired-game', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Share'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('opens the share preview from the play menu', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Share result'), findsOneWidget);
  });

  testWidgets('opens the collection when loading is retried', (tester) async {
    var fail = true;
    final store = CollectionStore(
      read: () async {
        if (fail) throw StateError('test read error');
        return null;
      },
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(MeepleShelfApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('My library'), findsOneWidget);
  });

  testWidgets('offers an empty collection when saved data is unreadable', (
    tester,
  ) async {
    var data = 'not json';
    String? backup;
    final store = CollectionStore(
      read: () async => data,
      write: (value) async {
        data = value;
      },
      backup: (value) async {
        backup = value;
      },
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(MeepleShelfApp(store: store));
    await tester.pumpAndSettle();
    expect(
      find.text('Your saved collection could not be opened.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Start with an empty collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start fresh'));
    await tester.pumpAndSettle();
    expect(find.text('My library'), findsOneWidget);
    expect(backup, 'not json');
  });

  test('both locales provide update messages', () async {
    for (final language in ['en', 'it']) {
      final l10n = await AppLocalizations.delegate.load(Locale(language));
      expect(l10n.updateReady, isNotEmpty);
      expect(l10n.updateRestart, language == 'en' ? 'Restart' : 'Riavvia');
      expect(l10n.updateInstallFailed, isNotEmpty);
    }
  });
}
