import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_picker_sheet.dart';

void main() {
  testWidgets('lists shelf games first, latest played on top', (tester) async {
    final store = await _openStore();
    for (final id in ['codenames', 'azul']) {
      await store.toggleOwned(id);
    }
    await store.savePlay(
      GamePlay(gameId: 'codenames', date: DateTime(2026, 12, 20)),
    );
    await _openPicker(tester, store);

    double top(String title) => tester.getTopLeft(find.text(title)).dy;
    // Codenames was played most recently, and shelf games come before the
    // rest of the catalogue even where A–Z would put them later.
    expect(top('On your shelf'), lessThan(top('Codenames')));
    expect(top('Codenames'), lessThan(top('Azul')));
    expect(top('Azul'), lessThan(top('All games')));
    expect(top('All games'), lessThan(top('7 Wonders')));
  });

  testWidgets('searches every game and returns the chosen one', (tester) async {
    final store = await _openStore();
    await store.toggleOwned('codenames');
    final picked = await _openPicker(tester, store);

    await tester.enterText(find.byType(TextField), 'sette');
    await tester.pumpAndSettle();
    expect(find.text('Codenames'), findsNothing);
    await tester.tap(find.text('7 Wonders'));
    await tester.pumpAndSettle();
    expect(picked.value?.id, '7-wonders');
  });

  testWidgets('offers only games not on the shelf when adding', (tester) async {
    final store = await _openStore();
    await store.toggleOwned('codenames');
    await _openPicker(tester, store, purpose: GamePickerPurpose.addToShelf);

    expect(find.text('Add a game'), findsOneWidget);
    expect(find.text('On your shelf'), findsNothing);
    expect(find.text('Codenames'), findsNothing);
    expect(find.text('7 Wonders'), findsOneWidget);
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

/// Opens the picker; the returned notifier receives the chosen game.
Future<ValueNotifier<BoardGame?>> _openPicker(
  WidgetTester tester,
  CollectionStore store, {
  GamePickerPurpose purpose = GamePickerPurpose.logPlay,
}) async {
  final picked = ValueNotifier<BoardGame?>(null);
  addTearDown(picked.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked.value = await showModalBottomSheet<BoardGame>(
                context: context,
                isScrollControlled: true,
                builder: (context) =>
                    GamePickerSheet(store: store, purpose: purpose),
              );
            },
            child: const Text('Pick a game'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Pick a game'));
  await tester.pumpAndSettle();
  return picked;
}
