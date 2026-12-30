import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:image/image.dart' as image;
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';

void main() {
  testWidgets('saves and edits players, scores and multiple photos', (
    tester,
  ) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    final first = image.encodePng(image.Image(width: 2, height: 2));
    final second = image.encodePng(image.Image(width: 4, height: 4));
    await _pumpEditorHost(
      tester,
      store,
      pickPhotos: () async => [first, second],
    );

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '3'));
    await _enter(tester, find.widgetWithText(TextFormField, 'Player 1'), 'Ada');
    await _enter(
      tester,
      find.widgetWithText(TextFormField, 'Score').at(0),
      '-2.5',
    );
    await _enter(
      tester,
      find.widgetWithText(TextFormField, 'Player 2'),
      'Bruno',
    );
    await _enter(
      tester,
      find.widgetWithText(TextFormField, 'Score').at(1),
      '0',
    );
    await _tap(tester, find.text('Add photos'));
    expect(find.byTooltip('Remove photo 1'), findsOneWidget);
    expect(find.byTooltip('Remove photo 2'), findsOneWidget);
    await _tap(tester, find.text('Save play'));

    final play = store.plays.single;
    expect(play.playerCount, 3);
    expect(play.participants.map((player) => player.name), ['Ada', 'Bruno']);
    expect(play.participants.map((player) => player.score), [-2.5, 0]);
    expect(play.photoIds, hasLength(2));
    expect(await store.photoStorage.read(play.photoIds.first), first);
    expect(await store.photoStorage.read(play.photoIds.last), second);

    await _tap(tester, find.text('Open editor'));
    expect(find.text('Edit play'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('-2.5'), findsOneWidget);
    await _tap(tester, find.byTooltip('Remove player 3'));
    await _tap(tester, find.byTooltip('Remove photo 1'));
    expect(await store.photoStorage.read(play.photoIds.first), first);
    await _tap(tester, find.text('Save play'));
    expect(store.plays.single.id, play.id);
    expect(store.plays.single.playerCount, 2);
    expect(store.plays.single.photoIds, [play.photoIds.last]);
    expect(await store.photoStorage.read(play.photoIds.first), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks any number of winners, or nobody', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await _pumpEditorHost(tester, store);

    await _tap(tester, find.text('Open editor'));
    expect(find.text('Add the players to mark who won.'), findsOneWidget);
    await _tap(tester, find.widgetWithText(ActionChip, '3'));
    await _enter(tester, find.widgetWithText(TextFormField, 'Player 1'), 'Ada');
    await _tap(tester, find.byTooltip('Player 1 won'));
    await _tap(tester, find.byTooltip('Player 3 won'));
    await _tap(tester, find.text('Save play'));

    final play = store.plays.single;
    expect(play.playerCount, 3);
    // The unnamed third player is kept because they won.
    expect(play.participants.map((player) => player.won), [true, false, true]);
    expect(play.nobodyWon, isFalse);

    // "Nobody won" and the trophies replace each other.
    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Nobody won'));
    await _tap(tester, find.text('Save play'));
    expect(store.plays.single.nobodyWon, isTrue);
    expect(store.plays.single.hasWinners, isFalse);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.byTooltip('Player 2 won'));
    await _tap(tester, find.text('Save play'));
    expect(store.plays.single.nobodyWon, isFalse);
    expect(store.plays.single.participants.map((player) => player.won), [
      false,
      true,
    ]);
  });

  testWidgets('keeps an earlier result until it is replaced or removed', (
    tester,
  ) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 3, 1),
        playerCount: 2,
        legacyOutcome: PlayOutcome.win,
      ),
    );
    await _pumpEditorHost(tester, store);

    await _tap(tester, find.text('Open editor'));
    expect(
      find.text('Earlier result: Win. A new result replaces it.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Save play'));
    final play = store.plays.single;
    expect(play.legacyOutcome, PlayOutcome.win);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.byTooltip('Player 1 won'));
    expect(find.textContaining('Earlier result'), findsNothing);
    await _tap(tester, find.text('Save play'));
    expect(store.plays.single.legacyOutcome, PlayOutcome.unrecorded);
    expect(store.plays.single.hasWinners, isTrue);

    // A wrong earlier result can be removed without recording a new one.
    await store.savePlay(play);
    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.text('Remove earlier result'));
    expect(find.textContaining('Earlier result'), findsNothing);
    await _tap(tester, find.text('Save play'));
    expect(store.plays.single.legacyOutcome, PlayOutcome.unrecorded);
    expect(store.plays.single.hasWinners, isFalse);
    expect(store.plays.single.nobodyWon, isFalse);
  });

  testWidgets('adds the user with the Me chip', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await store.setProfileName('Ada');
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '2'));
    await _tap(tester, find.widgetWithText(ActionChip, 'Add me'));
    // The first empty name is filled in, and the chip goes away.
    expect(find.widgetWithText(TextFormField, 'Ada'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Add me'), findsNothing);
    await _tap(tester, find.byTooltip('Player 1 won'));
    await _tap(tester, find.text('Save play'));

    final play = store.plays.single;
    expect(play.playerCount, 2);
    expect(play.participants.single.name, 'Ada');
    expect(play.outcomeFor(store.profileName), PlayOutcome.win);
  });

  testWidgets('adds a row for the user when every row is taken', (
    tester,
  ) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await store.setProfileName('Ada');
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '2'));
    // A row with a trophy but no name is not free: filling it would make
    // the user the winner.
    await _tap(tester, find.byTooltip('Player 1 won'));
    await _enter(
      tester,
      find.widgetWithText(TextFormField, 'Player 2'),
      'Bruno',
    );
    await _tap(tester, find.widgetWithText(ActionChip, 'Add me'));
    await _tap(tester, find.text('Save play'));

    final play = store.plays.single;
    expect(play.playerCount, 3);
    expect(play.participants.map((player) => player.name), [
      '',
      'Bruno',
      'Ada',
    ]);
    expect(play.participants.map((player) => player.won), [true, false, false]);
  });

  testWidgets('offers the Me chip only with a profile name', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    expect(find.widgetWithText(ActionChip, 'Add me'), findsNothing);
  });

  testWidgets('orders the players into a leaderboard', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '3'));
    for (final (number, name) in [(1, 'Ada'), (2, 'Bruno'), (3, 'Carla')]) {
      await _enter(
        tester,
        find.widgetWithText(TextFormField, 'Player $number'),
        name,
      );
    }
    // Carla finished first: drag her row to the top.
    final handle = find.byIcon(Icons.drag_indicator).at(2);
    await tester.ensureVisible(handle);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    await drag.moveBy(const Offset(0, -20));
    await tester.pump();
    await drag.moveBy(const Offset(0, -300));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save play'));

    expect(store.plays.single.participants.map((player) => player.name), [
      'Carla',
      'Ada',
      'Bruno',
    ]);
  });

  testWidgets('adds people and groups with one tap', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    for (final (day, names) in [
      (11, ['Ada', 'Bruno']),
      (12, ['Ada']),
    ]) {
      await store.savePlay(
        GamePlay(
          gameId: 'azul',
          date: DateTime(2025, 10, day),
          participants: [for (final name in names) PlayParticipant(name: name)],
        ),
      );
    }
    await store.addContact('Dario');
    await store.saveGroup(
      const PlayerGroup(
        id: 'group-1',
        name: 'Friday crew',
        members: ['Bruno', 'Carla'],
      ),
    );
    await _pumpEditorHost(tester, store, editFirstPlay: false);
    await _tap(tester, find.text('Open editor'));

    // Groups first, then people: most plays first, then contacts.
    final labels = [
      for (final chip in tester.widgetList<ActionChip>(find.byType(ActionChip)))
        if (chip.label case Text(:final data?)) data,
    ];
    final quick = labels.skipWhile((label) => label != 'Friday crew');
    expect(quick.take(4), ['Friday crew', 'Ada', 'Bruno', 'Dario']);

    await _tap(tester, find.widgetWithText(ActionChip, 'Bruno'));
    expect(find.widgetWithText(TextFormField, 'Bruno'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Bruno'), findsNothing);
    // The group adds whoever is missing.
    await _tap(tester, find.widgetWithText(ActionChip, 'Friday crew'));
    await _tap(tester, find.text('Save play'));
    expect(store.plays.first.participants.map((player) => player.name), [
      'Bruno',
      'Carla',
    ]);
  });

  testWidgets('saves the players as a group', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '2'));
    await _enter(tester, find.widgetWithText(TextFormField, 'Player 1'), 'Ada');
    await _enter(
      tester,
      find.widgetWithText(TextFormField, 'Player 2'),
      'Bruno',
    );
    await _tap(tester, find.text('Save as group'));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextField, 'Group name'),
      ),
      'Duo',
    );
    await _tap(tester, find.text('Save'));

    final group = store.groups.single;
    expect(group.name, 'Duo');
    expect(group.members, ['Ada', 'Bruno']);
  });

  testWidgets('suggests player names from earlier plays', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2025, 10, 11),
        participants: const [
          PlayParticipant(name: 'Ada'),
          PlayParticipant(name: 'Bruno'),
        ],
      ),
    );
    await _pumpEditorHost(tester, store, editFirstPlay: false);

    await _tap(tester, find.text('Open editor'));
    await _tap(tester, find.widgetWithText(ActionChip, '2'));
    await _enter(tester, find.widgetWithText(TextFormField, 'Player 1'), 'b');
    // The suggestions list, not the quick-add chips for the same people.
    Finder suggestion(String name) => find.descendant(
      of: find.byType(ListView),
      matching: find.text(name),
    );
    expect(suggestion('Bruno'), findsOneWidget);
    expect(suggestion('Ada'), findsNothing);
    await _tap(tester, suggestion('Bruno'));
    await _tap(tester, find.text('Save play'));

    final saved = store.plays.first;
    expect(saved.playerCount, 2);
    expect(saved.participants.map((player) => player.name), ['Bruno']);
  });

  testWidgets('fills the screen only on narrow displays', (tester) async {
    final store = await _openStore();
    addTearDown(store.dispose);
    await _pumpEditorHost(tester, store);

    await _tap(tester, find.text('Open editor'));
    expect(find.byType(AlertDialog), findsNothing);
    await _tap(tester, find.byTooltip('Cancel'));

    tester.view.physicalSize = const Size(900, 700);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Open editor'));
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}

Future<CollectionStore> _openStore() async {
  final store = CollectionStore(
    read: () async => null,
    write: (_) async {},
    backup: (_) async {},
  );
  await store.load();
  return store;
}

/// Opens [PlayDialog] for Azul from a button, at a phone-sized view by default.
Future<void> _pumpEditorHost(
  WidgetTester tester,
  CollectionStore store, {
  Future<List<Uint8List>> Function()? pickPhotos,
  bool editFirstPlay = true,
}) async {
  tester.view.physicalSize = const Size(390, 830);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final game = boardGameCatalogue.singleWhere((game) => game.id == 'azul');
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => PlayDialog(
                game: game,
                store: store,
                play: editFirstPlay ? store.plays.firstOrNull : null,
                pickPhotos: pickPhotos ?? () async => [],
              ),
            ),
            child: const Text('Open editor'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, Finder finder, String value) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, value);
  await tester.pumpAndSettle();
}
