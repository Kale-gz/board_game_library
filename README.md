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

- Browse or search the included catalogue. The search and filters stay at the top while you scroll: sort A–Z, shortest first or newest first, use **Players & time** to see only the games that suit your group, and **Not on my shelf** to hide the games you own. Tap **+** on a card to put that game on your shelf (or **✓** to take it off), with **Undo**; open a game for its page, where **Add to my shelf** works too.
- Missing a game? Tap **Add your own game** in the **Catalogue**, or **Create “…”** when a search finds nothing (also in the game picker behind **+**). Give it a title, player range and play time, and optionally a year, a description and a photo of the box; without a photo the app paints a cover with the title. Your games are listed first in the **Catalogue** under **Your games** and work everywhere a catalogue game does. Edit or delete them from their page; deleting a game also deletes its plays, after a confirmation that says how many.
- The shelf is the home screen. Sort it A–Z, by recently added or by most played, and use **Tonight** to see only the games that suit a number of players and the time you have. Each box shows how often it was played, and games not played for over six months look faded. Long-press a box to log a play, open the game or remove it from the shelf (with **Undo**).
- Move between **Shelf**, **Catalogue**, **Plays** and **Stats** with the floating toolbar at the bottom. The **+** next to it opens a small menu: **Log a play** (choose the game, your shelf first, then fill in the play) or **Add a game** (choose one that isn't on your shelf yet; **Undo** is offered).
- You can also tap **Log a play** on any game's page. Only the date is required; you can add the number of players, their names and scores, the duration, notes and the result. Mark any number of winners with the trophy next to each player, or choose **Nobody won** (for example, a lost co-op game). Once your profile has a name, **Add me** puts you in the player list in one tap. Drag the handle next to each player to put them in finishing order: that order is the play's leaderboard on its page and on the shared image, since scores alone can't rank every game. Winners get a trophy at the end of their row.
- Attach photos from your device when logging or editing a play. Tap a saved photo in the game's history or **Plays** tab to see it at a larger size.
- To fix or remove a play, open the ⋮ menu next to it, on the game's page or in the **Plays** tab. A deleted play can be restored with **Undo**.
- Choose **Share** in the same menu to turn a play into a picture: the first photo (or the game's cover), title, date, duration, players and scores, with the app logo. Check the preview, then send or save it from your device's share menu.
- A game's page shows its history, play count, wins, win rate and recorded time. Wins and win rate are yours: a play counts when you are among its players (by your profile name, ignoring case) and its winners or **Nobody won** (a loss) are marked, or when it has a single result saved before winners could be marked. Add custom fields for details such as edition, shelf location or purchase price.
- The **Stats** tab lists the games you have played, most recently played first. Tap one for its figures: plays, your win rate, average duration, average duration per player (each play's minutes divided by its players), average number of players, total time, the highest and average winning scores, and how each player has done. Averages leave out plays without a recorded duration or number of players.
- Your people and groups make logging faster. In **Stats → Players**, **Add a person** saves someone who hasn't played yet (people from your plays are listed automatically), and **New group** saves people who often play together, such as "Friday crew" (you can be in it too). When logging a play, **Add quickly** offers one-tap chips for your groups and people, most frequent first; **Save as group** keeps the players you entered for next time. Renaming or merging a player also updates your saved people and groups.
- In the **Stats** tab, switch to **Players** to see everyone you have played with, most plays first, with your head-to-head record against each (plays you were both in with a result marked; a shared win counts for neither). Open a player for their win rate, the game they play most and the recent plays they were in. **Rename player** changes the name in every play; renaming to a name already in use merges the two players, after a confirmation. Players who were in the same play can't be merged, and nobody can be renamed to your profile name.
- When you share a play's image, its `meepleshelf://play` link goes along as text: the game, date, duration and players with scores and winners, but not notes or photos. A friend with the app taps the link where the chat app makes such links tappable, or copies it and chooses **+ → Import a play**. A preview shows the play and asks **Which one is you?** (preselected by the profile name), so it counts in their stats; a game of the sender's own is added or matched by title, and importing the same play again updates it.
- The **Plays** tab shows your journal across all games, grouped by month, with a summary of this month (plays, time played and the most played game) and a search by game or player name. Each card shows the game, date, player count, who won and the first photo; tap it for the play's page with everything recorded about it, where you can also edit, share or delete it, or jump to the game. Scores are listed as plain numbers next to each player.
- Tap your avatar in the top bar to open your **Profile**. Choose a photo (or show your initials) and set your name, which is how the app recognises you among a play's players. The profile totals all your plays: wins, win rate, time played, different games, your most-played game and most frequent opponent.
- **Settings** lets you rename your library (its name heads the home screen) and change the language, the appearance and the app's main colour. Automatic language selection uses English when the device language is unsupported.

The catalogue and its original box illustrations are included with the app. The collection, your own games, play history, custom fields and preferences are stored on the device. There is no account or cloud sync, so make backups:

- **Settings → Backup → Create backup** saves everything (shelf, your own games, plays, profile, custom fields and settings) in one JSON file and opens the share menu, so you can keep it in your files or a cloud drive, or send it. Photos are included unless you turn off **Include photos**, which gives a much smaller file. Settings shows when you last made one.
- **Restore from backup** opens a backup file, shows what it holds and, once you confirm, replaces everything on the device with it. Anything added since the backup was made is lost.

## Development

```sh
dart format lib test tool
flutter analyze --no-pub
flutter test --no-pub
```

Shared plays use the `meepleshelf` link scheme, registered in `android/app/src/main/AndroidManifest.xml` and `ios/Runner/Info.plist` and named in `SharedPlay.scheme`. Apps derived from this template should pick a scheme of their own in all three places.

The bundled game list lives in `lib/data/board_game_catalogue.dart`. Use stable IDs when adding titles, since saved entries reference those IDs. UI translations are in `lib/l10n/app_en.arb` and `lib/l10n/app_it.arb`. Regenerate localizations with `flutter gen-l10n` after an edit.

The template's Firebase integration is unconfigured and optional. The app runs without Firebase or Google Play services. Before a Play release, choose the final Android application ID, configure release signing with your own keystore, and use a Play installation to test in-app updates.
