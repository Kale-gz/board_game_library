import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/widgets/play_recorded_details.dart';

void main() {
  testWidgets('lists the winners first, each with a trophy', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PlayRecordedDetails(
            play: GamePlay(
              gameId: 'azul',
              date: DateTime(2026, 12, 20),
              participants: const [
                PlayParticipant(name: 'Carla', score: 60),
                PlayParticipant(name: 'Ada', score: 87, won: true),
                PlayParticipant(name: 'Bruno', score: 40),
                PlayParticipant(won: true),
              ],
            ),
            photoStorage: MemoryPlayPhotoStorage(),
          ),
        ),
      ),
    );

    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Ada'), lessThan(top('Player 4')));
    expect(top('Player 4'), lessThan(top('Carla')));
    expect(top('Carla'), lessThan(top('Bruno')));
    expect(find.byIcon(Icons.emoji_events), findsNWidgets(2));
    expect(find.bySemanticsLabel('Winner'), findsNWidgets(2));
    // Scores line up without repeating a label on every row.
    expect(find.text('87'), findsOneWidget);
    expect(find.textContaining('Score'), findsNothing);
  });
}
