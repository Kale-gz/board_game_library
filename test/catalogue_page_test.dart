import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/pages/catalogue_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  testWidgets('puts a game on the shelf and takes it off, with Undo', (
    tester,
  ) async {
    final store = await _openStore();
    await _pump(tester, store);

    await tester.tap(find.byTooltip('Add Azul to my shelf'));
    await tester.pumpAndSettle();
    expect(store.owns('azul'), isTrue);
    expect(find.text('Azul added to your shelf'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.owns('azul'), isFalse);

    await store.toggleOwned('catan');
    await store.toggleOwned('azul');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Catan from my shelf'));
    await tester.pumpAndSettle();
    expect(store.owns('catan'), isFalse);
    expect(find.text('Catan removed from your shelf'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    // Undo puts it back in its place, before Azul.
    expect(store.ownedIds, ['catan', 'azul']);
  });

  testWidgets('filters by players, time and shelf', (tester) async {
    final store = await _openStore();
    await store.toggleOwned('codenames');
    await _pump(tester, store);

    await tester.tap(find.text('Players & time'));
    await tester.pumpAndSettle();
    expect(find.text('Which games fit?'), findsOneWidget);
    await tester.tap(find.text('6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show games'));
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsNothing);
    expect(find.text('Codenames'), findsOneWidget);
    expect(find.text('6 players'), findsOneWidget);

    await tester.tap(find.text('Not on my shelf'));
    await tester.pumpAndSettle();
    expect(find.text('Codenames'), findsNothing);
    expect(find.text('7 Wonders'), findsOneWidget);
  });

  testWidgets('offers to clear filters that nothing fits', (tester) async {
    final store = await _openStore();
    await _pump(tester, store);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.tap(find.text('Not on my shelf'));
    await tester.pumpAndSettle();
    expect(find.text('No games match your search.'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsOneWidget);
  });

  testWidgets('sorts your games and the catalogue', (tester) async {
    final store = await _openStore();
    for (final (title, minutes) in [('Long', 240), ('Quick', 15)]) {
      await store.saveCustomGame(
        BoardGame.custom(
          id: newCustomGameId(),
          title: title,
          minPlayers: 2,
          maxPlayers: 4,
          playMinutes: minutes,
        ),
      );
    }
    await _pump(tester, store);
    // Cards sit side by side in the grid: reading order is top to bottom,
    // then left to right within a row.
    bool comesBefore(String first, String second) {
      final a = tester.getTopLeft(find.text(first));
      final b = tester.getTopLeft(find.text(second));
      return a.dy < b.dy || (a.dy == b.dy && a.dx < b.dx);
    }

    expect(comesBefore('Long', 'Quick'), isTrue);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortest first'));
    await tester.pumpAndSettle();
    expect(comesBefore('Quick', 'Long'), isTrue);
  });

  testWidgets('keeps the search in view while scrolling', (tester) async {
    final store = await _openStore();
    await _pump(tester, store, height: 700);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('Azul').hitTestable(), findsNothing);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
  });
}

Future<CollectionStore> _openStore() async {
  final store = CollectionStore(
    read: () async => null,
    write: (_) async {},
    backup: (_) async {},
  );
  await store.load();
  addTearDown(store.dispose);
  return store;
}

/// Shows the Catalogue tab, following the store as the home page does.
Future<void> _pump(
  WidgetTester tester,
  CollectionStore store, {
  double height = 3000,
}) async {
  tester.view.physicalSize = Size(420, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) => CataloguePage(store: store, onGame: (_) {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
