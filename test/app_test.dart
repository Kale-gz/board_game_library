import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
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

  /// Opens the Plays tab and taps the play listed under [title].
  Future<void> openPlay(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  testWidgets('uses English on an unsupported device language', (tester) async {
    await startApp(tester, const Locale('fr'));
    expect(find.text('My shelf'), findsOneWidget);
    expect(find.text('Browse the catalogue'), findsOneWidget);
  });

  testWidgets('uses Italian when the device language is Italian', (
    tester,
  ) async {
    await startApp(tester, const Locale('it', 'IT'));
    expect(find.text('La mia libreria'), findsOneWidget);
    expect(find.byTooltip('Catalogo'), findsOneWidget);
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
      await tester.tap(find.byTooltip('Shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Azul'), findsOneWidget);
      expect(find.text('1 game on your shelf'), findsOneWidget);
      await tester.tap(find.byTooltip('Plays'));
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

    await tester.tap(find.byTooltip('Plays'));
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

    await tester.tap(find.byTooltip('Plays'));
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

    await tester.tap(find.byTooltip('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Share image'), findsNothing);
    expect(find.text('Share link'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('opens the share preview from the play menu', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Plays'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Share link'), findsOneWidget);
    await tester.tap(find.text('Share image'));
    await tester.pumpAndSettle();
    expect(find.text('Share result'), findsOneWidget);
  });

  testWidgets('opens a play from the journal with all its details', (
    tester,
  ) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        durationMinutes: 45,
        notes: 'Close game',
        participants: const [PlayParticipant(name: 'Ada', score: 87)],
      ),
    );
    await tester.pumpAndSettle();

    await openPlay(tester, 'Azul');
    expect(find.text('Play details'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('Close game'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
  });

  testWidgets('edits a play from its page', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();
    await openPlay(tester, 'Azul');

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Duration in minutes (optional)'),
      '50',
    );
    await tester.tap(find.text('Save play'));
    await tester.pumpAndSettle();
    expect(store.plays.single.durationMinutes, 50);
    expect(find.text('50 min'), findsOneWidget);
  });

  testWidgets('deletes a play from its page and offers undo', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    final play = GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11));
    await store.savePlay(play);
    await tester.pumpAndSettle();
    await openPlay(tester, 'Azul');

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Play details'), findsNothing);
    expect(store.plays, isEmpty);
    expect(find.text('Play deleted'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.plays.single.id, play.id);
  });

  testWidgets('shares a play and opens its game from the play page', (
    tester,
  ) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();
    await openPlay(tester, 'Azul');

    // Share offers the image or a link to import.
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Share link'), findsOneWidget);
    await tester.tap(find.text('Share image'));
    await tester.pumpAndSettle();
    expect(find.text('Share result'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open game page'));
    await tester.pumpAndSettle();
    expect(find.text('Game details'), findsOneWidget);
  });

  testWidgets('offers only Delete on the page of an unlisted game', (
    tester,
  ) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'retired-game', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();
    await openPlay(tester, 'Game no longer in the catalogue');

    expect(find.text('Play details'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Share'), findsNothing);
    expect(find.byTooltip('Delete'), findsOneWidget);
  });

  testWidgets('changes the main colour from Settings', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.colorScheme.primary, const Color(0xFF91472F));
    expect(app.darkTheme?.colorScheme.primary, const Color(0xFFFFB59B));

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ocean'));
    await tester.pumpAndSettle();

    expect(store.themeColor, ThemeColor.ocean);
    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      app.theme?.colorScheme.primary,
      ColorScheme.fromSeed(seedColor: ThemeColor.ocean.seed).primary,
    );
  });

  testWidgets('notices a play deleted from the game page', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();
    await openPlay(tester, 'Azul');
    await tester.tap(find.text('Open game page'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byIcon(Icons.more_vert), 200);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('This play has been deleted.'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Share'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgets('ignores a second delete while the first is saving', (
    tester,
  ) async {
    var slow = false;
    final saving = Completer<void>();
    String? data;
    final store = CollectionStore(
      read: () async => data,
      write: (value) async {
        if (slow) await saving.future;
        data = value;
      },
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(MeepleShelfApp(store: store));
    await tester.pumpAndSettle();
    await store.savePlay(
      GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
    );
    await tester.pumpAndSettle();
    await openPlay(tester, 'Azul');

    slow = true;
    await tester.tap(find.byTooltip('Delete'));
    await tester.pump();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pump();
    saving.complete();
    await tester.pumpAndSettle();

    expect(store.plays, isEmpty);
    expect(find.text('Play journal'), findsOneWidget);
    expect(find.text('Play deleted'), findsOneWidget);
  });

  testWidgets('logs a play from a long press on the shelf', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.toggleOwned('azul');
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Azul'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log a play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save play'));
    await tester.pumpAndSettle();
    expect(store.playsFor('azul'), hasLength(1));
    expect(find.text('1 play'), findsOneWidget);
  });

  testWidgets('removes a game from the shelf and offers undo', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    for (final id in ['azul', 'catan']) {
      await store.toggleOwned(id);
    }
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Azul'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from my shelf'));
    await tester.pumpAndSettle();
    expect(store.owns('azul'), isFalse);
    expect(find.text('Azul removed from your shelf'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.ownedIds, ['azul', 'catan']);
  });

  testWidgets('sorts the shelf by most played', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    for (final id in ['azul', 'carcassonne', 'codenames']) {
      await store.toggleOwned(id);
    }
    for (final id in ['codenames', 'codenames', 'carcassonne']) {
      await store.savePlay(GamePlay(gameId: id, date: DateTime(2026, 12, 1)));
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('A–Z'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Most played'));
    await tester.pumpAndSettle();

    double left(String title) => tester.getTopLeft(find.text(title)).dx;
    expect(left('Codenames'), lessThan(left('Carcassonne')));
    expect(left('Carcassonne'), lessThan(left('Azul')));
  });

  testWidgets('shows only the games that fit tonight', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    for (final id in ['azul', 'codenames', '7-wonders']) {
      await store.toggleOwned(id);
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tonight'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show games'));
    await tester.pumpAndSettle();

    expect(find.text('Azul'), findsNothing);
    expect(find.text('Codenames'), findsOneWidget);
    expect(find.text('7 Wonders'), findsOneWidget);
    expect(find.text('2 of 3 games fit'), findsOneWidget);
    expect(find.text('6 players'), findsOneWidget);
  });

  testWidgets('offers to clear a filter that nothing fits', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.toggleOwned('jaipur');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tonight'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show games'));
    await tester.pumpAndSettle();
    expect(find.text('None of your games fit tonight.'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Jaipur'), findsOneWidget);
  });

  testWidgets('marks play counts and long-unplayed games', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    for (final id in ['azul', 'catan']) {
      await store.toggleOwned(id);
    }
    final today = DateUtils.dateOnly(DateTime.now());
    for (var i = 0; i < 2; i++) {
      await store.savePlay(
        GamePlay(
          gameId: 'azul',
          date: today.subtract(const Duration(days: 10)),
        ),
      );
    }
    await store.savePlay(
      GamePlay(
        gameId: 'catan',
        date: today.subtract(const Duration(days: 400)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 plays'), findsOneWidget);
    expect(find.text('1 play'), findsOneWidget);
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);
  });

  testWidgets('adds a game from the + menu and offers undo', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await store.toggleOwned('codenames');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Log, add or import a play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a game'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a game to put on your shelf.'), findsOneWidget);
    // Games already on the shelf are not offered again.
    final picker = find.byType(BottomSheet);
    expect(
      find.descendant(of: picker, matching: find.text('Codenames')),
      findsNothing,
    );
    await tester.tap(find.descendant(of: picker, matching: find.text('Azul')));
    await tester.pumpAndSettle();
    expect(store.owns('azul'), isTrue);
    expect(find.text('Azul added to your shelf'), findsOneWidget);
    expect(find.text('2 games on your shelf'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.owns('azul'), isFalse);
  });

  testWidgets('switches pages from the floating toolbar', (tester) async {
    await startApp(tester, const Locale('en'));

    await tester.tap(find.byTooltip('Catalogue'));
    await tester.pumpAndSettle();
    expect(find.text('Search by game title'), findsOneWidget);
    await tester.tap(find.byTooltip('Plays'));
    await tester.pumpAndSettle();
    expect(find.text('Play journal'), findsOneWidget);
    await tester.tap(find.byTooltip('Shelf'));
    await tester.pumpAndSettle();
    expect(find.text('Room for your first game'), findsOneWidget);
  });

  testWidgets('logs a play from the + menu', (tester) async {
    final store = await startApp(tester, const Locale('en'));

    await tester.tap(find.byTooltip('Log, add or import a play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log a play'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the game you played.'), findsOneWidget);
    await tester.tap(find.text('Azul'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save play'));
    await tester.pumpAndSettle();
    expect(store.playsFor('azul'), hasLength(1));
  });

  testWidgets('renames the library from Settings', (tester) async {
    final store = await startApp(tester, const Locale('en'));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Library name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Casa Rossi');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.libraryName, 'Casa Rossi');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Casa Rossi'), findsOneWidget);
    expect(find.text('My shelf'), findsNothing);
  });

  testWidgets('opens the Stats tab from the toolbar', (tester) async {
    await startApp(tester, const Locale('en'));
    await tester.tap(find.byTooltip('Stats'));
    await tester.pumpAndSettle();

    expect(find.text('Log a play to see stats here.'), findsOneWidget);
  });

  testWidgets('opens the profile from the top bar', (tester) async {
    await startApp(tester, const Locale('en'));
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Add your name'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('My shelf'), findsOneWidget);
  });

  testWidgets('gives pop-up menus rounded corners', (tester) async {
    await startApp(tester, const Locale('en'));
    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;

    // Menus such as the sort and the ⋮ menus.
    expect(theme.popupMenuTheme.shape, isA<RoundedRectangleBorder>());
    // Anchored menus such as the + menu.
    expect(
      theme.menuTheme.style?.shape?.resolve(const <WidgetState>{}),
      isA<RoundedRectangleBorder>(),
    );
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
    expect(find.text('My shelf'), findsOneWidget);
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
    expect(find.text('My shelf'), findsOneWidget);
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
