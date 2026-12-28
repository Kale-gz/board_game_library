import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';

class GameShelf extends StatelessWidget {
  const GameShelf({super.key, required this.games, required this.onGame});

  final List<BoardGame> games;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final wood = dark ? const Color(0xFF51362B) : const Color(0xFFAD7454);
    final backing = dark
        ? const [Color(0xFF342720), Color(0xFF49362C)]
        : const [Color(0xFFDAB097), Color(0xFFF2D4B9)];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wideText = MediaQuery.textScalerOf(context).scale(14) > 19;
        final columns = (constraints.maxWidth / (wideText ? 165 : 107))
            .floor()
            .clamp(2, 5)
            .toInt();
        final lastColor = dark
            ? const Color(0xFF2D211B)
            : const Color(0xFF754B35);
        final textColor = dark
            ? const Color(0xFFF8E7D5)
            : const Color(0xFF462E23);
        final rows = (games.length / columns).ceil();
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: wood.withValues(alpha: .25),
                offset: const Offset(0, 8),
                blurRadius: 18,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: ColoredBox(
              color: wood,
              child: CustomPaint(
                painter: const _WoodGrain(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 12, 9, 9),
                  child: Column(
                    children: [
                      for (var row = 0; row < math.max(rows, 1); row++) ...[
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12),
                            ),
                            gradient: LinearGradient(
                              colors: backing,
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          child: games.isEmpty
                              ? const SizedBox(
                                  height: 172,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _ShelfDecoration(),
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    5,
                                    12,
                                    5,
                                    6,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (var col = 0; col < columns; col++)
                                        Expanded(
                                          child:
                                              row * columns + col < games.length
                                              ? _ShelfGame(
                                                  game:
                                                      games[row * columns +
                                                          col],
                                                  color: textColor,
                                                  onGame: onGame,
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                    ],
                                  ),
                                ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          height: 9,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [wood, lastColor],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        if (row + 1 < rows) const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShelfGame extends StatelessWidget {
  const _ShelfGame({
    required this.game,
    required this.color,
    required this.onGame,
  });

  final BoardGame game;
  final Color color;
  final ValueChanged<BoardGame> onGame;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onGame(game),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: .76,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          top: 3,
                          bottom: 0,
                          left: 3,
                          right: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF5B4840),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x55462F21),
                                  blurRadius: 4,
                                  offset: Offset(1, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AspectRatio(
                            aspectRatio: 5 / 7,
                            child: ExcludeSemantics(
                              child: GameCover(game: game),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                game.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WoodGrain extends CustomPainter {
  const _WoodGrain();

  @override
  void paint(Canvas canvas, Size size) {
    final grain = Paint()
      ..color = const Color(0x29814729)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (var x = 3.0; x < size.width; x += 5) {
      final line = Path()
        ..moveTo(x, 0)
        ..cubicTo(
          x - 6,
          size.height * .3,
          x + 6,
          size.height * .67,
          x,
          size.height,
        );
      canvas.drawPath(line, grain);
    }
  }

  @override
  bool shouldRepaint(_WoodGrain oldDelegate) => false;
}

class _ShelfDecoration extends CustomPainter {
  const _ShelfDecoration();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height);
    final scale = math.min(1.0, size.width / 250);
    canvas.scale(scale);
    final fill = Paint();
    canvas.drawOval(
      const Rect.fromLTWH(-100, -12, 205, 14),
      fill..color = const Color(0x1F4B3025),
    );

    // A potted plant and two dice sit on the empty shelf.
    canvas.drawLine(
      const Offset(-49, -41),
      const Offset(-48, -111),
      Paint()
        ..color = const Color(0xFF4C6845)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    _leaf(
      canvas,
      const Offset(-49, -48),
      const Offset(-92, -82),
      const Color(0xFF758858),
    );
    _leaf(
      canvas,
      const Offset(-49, -62),
      const Offset(-16, -97),
      const Color(0xFF527048),
    );
    _leaf(
      canvas,
      const Offset(-48, -81),
      const Offset(-73, -115),
      const Color(0xFF6A8250),
    );
    _leaf(
      canvas,
      const Offset(-48, -94),
      const Offset(-29, -130),
      const Color(0xFF7E905E),
    );
    final pot = Path()
      ..moveTo(-77, -48)
      ..lineTo(-22, -48)
      ..lineTo(-28, -12)
      ..quadraticBezierTo(-30, -6, -37, -6)
      ..lineTo(-62, -6)
      ..quadraticBezierTo(-68, -6, -71, -12)
      ..close();
    canvas.drawPath(pot, fill..color = const Color(0xFFAE593F));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-80, -51, 61, 10),
        const Radius.circular(4),
      ),
      fill..color = const Color(0xFFCA7858),
    );

    _die(canvas, const Offset(37, -25), -.23, const Color(0xFFFCF0DB), 3);
    _die(canvas, const Offset(76, -24), .20, const Color(0xFFDC9B72), 5);
    canvas.restore();
  }

  void _leaf(Canvas canvas, Offset start, Offset end, Color color) {
    final direction = end - start;
    final normal = Offset(-direction.dy, direction.dx) * .32;
    final middle = (start + end) * .5;
    canvas.drawPath(
      Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(
          middle.dx + normal.dx,
          middle.dy + normal.dy,
          end.dx,
          end.dy,
        )
        ..quadraticBezierTo(
          middle.dx - normal.dx,
          middle.dy - normal.dy,
          start.dx,
          start.dy,
        )
        ..close(),
      Paint()..color = color,
    );
  }

  void _die(Canvas canvas, Offset center, double angle, Color color, int dots) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    const face = Rect.fromLTWH(-17, -17, 34, 34);
    const curve = Radius.circular(7);
    final paint = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(face.shift(const Offset(1, 3)), curve),
      paint..color = const Color(0xFF8B5B45),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(face, curve),
      paint..color = color,
    );
    paint.color = const Color(0xFF6E4939);
    canvas.drawCircle(Offset.zero, 2.4, paint);
    canvas.drawCircle(const Offset(-8, -8), 2.4, paint);
    canvas.drawCircle(const Offset(8, 8), 2.4, paint);
    if (dots == 5) {
      canvas.drawCircle(const Offset(8, -8), 2.4, paint);
      canvas.drawCircle(const Offset(-8, 8), 2.4, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShelfDecoration oldDelegate) => false;
}
