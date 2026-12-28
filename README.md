# Meeple Shelf

Meeple Shelf is an Android-first Flutter app for keeping a board game library and a play journal. It also includes iOS and web projects from the supplied Flutter template.

## Run locally

Install Flutter 3.47.7 or a compatible stable SDK and the Android SDK. On Windows, enable Developer Mode for Flutter's plugin symlinks. Connect an Android device or start an emulator.

```sh
flutter pub get
flutter gen-l10n
flutter run
```

To create an installable debug APK, run `flutter build apk --debug`. The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`. To try the web app locally, run `flutter run -d chrome`.

## Using the app

- Browse or search the included catalogue. Open a game and tap **Add to my shelf** to place its box on your shelf.
- The shelf is the home screen. Sort it A–Z, by recently added or by most played, and use **Tonight** to see only the games that suit a number of players and the time you have. Each box shows how often it was played, and games not played for over six months look faded. Long-press a box to log a play, open the game or remove it from the shelf (with **Undo**).
- Move between **Shelf**, **Catalogue**, **Plays** and **Stats** with the floating toolbar at the bottom. The **+** next to it opens a small menu: **Log a play** (choose the game, your shelf first, then fill in the play) or **Add a game** (choose one that isn't on your shelf yet; **Undo** is offered).
- You can also tap **Log a play** on any game's page. Only the date is required; you can add the number of players, their names and scores, the duration, notes and the result. Mark any number of winners with the trophy next to each player, or choose **Nobody won** (for example, a lost co-op game). Once your profile has a name, **Add me** puts you in the player list in one tap. Winners are listed first on the play's page and on the shared image.
- Attach photos from your device when logging or editing a play. Tap a saved photo in the game's history or **Plays** tab to see it at a larger size.
- To fix or remove a play, open the ⋮ menu next to it, on the game's page or in the **Plays** tab. A deleted play can be restored with **Undo**.
- Choose **Share** in the same menu to turn a play into a picture: the first photo (or the game's cover), title, date, duration, players and scores, with the app logo. Check the preview, then send or save it from your device's share menu.
- A game's page shows its history, play count, wins, win rate and recorded time. Wins and win rate are yours: a play counts when you are among its players (by your profile name, ignoring case) and its winners or **Nobody won** (a loss) are marked, or when it has a single result saved before winners could be marked. Add custom fields for details such as edition, shelf location or purchase price.
- The **Stats** tab lists the games you have played, most recently played first. Tap one for its figures: plays, your win rate, average duration, average duration per player (each play's minutes divided by its players), average number of players, total time, the highest and average winning scores, and how each player has done. Averages leave out plays without a recorded duration or number of players.
- The **Plays** tab shows your journal across all games. Tap a play to open its page with everything recorded about it, where you can also edit, share or delete it, or jump to the game.
- Tap your avatar in the top bar to open your **Profile**. Choose a photo (or show your initials) and set your name, which is how the app recognises you among a play's players. The profile totals all your plays: wins, win rate, time played, different games, your most-played game and most frequent opponent.
- **Settings** lets you rename your library (its name heads the home screen) and change the language, the appearance and the app's main colour. Automatic language selection uses English when the device language is unsupported.

The catalogue and its original box illustrations are included with the app. The collection, play history, custom fields and preferences are stored on the device. There is no account or cloud sync.

## Development

```sh
dart format lib test tool
flutter analyze --no-pub
flutter test --no-pub
```

The bundled game list lives in `lib/data/board_game_catalogue.dart`. Use stable IDs when adding titles, since saved entries reference those IDs. UI translations are in `lib/l10n/app_en.arb` and `lib/l10n/app_it.arb`. Regenerate localizations with `flutter gen-l10n` after an edit.

The template's Firebase integration is unconfigured and optional. The app runs without Firebase or Google Play services. Before a Play release, choose the final Android application ID, configure release signing with your own keystore, and use a Play installation to test in-app updates.
