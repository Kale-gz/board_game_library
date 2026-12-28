import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/game_detail_page.dart';
import 'package:my_boardgame_app/pages/profile_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  testWidgets('sets the name, then shows the stats from it', (tester) async {
    final store = await _openStore();
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 20),
        durationMinutes: 90,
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
          PlayParticipant(name: 'ada'),
          PlayParticipant(name: 'Bruno', won: true),
        ],
      ),
    );
    await _pump(tester, ProfilePage(store: store));

    // Without a name the app cannot tell which player is the user.
    expect(find.text('Bruno'), findsNothing);
    await tester.tap(find.text('Add your name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Ada ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(store.profileName, 'Ada');
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Add your name'), findsNothing);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('1 h 30 min'), findsOneWidget);
    expect(find.text('Azul'), findsOneWidget);
    expect(find.text('Bruno'), findsOneWidget);
  });

  testWidgets('chooses and removes the avatar photo', (tester) async {
    final store = await _openStore();
    await store.setProfileName('Ada Lovelace');
    final photo = image.encodePng(image.Image(width: 4, height: 4));
    await _pump(
      tester,
      ProfilePage(store: store, pickAvatar: () async => photo),
    );
    // Initials stand in for a photo.
    expect(find.text('AL'), findsOneWidget);

    // Without a photo there is nothing to remove, so the gallery opens.
    await tester.tap(find.byTooltip('Choose photo'));
    await tester.pumpAndSettle();
    expect(await store.photoStorage.read(store.avatarPhotoId!), photo);

    await tester.tap(find.byTooltip('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(store.avatarPhotoId, isNull);
    expect(find.text('AL'), findsOneWidget);
  });

  testWidgets('keeps the photo when choosing is cancelled', (tester) async {
    final store = await _openStore();
    await store.setAvatar(image.encodePng(image.Image(width: 4, height: 4)));
    final photoId = store.avatarPhotoId;
    await _pump(
      tester,
      ProfilePage(store: store, pickAvatar: () async => null),
    );

    await tester.tap(find.byTooltip('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    expect(store.avatarPhotoId, photoId);
    expect(tester.takeException(), isNull);
  });

  testWidgets('counts game wins by the profile name', (tester) async {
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
    // Ada is not listed here, so this play has no result for her.
    await store.savePlay(
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 10),
        participants: const [PlayParticipant(name: 'Bruno', won: true)],
      ),
    );
    await _pump(
      tester,
      GameDetailPage(game: catalogueGameById('azul')!, store: store),
    );

    expect(find.text('100%'), findsOneWidget);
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

/// Shows [page] on a tall phone, so every section is built.
Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(420, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}
