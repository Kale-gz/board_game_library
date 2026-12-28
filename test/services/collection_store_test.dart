import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';

void main() {
  test(
    'round-trips independent plays, shelf ownership, fields and preferences',
    () async {
      String? saved;
      CollectionStore open() => CollectionStore(
        read: () async => saved,
        write: (value) async {
          saved = value;
        },
        backup: (_) async {},
      );

      final original = open();
      await original.load();
      final results = await Future.wait([
        original.addPlay(
          GamePlay(gameId: 'azul', date: DateTime(2025, 10, 11)),
        ),
        original.addPlay(
          GamePlay(
            gameId: 'azul',
            date: DateTime(2025, 10, 18),
            playerCount: 3,
            durationMinutes: 45,
            outcome: PlayOutcome.win,
            notes: 'Played with friends',
          ),
        ),
        original.toggleOwned('dixit'),
        original.setFields('azul', {'Edition': 'Travel'}),
        original.setLanguage('it'),
        original.setAppearance('dark'),
      ]);
      expect(results, everyElement(isTrue));
      original.dispose();

      final restored = open();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.owns('dixit'), isTrue);
      expect(restored.owns('azul'), isFalse);
      expect(restored.playsFor('azul').map((play) => play.date.day), [18, 11]);
      final recent = restored.playsFor('azul').first;
      expect(recent.playerCount, 3);
      expect(recent.durationMinutes, 45);
      expect(recent.outcome, PlayOutcome.win);
      expect(recent.notes, 'Played with friends');
      expect(restored.fieldsFor('azul'), {'Edition': 'Travel'});
      expect(restored.language, 'it');
      expect(restored.appearance, 'dark');

      await restored.toggleOwned('azul');
      await restored.toggleOwned('azul');
      expect(restored.playsFor('azul'), hasLength(2));
      expect(restored.fieldsFor('azul'), {'Edition': 'Travel'});
    },
  );

  test(
    'a failed write preserves the previous snapshot and allows retry',
    () async {
      var fail = true;
      final store = CollectionStore(
        read: () async => null,
        write: (_) async {
          if (fail) throw const FormatException('test write failure');
        },
        backup: (_) async {},
      );
      addTearDown(store.dispose);
      await store.load();
      expect(await store.toggleOwned('azul'), isFalse);
      expect(store.owns('azul'), isFalse);
      fail = false;
      expect(await store.toggleOwned('azul'), isTrue);
      expect(store.owns('azul'), isTrue);
    },
  );

  test('a write that throws an Error still allows later saves', () async {
    var fail = true;
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {
        if (fail) throw StateError('test write error');
      },
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    expect(await store.toggleOwned('azul'), isFalse);
    fail = false;
    expect(await store.toggleOwned('azul'), isTrue);
    expect(store.owns('azul'), isTrue);
  });

  test('editing a custom field keeps its position', () async {
    final store = CollectionStore(
      read: () async => null,
      write: (_) async {},
      backup: (_) async {},
    );
    addTearDown(store.dispose);
    await store.load();
    for (final name in ['Edition', 'Location', 'Price']) {
      await store.saveField('azul', name: name, value: 'Original');
    }

    await store.saveField(
      'azul',
      originalName: 'Edition',
      name: 'Edition',
      value: 'Travel',
    );
    await store.saveField(
      'azul',
      originalName: 'Location',
      name: 'Room',
      value: 'Shelf B',
    );

    final fields = store.fieldsFor('azul');
    expect(fields.keys, ['Edition', 'Room', 'Price']);
    expect(fields, {
      'Edition': 'Travel',
      'Room': 'Shelf B',
      'Price': 'Original',
    });
  });

  test('starting fresh backs up unreadable data', () async {
    var saved = '{"version": 99}';
    String? backup;
    CollectionStore open() => CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (value) async {
        backup = value;
      },
    );

    final store = open();
    addTearDown(store.dispose);
    await expectLater(store.load(), throwsFormatException);
    expect(await store.startFresh(), isTrue);
    expect(backup, '{"version": 99}');
    expect(await store.toggleOwned('azul'), isTrue);

    final reopened = open();
    addTearDown(reopened.dispose);
    await reopened.load();
    expect(reopened.owns('azul'), isTrue);
  });

  test('starting fresh keeps the saved data if the backup fails', () async {
    var saved = 'not json';
    final store = CollectionStore(
      read: () async => saved,
      write: (value) async {
        saved = value;
      },
      backup: (_) async => throw StateError('test backup error'),
    );
    addTearDown(store.dispose);
    await expectLater(store.load(), throwsFormatException);
    expect(await store.startFresh(), isFalse);
    expect(saved, 'not json');
    expect(await store.toggleOwned('azul'), isFalse);
  });
}
