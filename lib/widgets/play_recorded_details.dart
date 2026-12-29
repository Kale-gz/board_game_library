import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/widgets/play_photo_gallery.dart';

/// The players of a play in the order the user put them in (the
/// leaderboard), a trophy after each winner, and the play's photos.
class PlayRecordedDetails extends StatelessWidget {
  const PlayRecordedDetails({
    super.key,
    required this.play,
    required this.photoStorage,
    this.padding = EdgeInsets.zero,
  });

  final GamePlay play;
  final PlayPhotoStorage photoStorage;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final players = play.leaderboard;
    if (players.isEmpty && play.photoIds.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    )..maximumFractionDigits = 3;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (players.isNotEmpty) ...[
            Text(l10n.playPlayerDetails, style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final (:index, :player) in players)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        player.name.isEmpty
                            ? l10n.playPlayerNumber(index + 1)
                            : player.name,
                      ),
                    ),
                    if (player.score case final score?) ...[
                      const SizedBox(width: 12),
                      // Just the number, like a scoreboard; screen readers
                      // still hear "Score".
                      Flexible(
                        child: Text(
                          numbers.format(score),
                          semanticsLabel: l10n.playRecordedScore(
                            numbers.format(score),
                          ),
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                    // Winners' trophies close their rows, after the score.
                    if (player.won) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.emoji_events,
                        size: 18,
                        color: theme.colorScheme.primary,
                        semanticLabel: l10n.playWinner,
                      ),
                    ],
                  ],
                ),
              ),
          ],
          if (play.photoIds.isNotEmpty) ...[
            if (players.isNotEmpty) const SizedBox(height: 8),
            Text(l10n.playPhotoSection, style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            PlayPhotoGallery(photoIds: play.photoIds, storage: photoStorage),
          ],
        ],
      ),
    );
  }
}
