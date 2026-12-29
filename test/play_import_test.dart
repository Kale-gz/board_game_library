import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/pages/import_play_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_actions.dart';

/// Ada's play of Azul, as her friend Bruno would receive it.
final _adasPlay = GamePlay(
  id: 'ada-play-1',
  gameId: 'azul',
  date: DateTime(2026, 12, 20),
  durationMinutes: 45,
  participants: const [
    PlayParticipant(name: 'Ada', score: 87, won: true),
    PlayParticipant(name: 'Bru', score: 74),
  ],
);

void main() {
  test('writes a message that people without the app can read', () async {
    // Outside a widget test, date formats are not loaded yet.
    await initializeDateFormatting('en');
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    final message = sharedPlayMessage(
      l10n,
      'en',
      catalogueGameById('azul')!,
      _adasPlay,
    );

    expect(message, startsWith('🎲 Azul · Dec 20, 2026\n🏆 Ada 87 · Bru 74\n'));
    expect(SharedPlay.parse(message).sourceId, 'ada-play-1');
  });

  testWidgets('opens a shared link and imports it as the user', (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    final store = await _startApp(tester, links.stream);

    links.add(SharedPlay.link(_adasPlay, catalogueGameById('azul')!));
    await tester.pumpAndSettle();
    expect(find.text('Import a play'), findsOneWidget);
    expect(find.text('Which one is you?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Bru'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Add to my plays'));

    // The imported play opens, and Bru is saved under the profile name.
    expect(find.text('Play details'), findsOneWidget);
    final play = store.plays.single;
    expect(play.sharedId, 'ada-play-1');
    expect(play.participants.map((player) => player.name), ['Ada', 'Bruno']);
    expect(store.owns('azul'), isFalse);
  });

  testWidgets('imports a pasted message from the + menu', (tester) async {
    final store = await _startApp(tester, null);
    const brass = BoardGame.custom(
      id: 'custom-brass',
      title: 'Brass',
      minPlayers: 2,
      maxPlayers: 4,
      playMinutes: 120,
    );
    final message =
        'Great game!\n'
        '${SharedPlay.link(_brassPlay(brass.id), brass)}';

    await tester.tap(find.byTooltip('Log, add or import a play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import a play'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), message);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text('New game: it will be added to your games.'),
      findsOneWidget,
    );
    // Bruno is already among the players, so he is chosen.
    final bruno = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'bruno'),
    );
    expect(bruno.selected, isTrue);
    await _tap(tester, find.text('Add to my plays'));
    expect(store.customGames.single.title, 'Brass');
    expect(store.plays.single.gameId, 'custom-brass');
    expect(store.plays.single.participants.last.name, 'Bruno');
  });

  testWidgets('remembers who the user was when importing again', (
    tester,
  ) async {
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    await store.setProfileName('Bruno');
    final shared = SharedPlay.parse(
      SharedPlay.link(_adasPlay, catalogueGameById('azul')!).toString(),
    );
    await store.importSharedPlay(shared, you: 1);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ImportPlayPage(store: store, shared: shared),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('You imported this play before.'),
      findsOneWidget,
    );
    final bru = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Bru'),
    );
    expect(bru.selected, isTrue);
  });

  testWidgets('explains a message without a play link', (tester) async {
    await _startApp(tester, null);

    await tester.tap(find.byTooltip('Log, add or import a play'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import a play'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'See you on Friday!');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'No play link found, or the link is damaged or from a newer '
        'version of the app.',
      ),
      findsOneWidget,
    );
  });
}

GamePlay _brassPlay(String gameId) => GamePlay(
  id: 'ada-play-2',
  gameId: gameId,
  date: DateTime(2026, 12, 21),
  participants: const [
    PlayParticipant(name: 'Ada'),
    PlayParticipant(name: 'bruno', won: true),
  ],
);

/// Starts the app for Bruno, with [links] as the links that open it.
Future<CollectionStore> _startApp(
  WidgetTester tester,
  Stream<Uri>? links,
) async {
  final store = CollectionStore(
    read: () async => null,
    write: (_) async {},
    backup: (_) async {},
  );
  addTearDown(store.dispose);
  tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
  addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(420, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MeepleShelfApp(store: store, playLinks: links));
  await tester.pumpAndSettle();
  await store.setProfileName('Bruno');
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
