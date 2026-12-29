import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/settings_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  testWidgets('creates a backup and shares it', (tester) async {
    final store = await _openStore();
    final shared = <String, Uint8List>{};
    await _pump(
      tester,
      SettingsPage(
        store: store,
        shareBackup: (file, fileName, origin) async {
          shared[fileName] = file;
          return true;
        },
      ),
    );

    expect(
      find.text('No backup yet. Your data is stored only on this device.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Create backup'));

    final fileName = shared.keys.single;
    expect(fileName, startsWith('meeple-shelf-backup-'));
    expect(fileName, endsWith('.json'));
    expect(CollectionStore.readBackup(shared[fileName]!).photos, 0);
    expect(store.lastBackupAt, isNotNull);
    expect(find.textContaining('Last backup: '), findsOneWidget);
  });

  testWidgets('does not count a backup that was not shared', (tester) async {
    final store = await _openStore();
    await _pump(
      tester,
      SettingsPage(
        store: store,
        shareBackup: (file, fileName, origin) async => false,
      ),
    );

    await _tap(tester, find.text('Create backup'));
    expect(store.lastBackupAt, isNull);
  });

  testWidgets('restores a backup after confirming', (tester) async {
    final other = await _openStore();
    await other.setProfileName('Ada');
    await other.toggleOwned('azul');
    await other.savePlay(GamePlay(gameId: 'azul', date: DateTime(2026, 12, 1)));
    final backup = await other.createBackup(
      includePhotos: true,
      now: DateTime(2026, 12, 20, 18),
    );
    final store = await _openStore();
    await store.setProfileName('Bruno');
    await _pump(
      tester,
      SettingsPage(store: store, pickBackup: () async => backup),
    );

    await _tap(tester, find.text('Restore from backup'));
    expect(find.text('Restore this backup?'), findsOneWidget);
    expect(find.text('Backup from Dec 20, 2026'), findsOneWidget);
    expect(find.text('1 game on your shelf · 1 play logged'), findsOneWidget);
    // Nothing changes until the user confirms.
    await _tap(tester, find.text('Cancel'));
    expect(store.profileName, 'Bruno');

    await _tap(tester, find.text('Restore from backup'));
    await _tap(tester, find.text('Replace and restore'));
    expect(store.profileName, 'Ada');
    expect(store.plays, hasLength(1));
    expect(find.text('Backup restored'), findsOneWidget);
  });

  testWidgets('explains when a file is not a backup', (tester) async {
    final store = await _openStore();
    await store.setProfileName('Bruno');
    await _pump(
      tester,
      SettingsPage(
        store: store,
        pickBackup: () async => utf8.encode('not a backup'),
      ),
    );

    await _tap(tester, find.text('Restore from backup'));
    expect(
      find.text(
        "This file isn't a Meeple Shelf backup, or it was made by a newer "
        'version of the app.',
      ),
      findsOneWidget,
    );
    expect(store.profileName, 'Bruno');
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
  tester.view.physicalSize = const Size(420, 2400);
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
