import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/stats_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  testWidgets('lists played games, latest first, and opens their stats', (
    tester,
  ) async {
    final store = await _openStore();
    await store.setProfileName('Ada');
    await store.savePlay(
      GamePlay(
        gameId: 'catan',
        date: DateTime(2026, 12, 1),
        participants: const [PlayParticipant(name: 'Ada', won: true)],
      ),
    );
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 20),
        durationMinutes: 60,
        playerCount: 4,
        participants: const [
          PlayParticipant(name: 'Ada', score: 87, won: true),
          // In some games the lowest score wins.
          PlayParticipant(name: 'Bruno', score: 90.5),
        ],
      ),
    );
    await _pump(tester, store);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Azul'), lessThan(top('Catan')));
    expect(find.text('1 play · Last played Dec 20, 2026'), findsOneWidget);

    await tester.tap(find.text('Azul'));
    await tester.pumpAndSettle();
    expect(find.text('Game stats'), findsOneWidget);
    // 60 minutes shared by 4 players.
    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('Highest score · Bruno, Dec 20, 2026'), findsOneWidget);
    expect(find.text('90.5'), findsOneWidget);
    // The average winning score.
    expect(find.text('87'), findsOneWidget);
    expect(find.text('Ada (you)'), findsOneWidget);
    expect(find.text('Bruno'), findsOneWidget);
  });

  testWidgets('invites logging a play before the first one', (tester) async {
    final store = await _openStore();
    await _pump(tester, store);

    expect(find.text('Log a play to see stats here.'), findsOneWidget);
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

/// Shows the Stats tab on a tall phone, so every section is built.
Future<void> _pump(WidgetTester tester, CollectionStore store) async {
  tester.view.physicalSize = const Size(420, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: StatsPage(store: store)),
    ),
  );
  await tester.pumpAndSettle();
}
