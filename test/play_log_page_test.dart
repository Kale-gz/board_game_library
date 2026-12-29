import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/play_log_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  final now = DateTime.now();
  final thisMonth = DateTime(now.year, now.month);

  testWidgets('groups plays by month and sums up this month', (tester) async {
    final store = await _openStore();
    await store.savePlay(
      GamePlay(gameId: 'azul', date: thisMonth, durationMinutes: 60),
    );
    await store.savePlay(
      GamePlay(gameId: 'azul', date: thisMonth, durationMinutes: 30),
    );
    await store.savePlay(
      GamePlay(gameId: 'catan', date: DateTime(2025, 10, 11)),
    );
    await _pump(tester, store);

    expect(find.text('This month'), findsOneWidget);
    expect(find.text('1 h 30 min'), findsOneWidget);
    expect(find.text('Most played: Azul'), findsOneWidget);
    final month = toBeginningOfSentenceCase(
      DateFormat.yMMMM('en').format(thisMonth),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(month), lessThan(top('October 2025')));
    expect(top('October 2025'), lessThan(top('Catan')));
  });

  testWidgets('shows the winners and a photo on compact cards', (
    tester,
  ) async {
    final store = await _openStore();
    final photo = newPlayPhotoId();
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        participants: const [
          PlayParticipant(name: 'Ada', score: 87, won: true),
          PlayParticipant(name: 'Bruno', score: 74),
        ],
        photoIds: [photo],
      ),
      newPhotos: {photo: image.encodePng(image.Image(width: 4, height: 4))},
    );
    await _pump(tester, store);

    expect(find.text('Won by Ada'), findsOneWidget);
    // Every player and score is on the play's own page.
    expect(find.text('Bruno'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('searches plays by game or player', (tester) async {
    final store = await _openStore();
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        participants: const [PlayParticipant(name: 'Bruno')],
      ),
    );
    await store.savePlay(
      GamePlay(
        gameId: 'catan',
        date: DateTime(2025, 10, 12),
        participants: const [PlayParticipant(name: 'Carla')],
      ),
    );
    await _pump(tester, store);

    await tester.enterText(find.byType(TextField), 'bru');
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsOneWidget);
    expect(find.text('Catan'), findsNothing);

    await tester.enterText(find.byType(TextField), 'CATAN');
    await tester.pumpAndSettle();
    expect(find.text('Azul'), findsNothing);
    expect(find.text('Catan'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No plays match your search.'), findsOneWidget);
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

/// Shows the Plays tab on a tall phone, following the store as the home
/// page does.
Future<void> _pump(WidgetTester tester, CollectionStore store) async {
  tester.view.physicalSize = const Size(420, 2000);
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
          builder: (context, _) => PlayLogPage(
            store: store,
            onBrowse: () {},
            onPlay: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
