import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/stats_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  testWidgets('lists players and shows the head-to-head', (tester) async {
    final store = await _storeWithPlays();
    await _pump(tester, store);

    await tester.tap(find.text('Players'));
    await tester.pumpAndSettle();
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Bruno'), lessThan(top('Carla')));
    expect(find.text('2 plays · Last played Dec 20, 2026'), findsOneWidget);
    // The user is not listed among the players.
    expect(find.text('Ada'), findsNothing);

    await tester.tap(find.text('Bruno'));
    await tester.pumpAndSettle();
    expect(find.text('Player'), findsOneWidget);
    expect(find.text('1–1'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Azul'), findsWidgets);
  });

  testWidgets('renames a player in every play', (tester) async {
    final store = await _storeWithPlays();
    await _pump(tester, store);
    await tester.tap(find.text('Players'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bruno'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Rename player'));
    await tester.pumpAndSettle();
    expect(
      find.text('Changes the name in 2 plays. Use an existing name to merge.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Bruno B.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Bruno B.'), findsOneWidget);
    expect(
      [
        for (final play in store.plays)
          for (final player in play.participants) player.name,
      ],
      ['Ada', 'Bruno B.', 'Ada', 'Bruno B.', 'Carla'],
    );
  });

  testWidgets('merges a player into an existing name', (tester) async {
    final store = await _storeWithPlays();
    await store.savePlay(
      GamePlay(
        gameId: 'catan',
        date: DateTime(2026, 11, 1),
        participants: const [
          PlayParticipant(name: 'Ada'),
          PlayParticipant(name: 'Bruno B.', won: true),
        ],
      ),
    );
    await _openPlayer(tester, store, 'Bruno B.');

    await _renameTo(tester, 'bruno');
    expect(find.text('Merge with Bruno?'), findsOneWidget);
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();

    // The page now shows the merged player, under the existing spelling.
    expect(find.text('Bruno'), findsOneWidget);
    expect(find.text('3 plays'), findsOneWidget);
    expect(store.plays.last.participants.map((player) => player.name), [
      'Ada',
      'Bruno',
    ]);
  });

  testWidgets('does not merge players who played together', (tester) async {
    final store = await _storeWithPlays();
    await _openPlayer(tester, store, 'Carla');

    await _renameTo(tester, 'Bruno');
    expect(
      find.text("Carla and Bruno played together, so they can't be merged."),
      findsOneWidget,
    );
    expect(store.plays.last.participants.last.name, 'Carla');
  });

  testWidgets("does not rename a player to the user's name", (tester) async {
    final store = await _storeWithPlays();
    await _openPlayer(tester, store, 'Bruno');

    await _renameTo(tester, ' ada ');
    expect(
      find.text("That's your profile name. Players can't be renamed to it."),
      findsOneWidget,
    );
    expect(store.plays.first.participants.last.name, 'Bruno');
  });

  testWidgets('adds people who have not played yet', (tester) async {
    final store = await _openStore();
    await _pump(tester, store);
    await tester.tap(find.text('Players'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add a person'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dario');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.contacts, ['Dario']);
    expect(find.text('No plays yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Dario'));
    await tester.pumpAndSettle();
    expect(store.contacts, isEmpty);
    expect(find.text('No plays yet'), findsNothing);
  });

  testWidgets('creates, edits and deletes a group', (tester) async {
    final store = await _storeWithPlays();
    await _pump(tester, store);
    await tester.tap(find.text('Players'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New group'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Give the group a name.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Group name'),
      'Friday crew',
    );
    // The user can be in a group too.
    await tester.tap(find.widgetWithText(FilterChip, 'Ada (you)'));
    await tester.tap(find.widgetWithText(FilterChip, 'Bruno'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.groups.single.members, ['Ada', 'Bruno']);
    expect(find.text('Friday crew'), findsOneWidget);
    expect(find.text('Ada, Bruno'), findsOneWidget);

    await tester.tap(find.text('Friday crew'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();
    expect(store.groups, isEmpty);
  });

  testWidgets('explains the empty players list', (tester) async {
    final store = await _openStore();
    await _pump(tester, store);
    await tester.tap(find.text('Players'));
    await tester.pumpAndSettle();

    expect(
      find.text("Add players' names to your plays to see them here."),
      findsOneWidget,
    );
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

/// Ada (the user) beat Bruno once and lost to him once; Carla played once.
Future<CollectionStore> _storeWithPlays() async {
  final store = await _openStore();
  await store.setProfileName('Ada');
  await store.savePlay(
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 20),
      participants: const [
        PlayParticipant(name: 'Ada', won: true),
        PlayParticipant(name: 'Bruno'),
      ],
    ),
  );
  await store.savePlay(
    GamePlay(
      gameId: 'azul',
      date: DateTime(2026, 12, 10),
      participants: const [
        PlayParticipant(name: 'Ada'),
        PlayParticipant(name: 'Bruno', won: true),
        PlayParticipant(name: 'Carla'),
      ],
    ),
  );
  return store;
}

/// Opens the Stats tab's Players list, then the player called [name].
Future<void> _openPlayer(
  WidgetTester tester,
  CollectionStore store,
  String name,
) async {
  await _pump(tester, store);
  await tester.tap(find.text('Players'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

Future<void> _renameTo(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip('Rename player'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), name);
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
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
      home: Scaffold(
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) => StatsPage(store: store),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
