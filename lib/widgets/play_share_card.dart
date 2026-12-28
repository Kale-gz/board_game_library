import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';

const _ink = Color(0xFFFFF7EE);
const _muted = Color(0xFFE9D6C6);
const _winnerColor = Color(0xFFFFB59B);
const _divider = Color(0x2EFFFFFF);
const _photoShade = Color(0xFF1C110B);

/// The most scoreboard rows that fit; beyond it the last row counts the rest.
const _maxRows = 14;

/// A business-card summary of a play: the details sit over the match photo,
/// or beside the game cover when the play has no photo. It always renders the
/// same way, whatever the app theme or text size, because it is exported as an
/// image.
class PlayShareCard extends StatelessWidget {
  const PlayShareCard({
    super.key,
    required this.game,
    required this.play,
    this.photo,
  });

  /// Logical size; exporting at [pixelRatio] gives a 1400 × 800 px image.
  static const size = Size(700, 400);
  static const pixelRatio = 2.0;

  /// The app logo, decoded at the size the exported card needs.
  static const logo = ResizeImage(
    AssetImage('assets/icons/app_icon.png'),
    width: 96,
  );

  /// The match photo, decoded no larger than the exported card.
  static ImageProvider<Object> photoImage(Uint8List bytes) =>
      ResizeImage(MemoryImage(bytes), width: 1400);

  final BoardGame game;
  final GamePlay play;

  /// The play's first photo, if it has one.
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final numbers = NumberFormat.decimalPattern(locale)
      ..maximumFractionDigits = 20;
    final rows = _rows(l10n, numbers);
    final twoColumns = rows.length > 5;
    final photo = this.photo;
    final cover = gameCoverColors(game);
    final shade = photo == null
        ? Color.lerp(cover.background, Colors.black, .75)!
        : _photoShade;
    final duration = play.durationMinutes;
    final playerCount = play.playerCount;
    // Two score columns reach further right, so the cover shrinks to stay
    // clear of them. Covers keep the 300 × 420 artboard's proportions.
    final coverWidth = twoColumns ? 180.0 : 224.0;
    final coverHeight = coverWidth * 1.4;
    return MediaQuery.withNoTextScaling(
      child: DefaultTextStyle(
        style: const TextStyle(color: _ink, fontSize: 15),
        child: SizedBox.fromSize(
          size: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(.5, -.2),
                    radius: 1.1,
                    colors: [cover.glow, cover.background],
                  ),
                ),
              ),
              if (photo != null)
                Image(
                  image: photoImage(photo),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              // Keeps the text side dark enough to read on any background.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      shade.withValues(alpha: .94),
                      shade.withValues(alpha: twoColumns ? .88 : .82),
                      shade.withValues(alpha: photo == null ? 0 : .15),
                    ],
                    stops: [0, twoColumns ? .58 : .48, photo == null ? .78 : 1],
                  ),
                ),
              ),
              if (photo == null)
                Positioned(
                  right: twoColumns ? 40 : 56,
                  top: (size.height - coverHeight) / 2,
                  width: coverWidth,
                  height: coverHeight,
                  child: Transform.rotate(
                    angle: 5 * math.pi / 180,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x73000000),
                            blurRadius: 28,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: GameCover(game: game),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: twoColumns ? 460 : 380,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 28, 24, 56),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'serif',
                          fontFamilyFallback: ['Georgia', 'Times New Roman'],
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          if (duration != null)
                            _Detail(
                              icon: Icons.schedule,
                              text: l10n.detailMinutes(duration),
                            ),
                          if (playerCount != null)
                            _Detail(
                              icon: Icons.people_outline,
                              text: l10n.detailPlayerCount(playerCount),
                            ),
                          _Detail(
                            icon: Icons.calendar_today,
                            text: DateFormat.yMMMd(locale).format(play.date),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: _Scoreboard(rows: rows, twoColumns: twoColumns),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 32,
                bottom: 18,
                child: _Brand(name: l10n.appTitle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Players with a name or score, highest score first. Players without a
  /// score keep their recorded order after the others.
  List<_ScoreRow> _rows(AppLocalizations l10n, NumberFormat numbers) {
    final players = [
      for (final (index, player) in play.participants.indexed)
        if (player.name.isNotEmpty || player.score != null)
          (index: index, player: player),
    ];
    players.sort((a, b) {
      final scoreA = a.player.score;
      final scoreB = b.player.score;
      if (scoreA != scoreB) {
        if (scoreA == null) return 1;
        if (scoreB == null) return -1;
        return scoreB.compareTo(scoreA);
      }
      return a.index.compareTo(b.index);
    });
    final scores = [for (final entry in players) ?entry.player.score];
    // A winner needs someone to beat: at least two recorded scores.
    final best = scores.length < 2
        ? null
        : scores.reduce((a, b) => a > b ? a : b);
    final rows = <_ScoreRow>[];
    for (final (:index, :player) in players) {
      final score = player.score;
      rows.add(
        _ScoreRow(
          player.name.isEmpty ? l10n.playPlayerNumber(index + 1) : player.name,
          score: score == null ? null : numbers.format(score),
          winner: best != null && score == best,
        ),
      );
    }
    if (rows.length <= _maxRows) return rows;
    return [
      ...rows.take(_maxRows - 1),
      _ScoreRow(
        l10n.playShareMorePlayers(rows.length - (_maxRows - 1)),
        summary: true,
      ),
    ];
  }
}

class _ScoreRow {
  const _ScoreRow(
    this.name, {
    this.score,
    this.winner = false,
    this.summary = false,
  });

  final String name;
  final String? score;
  final bool winner;

  /// The "+N more" row that replaces players who do not fit.
  final bool summary;
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: _muted),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(color: _muted, fontSize: 14)),
      ],
    );
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.rows, required this.twoColumns});

  final List<_ScoreRow> rows;
  final bool twoColumns;

  @override
  Widget build(BuildContext context) {
    final half = (rows.length + 1) ~/ 2;
    // Never scrolls: it only clips if the text turns out larger than planned.
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: twoColumns
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _column(rows.take(half))),
                const SizedBox(width: 22),
                Expanded(child: _column(rows.skip(half))),
              ],
            )
          : _column(rows),
    );
  }

  Widget _column(Iterable<_ScoreRow> rows) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) _ScoreLine(row: row, compact: twoColumns),
      ],
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({required this.row, required this.compact});

  final _ScoreRow row;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: row.winner ? _winnerColor : (row.summary ? _muted : _ink),
      fontSize: compact ? 15 : 17,
      fontWeight: row.winner ? FontWeight.w700 : FontWeight.w400,
    );
    return Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 5 : 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _divider)),
      ),
      child: Row(
        children: [
          if (row.winner) ...[
            Icon(
              Icons.emoji_events,
              size: compact ? 16 : 18,
              color: _winnerColor,
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              row.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (row.score case final score?) ...[
            const SizedBox(width: 10),
            // Unusually long scores end in "…" instead of overflowing the row.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 72 : 96),
              child: Text(
                score,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image(
            image: PlayShareCard.logo,
            width: 24,
            height: 24,
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.square(dimension: 24),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          name,
          style: const TextStyle(
            color: _muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
