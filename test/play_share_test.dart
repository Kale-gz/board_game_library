import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:image/image.dart' as image;
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/play_share_card.dart';
import 'package:my_boardgame_app/widgets/play_share_preview.dart';

final _azul = boardGameCatalogue.singleWhere((game) => game.id == 'azul');

void main() {
  testWidgets('lists players in order with a trophy for winners', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 14),
        durationMinutes: 45,
        participants: const [
          PlayParticipant(name: 'Bruno', score: 74),
          PlayParticipant(name: 'Carla'),
          PlayParticipant(name: 'Ada', score: 87, won: true),
        ],
      ),
    );

    expect(find.text('Azul'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('Dec 14, 2026'), findsOneWidget);
    expect(find.text('87'), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
    // The order the players were put in is the leaderboard.
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Bruno'), lessThan(top('Carla')));
    expect(top('Carla'), lessThan(top('Ada')));
  });

  testWidgets('shows a trophy only for marked winners', (tester) async {
    await _pumpCard(
      tester,
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 14),
        nobodyWon: true,
        participants: const [
          PlayParticipant(name: 'Bruno', score: 74),
          PlayParticipant(name: 'Ada', score: 87),
        ],
      ),
    );

    // The highest score is not assumed to win: in some games the lowest does.
    expect(find.byIcon(Icons.emoji_events), findsNothing);
    expect(find.text('Nobody won'), findsOneWidget);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Bruno'), lessThan(top('Ada')));
  });

  testWidgets('uses the game cover when the play has no photo', (tester) async {
    await _pumpCard(
      tester,
      GamePlay(gameId: 'azul', date: DateTime(2026, 12, 14)),
    );

    expect(find.byType(GameCover), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsNothing);
  });

  testWidgets('shows the match photo instead of the cover', (tester) async {
    await _pumpCard(
      tester,
      GamePlay(gameId: 'azul', date: DateTime(2026, 12, 14)),
      photo: image.encodePng(image.Image(width: 4, height: 4)),
    );

    expect(find.byType(GameCover), findsNothing);
  });

  testWidgets('shows the player count when no names were recorded', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      GamePlay(gameId: 'azul', date: DateTime(2026, 12, 14), playerCount: 4),
    );

    expect(find.text('4 players'), findsOneWidget);
  });

  testWidgets('shows the player count when only some players are named', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 14),
        playerCount: 4,
        participants: const [PlayParticipant(name: 'Ada', score: 87)],
      ),
    );

    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('4 players'), findsOneWidget);
  });

  testWidgets('summarises players that do not fit on the card', (tester) async {
    await _pumpCard(
      tester,
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 14),
        participants: [
          for (var i = 1; i <= 20; i++)
            PlayParticipant(name: 'Player name $i', score: i),
        ],
      ),
    );

    // The first players of the leaderboard fit; the last row counts the rest.
    expect(find.text('Player name 1'), findsOneWidget);
    expect(find.text('Player name 13'), findsOneWidget);
    expect(find.text('Player name 14'), findsNothing);
    expect(find.text('+7 more'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the scoreboard clear of the cover', (tester) async {
    await _pumpCard(
      tester,
      GamePlay(
        gameId: 'azul',
        date: DateTime(2026, 12, 14),
        participants: [
          for (var i = 1; i <= 12; i++) PlayParticipant(name: 'P$i', score: i),
        ],
      ),
    );

    // The cover leans right, so its lowest corner is its leftmost point.
    final cover = find.byType(GameCover);
    final coverLeft = math.min(
      tester.getTopLeft(cover).dx,
      tester.getBottomLeft(cover).dx,
    );
    for (var score = 1; score <= 12; score++) {
      expect(tester.getTopRight(find.text('$score')).dx, lessThan(coverLeft));
    }
  });

  testWidgets('shares the card as a 1400 × 800 PNG image with its link', (
    tester,
  ) async {
    Uint8List? shared;
    String? sharedName;
    String? sharedText;
    final play = _scoredPlay();
    await _openPreview(tester, play, (png, fileName, text, origin) async {
      shared = png;
      sharedName = fileName;
      sharedText = text;
      return true;
    });
    await _tapShare(tester, () => shared != null);

    final decoded = image.decodePng(shared!);
    expect(decoded?.width, 1400);
    expect(decoded?.height, 800);
    expect(sharedName, 'meeple-shelf-azul-2026-12-14.png');
    // Only the link goes along with the image, for friends to import.
    expect(sharedText, startsWith('meepleshelf://play?d='));
    expect(SharedPlay.parse(sharedText!).sourceId, play.id);
    expect(find.text('Share result'), findsNothing);
  });

  testWidgets('keeps the preview open when sharing is dismissed', (
    tester,
  ) async {
    var attempts = 0;
    await _openPreview(tester, _scoredPlay(), (
      png,
      fileName,
      text,
      origin,
    ) async {
      attempts++;
      return false;
    });
    await _tapShare(tester, () => attempts > 0);

    expect(find.text('Share result'), findsOneWidget);
    expect(_shareEnabled(tester), isTrue);
  });

  testWidgets('explains when the image cannot be shared', (tester) async {
    var attempts = 0;
    await _openPreview(tester, _scoredPlay(), (
      png,
      fileName,
      text,
      origin,
    ) async {
      attempts++;
      throw StateError('test share error');
    });
    await _tapShare(tester, () => attempts > 0);

    expect(
      find.text('Could not create the image. Please try again.'),
      findsOneWidget,
    );
    expect(_shareEnabled(tester), isTrue);
  });
}

GamePlay _scoredPlay() => GamePlay(
  gameId: 'azul',
  date: DateTime(2026, 12, 14),
  participants: const [PlayParticipant(name: 'Ada', score: 87)],
);

Widget _localizedApp(Widget home) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Future<void> _pumpCard(
  WidgetTester tester,
  GamePlay play, {
  Uint8List? photo,
}) async {
  await tester.pumpWidget(
    _localizedApp(
      Center(
        child: PlayShareCard(game: _azul, play: play, photo: photo),
      ),
    ),
  );
}

final _shareButton = find.ancestor(
  of: find.text('Share'),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

bool _shareEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(_shareButton).enabled;

/// Opens the preview for [play] and waits until its images are decoded.
Future<void> _openPreview(
  WidgetTester tester,
  GamePlay play,
  ShareImage share,
) async {
  await tester.pumpWidget(
    _localizedApp(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => PlaySharePreview(
                game: _azul,
                play: play,
                photoStorage: MemoryPlayPhotoStorage(),
                share: share,
              ),
            ),
            child: const Text('Open preview'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open preview'));
  await tester.pumpAndSettle();
  expect(find.text('Share result'), findsOneWidget);

  // Images decode in real time, outside the test's fake clock.
  for (var attempt = 0; attempt < 100 && !_shareEnabled(tester); attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(_shareEnabled(tester), isTrue);
}

/// Taps Share and lets the real-time capture and encoding run until [done].
Future<void> _tapShare(WidgetTester tester, bool Function() done) async {
  await tester.runAsync(() async {
    await tester.tap(_shareButton);
    for (var attempt = 0; attempt < 100 && !done(); attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });
  await tester.pumpAndSettle();
}
