import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/catalogue_page.dart';
import 'package:my_boardgame_app/pages/game_detail_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/custom_game_dialog.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/game_picker_sheet.dart';

final _png = image.encodePng(image.Image(width: 4, height: 4));

BoardGame _brass() => BoardGame.custom(
  id: newCustomGameId(),
  title: 'Brass',
  minPlayers: 2,
  maxPlayers: 4,
  playMinutes: 120,
);

void main() {
  testWidgets('creates a game from the title typed in a search', (
    tester,
  ) async {
    final store = await _openStore();
    final created = await _openDialog(
      tester,
      store,
      initialTitle: 'Brass',
      pickCover: () async => _png,
    );

    expect(find.text('New game'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Brass'), findsOneWidget);
    await _enter(tester, 'Play time (minutes)', '120');
    await _enter(tester, 'Year (optional)', '2018');
    await _tap(tester, find.text('Choose photo'));
    await _tap(tester, find.text('Save'));

    final game = created.value!;
    expect(game.isCustom, isTrue);
    expect(game.title, 'Brass');
    expect(
      [game.minPlayers, game.maxPlayers, game.playMinutes, game.year],
      [2, 4, 120, 2018],
    );
    expect(await store.photoStorage.read(game.coverPhotoId!), _png);
    // New games go on the shelf unless the switch is turned off.
    expect(store.owns(game.id), isTrue);
  });

  testWidgets('checks the title and the player range', (tester) async {
    final store = await _openStore();
    await _openDialog(tester, store);

    await _tap(tester, find.text('Save'));
    expect(find.text("Enter the game's title."), findsOneWidget);
    await _enter(tester, 'Title', 'Brass');
    await _enter(tester, 'Min. players', '5');
    await _enter(tester, 'Max. players', '3');
    await _tap(tester, find.text('Save'));
    expect(
      find.text('Use 1–99, with the maximum not below the minimum.'),
      findsOneWidget,
    );
    expect(store.customGames, isEmpty);
  });

  testWidgets('points to the catalogue game with the same title', (
    tester,
  ) async {
    final store = await _openStore();
    final created = await _openDialog(tester, store, initialTitle: 'azul');

    expect(find.text('“Azul” is already in the catalogue.'), findsOneWidget);
    await _tap(tester, find.text('Open it'));
    expect(created.value?.id, 'azul');
    expect(store.customGames, isEmpty);
  });

  testWidgets('points to your own game with the same title', (tester) async {
    final store = await _openStore();
    await store.saveCustomGame(_brass());
    final created = await _openDialog(tester, store, initialTitle: 'brass ');

    expect(find.text('“Brass” is already one of your games.'), findsOneWidget);
    await _tap(tester, find.text('Open it'));
    expect(created.value?.title, 'Brass');
    expect(store.customGames, hasLength(1));
  });

  testWidgets('lists your games first and creates one from a search', (
    tester,
  ) async {
    final store = await _openStore();
    await store.saveCustomGame(_brass());
    final opened = <BoardGame>[];
    await _pump(
      tester,
      (context) => CataloguePage(store: store, onGame: opened.add),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Your games'), lessThan(top('Brass')));
    expect(top('Brass'), lessThan(top('7 Wonders')));

    await tester.enterText(find.byType(TextField), 'Napkin');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Create “Napkin”'));
    await _tap(tester, find.text('Save'));
    expect(opened.single.title, 'Napkin');
    expect(store.customGames.map((game) => game.title), ['Brass', 'Napkin']);
  });

  testWidgets('edits and deletes your own game with its plays', (
    tester,
  ) async {
    final store = await _openStore();
    final game = _brass();
    await store.saveCustomGame(game, addToShelf: true);
    for (final day in [1, 2]) {
      await store.savePlay(
        GamePlay(gameId: game.id, date: DateTime(2026, 12, day)),
      );
    }
    await _pump(
      tester,
      (context) => TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => GameDetailPage(game: game, store: store),
          ),
        ),
        child: const Text('Open game'),
      ),
    );
    await _tap(tester, find.text('Open game'));

    await _tap(tester, find.byTooltip('Edit game'));
    // While editing, a matching title is not offered as another game.
    await _enter(tester, 'Title', 'Azul');
    expect(find.text('Open it'), findsNothing);
    await _enter(tester, 'Title', 'Brass: Birmingham');
    await _tap(tester, find.text('Save'));
    expect(find.text('Brass: Birmingham'), findsOneWidget);

    await _tap(tester, find.byTooltip('Delete game'));
    expect(find.text('Delete Brass: Birmingham?'), findsOneWidget);
    expect(
      find.text('Its 2 recorded plays will be deleted too.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Delete'));
    expect(store.customGames, isEmpty);
    expect(store.plays, isEmpty);
    expect(store.owns(game.id), isFalse);
    expect(find.text('Open game'), findsOneWidget);
  });

  testWidgets('offers no edit or delete for catalogue games', (tester) async {
    final store = await _openStore();
    await _pump(
      tester,
      (context) =>
          GameDetailPage(game: catalogueGameById('azul')!, store: store),
    );

    expect(find.byTooltip('Edit game'), findsNothing);
    expect(find.byTooltip('Delete game'), findsNothing);
  });

  testWidgets('creates a game from the picker search', (tester) async {
    final store = await _openStore();
    final picked = ValueNotifier<BoardGame?>(null);
    addTearDown(picked.dispose);
    await _pump(
      tester,
      (context) => TextButton(
        onPressed: () async {
          picked.value = await showModalBottomSheet<BoardGame>(
            context: context,
            isScrollControlled: true,
            builder: (context) => GamePickerSheet(store: store),
          );
        },
        child: const Text('Pick a game'),
      ),
    );
    await _tap(tester, find.text('Pick a game'));

    await tester.enterText(find.byType(TextField), 'Brass');
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Create “Brass”'));
    await _tap(tester, find.text('Save'));
    expect(picked.value?.title, 'Brass');
    expect(store.gameById(picked.value!.id), isNotNull);
  });

  testWidgets('shows the box photo as the cover', (tester) async {
    final store = await _openStore();
    final game = _brass();
    await store.saveCustomGame(game, cover: _png);
    Widget cover(BoardGame game) => MaterialApp(
      home: CoverPhotoScope(
        storage: store.photoStorage,
        child: Center(
          child: SizedBox(width: 84, height: 118, child: GameCover(game: game)),
        ),
      ),
    );

    await tester.pumpWidget(cover(store.gameById(game.id)!));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    // Without a photo the app paints a cover with the title.
    await tester.pumpWidget(cover(game));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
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

/// Shows [builder]'s widget on a tall phone, so every section is built.
Future<void> _pump(WidgetTester tester, WidgetBuilder builder) async {
  tester.view.physicalSize = const Size(420, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Builder(builder: builder)),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the form for a new game; the notifier receives what it returns.
Future<ValueNotifier<BoardGame?>> _openDialog(
  WidgetTester tester,
  CollectionStore store, {
  String initialTitle = '',
  Future<Uint8List?> Function()? pickCover,
}) async {
  final created = ValueNotifier<BoardGame?>(null);
  addTearDown(created.dispose);
  await _pump(
    tester,
    (context) => TextButton(
      onPressed: () async {
        created.value = await showCustomGameDialog(
          context,
          store: store,
          initialTitle: initialTitle,
          pickCover: pickCover,
        );
      },
      child: const Text('Open form'),
    ),
  );
  await _tap(tester, find.text('Open form'));
  return created;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Types [value] into the form field labelled [label].
Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}
