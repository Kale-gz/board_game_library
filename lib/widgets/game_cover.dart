import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

/// Lends [GameCover] the storage that holds the box photos of the user's own
/// games. Without it, those games show a painted cover.
class CoverPhotoScope extends InheritedWidget {
  const CoverPhotoScope({
    super.key,
    required this.storage,
    required super.child,
  });

  final PlayPhotoStorage storage;

  static PlayPhotoStorage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CoverPhotoScope>()?.storage;

  @override
  bool updateShouldNotify(CoverPhotoScope oldWidget) =>
      storage != oldWidget.storage;
}

/// A contained box face with original artwork, independent of network access,
/// or the box photo of one of the user's own games. The caller supplies its
/// dimensions (normally a portrait aspect ratio).
class GameCover extends StatelessWidget {
  const GameCover({
    super.key,
    required this.game,
    this.photo,
    this.readStoredPhoto = true,
  });

  final BoardGame game;

  /// The box photo, when the caller has already read it, as for an exported
  /// image. Otherwise it is read through [CoverPhotoScope].
  final Uint8List? photo;

  /// False where a photo read later would arrive too late, as in an exported
  /// image: without [photo], the painted cover is shown.
  final bool readStoredPhoto;

  @override
  Widget build(BuildContext context) {
    final original = CustomPaint(
      painter: _GameCoverPainter(game),
      child: const SizedBox.expand(),
    );
    final asset = game.publisherCoverAsset;
    final photoId = game.coverPhotoId;
    final storage = readStoredPhoto ? CoverPhotoScope.maybeOf(context) : null;
    final Widget cover;
    if (photo case final bytes?) {
      cover = _PhotoCover(bytes: bytes, fallback: original);
    } else if (photoId != null && storage != null) {
      cover = _StoredPhotoCover(
        // A new photo gets a new ID, so its bytes are read again.
        key: ValueKey(photoId),
        id: photoId,
        storage: storage,
        fallback: original,
      );
    } else if (asset != null) {
      cover = Image.asset(
        asset,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => original,
      );
    } else {
      cover = original;
    }
    return Semantics(
      image: true,
      label: game.title,
      child: ExcludeSemantics(child: cover),
    );
  }
}

/// A box photo shaped like the painted covers.
class _PhotoCover extends StatelessWidget {
  const _PhotoCover({
    required this.bytes,
    required this.fallback,
    this.resize = false,
  });

  final Uint8List bytes;
  final Widget fallback;

  /// Decodes the photo at the size it is shown. Off where the caller has
  /// already decoded it at full size, as for an exported image.
  final bool resize;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: 300 / 420,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Box photos are mostly wider than the portrait cover, so the
              // height decides how sharp the cropped photo looks.
              final pixels = MediaQuery.devicePixelRatioOf(context);
              final height = constraints.maxHeight * pixels;
              return Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                cacheHeight: resize && height.isFinite && height > 0
                    ? height.ceil()
                    : null,
                errorBuilder: (context, error, stackTrace) => fallback,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Reads a box photo once; the painted cover shows until it is ready, or
/// for good if the photo cannot be read.
class _StoredPhotoCover extends StatefulWidget {
  const _StoredPhotoCover({
    super.key,
    required this.id,
    required this.storage,
    required this.fallback,
  });

  final String id;
  final PlayPhotoStorage storage;
  final Widget fallback;

  @override
  State<_StoredPhotoCover> createState() => _StoredPhotoCoverState();
}

class _StoredPhotoCoverState extends State<_StoredPhotoCover> {
  late final Future<Uint8List?> _photo = _read();

  Future<Uint8List?> _read() async {
    try {
      return await widget.storage.read(widget.id);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _photo,
      builder: (context, snapshot) => switch (snapshot.data) {
        final bytes? => _PhotoCover(
          bytes: bytes,
          fallback: widget.fallback,
          resize: true,
        ),
        null => widget.fallback,
      },
    );
  }
}

/// The main background colours of [game]'s painted cover, so surfaces placed
/// behind the cover can match it.
({Color background, Color glow}) gameCoverColors(BoardGame game) {
  final palette = _GameCoverPainter(game)._palette;
  return (background: palette.background, glow: palette.glow);
}

class _CoverPalette {
  const _CoverPalette(this.background, this.glow, this.ink, this.accent);

  final Color background;
  final Color glow;
  final Color ink;
  final Color accent;
}

/// Each scene is an original thematic composition, never a publisher logo or
/// a reproduction of a box illustration. A fixed artboard preserves small
/// cover typography while the surrounding app honors device text scaling.
class _GameCoverPainter extends CustomPainter {
  _GameCoverPainter(this.game);

  final BoardGame game;
  static const _cream = Color(0xFFFFEED0);
  static const _gold = Color(0xFFE6B85C);

  /// The user's own games take one of these, chosen by their title.
  static const _customPalettes = [
    _CoverPalette(
      Color(0xFF5B2A3C),
      Color(0xFF8E4A5E),
      _cream,
      Color(0xFFF0B66E),
    ),
    _CoverPalette(
      Color(0xFF1F4B3F),
      Color(0xFF3F7D66),
      _cream,
      Color(0xFFE9C46A),
    ),
    _CoverPalette(
      Color(0xFF2B3A67),
      Color(0xFF4F67A8),
      _cream,
      Color(0xFFF2A65A),
    ),
    _CoverPalette(
      Color(0xFF6B3E1F),
      Color(0xFFA3653A),
      _cream,
      Color(0xFFF3D27A),
    ),
    _CoverPalette(
      Color(0xFF3D2C5A),
      Color(0xFF6C4E9A),
      _cream,
      Color(0xFFE8B4BC),
    ),
  ];

  _CoverPalette get _palette => switch (game.id) {
    'azul' => const _CoverPalette(
      Color(0xFF133E63),
      Color(0xFF217D9C),
      _cream,
      Color(0xFFF6C46C),
    ),
    'carcassonne' => const _CoverPalette(
      Color(0xFF24534C),
      Color(0xFF628D70),
      _cream,
      Color(0xFFE9BE79),
    ),
    'cascadia' => const _CoverPalette(
      Color(0xFFDDECE7),
      Color(0xFF9BC5B7),
      Color(0xFF174A45),
      Color(0xFFCC7C4B),
    ),
    'catan' => const _CoverPalette(
      Color(0xFFA43F31),
      Color(0xFFD78746),
      _cream,
      Color(0xFFF6D393),
    ),
    'codenames' => const _CoverPalette(
      Color(0xFF132D3A),
      Color(0xFF305967),
      _cream,
      Color(0xFFED8666),
    ),
    'dixit' => const _CoverPalette(
      Color(0xFF4D386C),
      Color(0xFF9B769D),
      _cream,
      Color(0xFFF3C584),
    ),
    'everdell' => const _CoverPalette(
      Color(0xFF163E37),
      Color(0xFF46754C),
      _cream,
      Color(0xFFE4B96E),
    ),
    'heat' => const _CoverPalette(
      Color(0xFFF2DEAE),
      Color(0xFFEAC683),
      Color(0xFFAA362C),
      Color(0xFF244A55),
    ),
    'jaipur' => const _CoverPalette(
      Color(0xFF853F59),
      Color(0xFFD58A80),
      _cream,
      Color(0xFFF0C06C),
    ),
    'kingdomino' => const _CoverPalette(
      Color(0xFFCCE1A9),
      Color(0xFF8DB895),
      Color(0xFF284E44),
      Color(0xFFD79842),
    ),
    'pandemic' => const _CoverPalette(
      Color(0xFF132C4E),
      Color(0xFF1B5C73),
      _cream,
      Color(0xFF7AC5C3),
    ),
    'patchwork' => const _CoverPalette(
      Color(0xFFF0D9BE),
      Color(0xFFE4B5AA),
      Color(0xFF375B64),
      Color(0xFFB85A56),
    ),
    'scout' => const _CoverPalette(
      Color(0xFF234D68),
      Color(0xFF478A9C),
      _cream,
      Color(0xFFF3AD69),
    ),
    'splendor' => const _CoverPalette(
      Color(0xFF243547),
      Color(0xFF40576A),
      _cream,
      Color(0xFFE6B85C),
    ),
    'the-crew' => const _CoverPalette(
      Color(0xFF17243F),
      Color(0xFF4D527A),
      _cream,
      Color(0xFFE7A56A),
    ),
    'ticket-to-ride' => const _CoverPalette(
      Color(0xFF224658),
      Color(0xFF548995),
      _cream,
      Color(0xFFE4AF61),
    ),
    'wingspan' => const _CoverPalette(
      Color(0xFFEEE7C8),
      Color(0xFFBDD5C8),
      Color(0xFF365E61),
      Color(0xFFBD7848),
    ),
    _ when game.isCustom =>
      _customPalettes[game.title.codeUnits.fold(
            0,
            (hash, unit) => (hash * 31 + unit) & 0x7fffffff,
          ) %
          _customPalettes.length],
    _ => const _CoverPalette(
      Color(0xFF6A573A),
      Color(0xFFA6854E),
      _cream,
      Color(0xFFEBCC87),
    ),
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.width / 300, size.height / 420);
    final p = _palette;
    canvas.save();
    canvas.translate(
      (size.width - 300 * scale) / 2,
      (size.height - 420 * scale) / 2,
    );
    canvas.scale(scale);
    final frame = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3, 3, 294, 414),
      const Radius.circular(13),
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = LinearGradient(
          colors: [p.background, p.glow, p.background],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(const Rect.fromLTWH(0, 0, 300, 420)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(10, 10, 280, 400),
        const Radius.circular(8),
      ),
      Paint()
        ..color = p.accent.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    _text(
      canvas,
      'M E E P L E   S H E L F',
      20,
      25,
      260,
      9,
      p.ink,
      spacing: 1.2,
    );
    final title = switch (game.id) {
      'heat' => 'HEAT',
      'the-crew' => 'THE CREW',
      'ticket-to-ride' => 'TICKET TO RIDE',
      _ => game.title.toUpperCase(),
    };
    _text(
      canvas,
      title,
      17,
      48,
      266,
      title.length > 13 ? 27 : 34,
      p.ink,
      weight: FontWeight.w900,
      spacing: title.length > 13 ? 0.8 : 1.4,
    );
    final subtitle = switch (game.id) {
      'heat' => 'PEDAL TO THE METAL',
      'the-crew' => 'THE QUEST FOR PLANET NINE',
      _ => '',
    };
    if (subtitle.isNotEmpty) {
      _text(canvas, subtitle, 19, 97, 262, 10, p.ink, spacing: 1.1);
    }
    _line(canvas, const Offset(104, 124), const Offset(196, 124), p.accent, 1);
    _diamond(canvas, const Offset(150, 124), 4, p.accent);
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(12, 136, 276, 238));
    canvas.translate(0, 136);
    switch (game.id) {
      case 'azul':
        _azul(canvas);
      case 'carcassonne':
        _carcassonne(canvas);
      case 'cascadia':
        _cascadia(canvas);
      case 'catan':
        _catan(canvas);
      case 'codenames':
        _codenames(canvas);
      case 'dixit':
        _dixit(canvas);
      case 'everdell':
        _everdell(canvas);
      case 'heat':
        _heat(canvas);
      case 'jaipur':
        _jaipur(canvas);
      case 'kingdomino':
        _kingdomino(canvas);
      case 'pandemic':
        _pandemic(canvas);
      case 'patchwork':
        _patchwork(canvas);
      case 'scout':
        _scout(canvas);
      case 'splendor':
        _splendor(canvas);
      case 'the-crew':
        _crew(canvas);
      case 'ticket-to-ride':
        _ticket(canvas);
      case 'wingspan':
        _wingspan(canvas);
      default:
        if (game.isCustom) {
          _meeples(canvas, p);
        } else {
          _wonders(canvas);
        }
    }
    canvas.restore();
    final players = game.minPlayers == game.maxPlayers
        ? '${game.minPlayers}'
        : '${game.minPlayers}–${game.maxPlayers}';
    _text(
      canvas,
      [
        if (game.year case final year?) '$year',
        players,
        '${game.playMinutes} min',
      ].join('   ·   '),
      16,
      391,
      268,
      10,
      p.ink,
      spacing: 0.6,
    );
    canvas.restore();
  }

  void _azul(Canvas c) {
    final colors = [
      _cream,
      const Color(0xFFF3C060),
      const Color(0xFF43B5BC),
      const Color(0xFF123C6D),
    ];
    c.save();
    c.translate(150, 115);
    c.rotate(-0.11);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        final x = -116.0 + col * 59;
        final y = -114.0 + row * 59;
        _rect(c, x + 2, y + 3, 53, 53, const Color(0xFF082F47));
        _rect(c, x, y, 52, 52, colors[(row + col) % 4]);
        final center = Offset(x + 26, y + 26);
        _star(
          c,
          center,
          22,
          9,
          8,
          (row + col).isEven ? const Color(0xFF176E91) : _cream,
        );
        _diamond(c, center, 9, const Color(0xFFE0AD54));
        for (final dx in [6.0, 46.0]) {
          for (final dy in [6.0, 46.0]) {
            _circle(c, Offset(x + dx, y + dy), 2, const Color(0xFF133E63));
          }
        }
      }
    }
    c.restore();
  }

  void _carcassonne(Canvas c) {
    _circle(c, const Offset(225, 49), 30, _gold.withValues(alpha: 0.65));
    _hill(c, 125, const Color(0xFF7B9D6F));
    _hill(c, 173, const Color(0xFF436C51));
    final road = Path()
      ..moveTo(180, 245)
      ..cubicTo(68, 191, 250, 191, 155, 144);
    c.drawPath(
      road,
      Paint()
        ..color = const Color(0xFFD1BF90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18,
    );
    _rect(c, 56, 118, 186, 60, const Color(0xFFCBA76A));
    for (var x = 60.0; x < 242; x += 19) {
      _rect(c, x, 109, 11, 17, const Color(0xFFE1C58C));
    }
    for (final x in [49.0, 120.0, 220.0]) {
      _rect(c, x, 74, 33, 107, const Color(0xFFE8CEA0));
      _polygon(c, [
        Offset(x - 7, 77),
        Offset(x + 17, 46),
        Offset(x + 40, 77),
      ], const Color(0xFFA2543E));
      _rect(c, x + 12, 101, 9, 17, const Color(0xFF49604F), radius: 4);
      _line(c, Offset(x + 17, 46), Offset(x + 17, 29), _cream, 2);
      _polygon(c, [
        Offset(x + 18, 30),
        Offset(x + 34, 34),
        Offset(x + 18, 39),
      ], _gold);
    }
    _rect(c, 152, 142, 24, 37, const Color(0xFF43534A), radius: 12);
    for (final x in [28.0, 263.0]) {
      _pine(c, x, 197, 34, const Color(0xFF234C42));
    }
  }

  void _cascadia(Canvas c) {
    _circle(c, const Offset(227, 48), 30, const Color(0xFFF3D6A1));
    _mountain(c, 4, 133, 131, 120, const Color(0xFF7FACA4));
    _mountain(c, 116, 142, 177, 138, const Color(0xFF508B88));
    _polygon(c, [
      const Offset(156, 35),
      const Offset(175, 4),
      const Offset(196, 36),
      const Offset(179, 29),
      const Offset(169, 38),
    ], _cream);
    _hill(c, 157, const Color(0xFF5A9877));
    _hill(c, 211, const Color(0xFF2F6F5D));
    final river = Path()
      ..moveTo(245, 139)
      ..cubicTo(132, 181, 139, 193, 35, 243);
    c.drawPath(
      river,
      Paint()
        ..color = const Color(0xFFADD7D1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );
    for (var i = 0; i < 7; i++) {
      _pine(
        c,
        29 + i * 36.0,
        176 + (i % 3) * 13,
        34 + (i % 2) * 17,
        const Color(0xFF28564A),
      );
    }
    // A fox resting beside the river.
    _polygon(c, [
      const Offset(196, 211),
      const Offset(227, 186),
      const Offset(251, 216),
      const Offset(230, 226),
    ], const Color(0xFFD48754));
    _polygon(c, [
      const Offset(232, 191),
      const Offset(240, 170),
      const Offset(247, 196),
      const Offset(258, 189),
      const Offset(259, 212),
      const Offset(244, 217),
    ], const Color(0xFFE2A46C));
    _polygon(c, [
      const Offset(198, 212),
      const Offset(170, 207),
      const Offset(181, 227),
      const Offset(223, 225),
    ], const Color(0xFFD48754));
    _polygon(c, [
      const Offset(170, 207),
      const Offset(181, 227),
      const Offset(189, 220),
    ], _cream);
    _circle(c, const Offset(250, 202), 2, const Color(0xFF254B42));
  }

  void _catan(Canvas c) {
    _circle(c, const Offset(227, 36), 29, const Color(0xFFF6D393));
    _rect(c, 0, 119, 300, 125, const Color(0xFF3F8D94));
    final colors = [
      const Color(0xFFDEA44B),
      const Color(0xFF7A9C61),
      const Color(0xFFA5B585),
      const Color(0xFFBE8058),
      const Color(0xFF708F8A),
    ];
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        final center = Offset(
          73 + col * 76.0 + (row.isOdd ? 38 : 0),
          71 + row * 65.0,
        );
        _regularPolygon(
          c,
          center,
          42,
          6,
          colors[(row * 2 + col) % 5],
          rotation: math.pi / 6,
        );
        _regularPolygon(
          c,
          center,
          36,
          6,
          _cream.withValues(alpha: 0.12),
          rotation: math.pi / 6,
        );
      }
    }
    _line(c, const Offset(81, 134), const Offset(145, 170), _cream, 5);
    _line(c, const Offset(145, 170), const Offset(214, 130), _cream, 5);
    _house(c, 69, 113, 29, const Color(0xFFB24732));
    _house(c, 132, 150, 27, const Color(0xFFB24732));
    _house(c, 202, 109, 30, const Color(0xFFB24732));
    for (var i = 0; i < 4; i++) {
      final x = 47 + i * 9.0;
      _line(c, Offset(x, 91), Offset(x + 3, 62), _cream, 2);
      _line(c, Offset(x + 2, 70), Offset(x - 4, 64), _cream, 3);
      _line(c, Offset(x + 2, 77), Offset(x + 8, 68), _cream, 3);
    }
    _mountain(c, 219, 193, 46, 36, const Color(0xFF596E69));
  }

  void _codenames(Canvas c) {
    final points = [
      const Offset(63, 43),
      const Offset(207, 39),
      const Offset(127, 119),
      const Offset(229, 187),
      const Offset(52, 196),
    ];
    for (var i = 0; i < points.length; i++) {
      _line(
        c,
        points[i],
        points[(i + 2) % points.length],
        const Color(0xFFD87362),
        2,
      );
    }
    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      c.save();
      c.translate(point.dx, point.dy);
      c.rotate(i.isEven ? -0.1 : 0.12);
      _rect(c, -37, -27, 74, 54, _cream, radius: 3);
      _circle(
        c,
        const Offset(-16, -6),
        8,
        i.isEven ? const Color(0xFF447B99) : const Color(0xFFB95349),
      );
      _rect(
        c,
        -28,
        5,
        25,
        11,
        i.isEven ? const Color(0xFF447B99) : const Color(0xFFB95349),
        radius: 4,
      );
      _line(
        c,
        const Offset(6, -9),
        const Offset(27, -9),
        const Color(0xFF9C9E93),
        3,
      );
      _line(
        c,
        const Offset(6, 0),
        const Offset(22, 0),
        const Color(0xFF9C9E93),
        2,
      );
      _line(
        c,
        const Offset(6, 9),
        const Offset(26, 9),
        const Color(0xFF9C9E93),
        2,
      );
      c.restore();
      _circle(c, point.translate(0, -23), 3, const Color(0xFFCC5A49));
    }
    c.drawCircle(
      const Offset(177, 145),
      38,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    _line(c, const Offset(205, 173), const Offset(244, 221), _gold, 13);
    _line(
      c,
      const Offset(158, 124),
      const Offset(178, 115),
      _cream.withValues(alpha: 0.8),
      3,
    );
  }

  void _dixit(Canvas c) {
    _stars(c, _cream, 14);
    _circle(c, const Offset(79, 57), 35, _cream);
    _circle(c, const Offset(93, 47), 31, const Color(0xFF87678F));
    for (var i = 0; i < 9; i++) {
      _rect(
        c,
        52 + i * 14.0,
        209 - i * 15.0,
        49,
        9,
        i.isEven ? const Color(0xFFEAC495) : const Color(0xFFC7AAAC),
      );
    }
    final balloon = Path()
      ..moveTo(224, 97)
      ..cubicTo(165, 58, 187, 11, 224, 11)
      ..cubicTo(261, 11, 283, 58, 224, 97)
      ..close();
    c.drawPath(balloon, Paint()..color = const Color(0xFFE59B89));
    final stripe = Path()
      ..moveTo(224, 11)
      ..cubicTo(200, 37, 206, 68, 224, 97)
      ..cubicTo(242, 68, 248, 37, 224, 11)
      ..close();
    c.drawPath(stripe, Paint()..color = _gold);
    _line(c, const Offset(214, 89), const Offset(219, 109), _cream, 2);
    _line(c, const Offset(235, 89), const Offset(230, 109), _cream, 2);
    _rect(c, 216, 107, 18, 14, const Color(0xFF694764), radius: 3);
    _cloud(c, 49, 177, const Color(0xFFE8C8C7));
    _cloud(c, 228, 208, const Color(0xFFC5B4CC));
    _bird(c, const Offset(116, 126), 17, _cream);
  }

  void _everdell(Canvas c) {
    _circle(c, const Offset(146, 62), 75, const Color(0xFF779258));
    for (final point in [
      const Offset(70, 67),
      const Offset(221, 71),
      const Offset(111, 36),
      const Offset(190, 28),
    ]) {
      _circle(c, point, 43, const Color(0xFF5C804B));
    }
    final trunk = Path()
      ..moveTo(119, 74)
      ..lineTo(172, 61)
      ..lineTo(183, 174)
      ..lineTo(218, 218)
      ..lineTo(92, 218)
      ..lineTo(119, 175)
      ..close();
    c.drawPath(trunk, Paint()..color = const Color(0xFF9C7950));
    _line(
      c,
      const Offset(149, 96),
      const Offset(144, 192),
      const Color(0xFF705841),
      3,
    );
    _line(
      c,
      const Offset(168, 124),
      const Offset(174, 187),
      const Color(0xFF705841),
      3,
    );
    for (final p in [const Offset(133, 106), const Offset(159, 140)]) {
      _rect(c, p.dx - 9, p.dy - 10, 19, 22, _gold, radius: 8);
      _line(
        c,
        p.translate(0, -8),
        p.translate(0, 10),
        const Color(0xFF725237),
        2,
      );
      _line(
        c,
        p.translate(-8, 0),
        p.translate(8, 0),
        const Color(0xFF725237),
        2,
      );
    }
    _rect(c, 129, 178, 29, 41, const Color(0xFF4B5840), radius: 14);
    _hill(c, 222, const Color(0xFF326C52));
    for (final x in [52.0, 235.0]) {
      _rect(c, x - 5, 192, 11, 32, _cream, radius: 4);
      c.drawArc(
        Rect.fromLTWH(x - 24, 170, 48, 42),
        math.pi,
        math.pi,
        true,
        Paint()..color = const Color(0xFFD18666),
      );
      _circle(c, Offset(x - 11, 182), 3, _cream);
      _circle(c, Offset(x + 5, 177), 4, _cream);
    }
    _circle(c, const Offset(199, 209), 12, const Color(0xFFCEA373));
    _circle(c, const Offset(194, 195), 5, const Color(0xFFCEA373));
    _circle(c, const Offset(207, 196), 5, const Color(0xFFCEA373));
    _circle(c, const Offset(202, 207), 2, const Color(0xFF314E3D));
  }

  void _heat(Canvas c) {
    for (var i = 0; i < 7; i++) {
      _line(
        c,
        Offset(10, 32 + i * 22.0),
        Offset(280, 4 + i * 22.0),
        const Color(0xFFB57848).withValues(alpha: 0.4),
        2,
      );
    }
    final road = Path()
      ..moveTo(-24, 246)
      ..cubicTo(80, 135, 208, 216, 321, 55);
    c.drawPath(
      road,
      Paint()
        ..color = const Color(0xFF375661)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 87,
    );
    c.drawPath(
      road,
      Paint()
        ..color = _cream.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    c.save();
    c.translate(168, 133);
    c.rotate(-0.53);
    _rect(c, -35, -60, 15, 39, const Color(0xFF20333A), radius: 5);
    _rect(c, 20, -60, 15, 39, const Color(0xFF20333A), radius: 5);
    _rect(c, -37, 23, 17, 38, const Color(0xFF20333A), radius: 5);
    _rect(c, 20, 23, 17, 38, const Color(0xFF20333A), radius: 5);
    _rect(c, -23, -72, 46, 139, const Color(0xFFC74C36), radius: 18);
    _rect(c, -4, -67, 8, 130, _cream, radius: 2);
    _rect(c, -14, -9, 28, 34, const Color(0xFF24444E), radius: 12);
    _circle(c, const Offset(0, 11), 9, const Color(0xFFE3C38C));
    _rect(c, -31, -59, 62, 7, const Color(0xFFE58550), radius: 2);
    _rect(c, -30, 54, 60, 7, const Color(0xFFE58550), radius: 2);
    c.restore();
    _line(
      c,
      const Offset(34, 87),
      const Offset(34, 11),
      const Color(0xFF375661),
      3,
    );
    for (var r = 0; r < 4; r++) {
      for (var col = 0; col < 6; col++) {
        _rect(
          c,
          36 + col * 7.0,
          12 + r * 7.0,
          7,
          7,
          (r + col).isEven ? const Color(0xFF375661) : _cream,
        );
      }
    }
  }

  void _jaipur(Canvas c) {
    _circle(c, const Offset(230, 54), 36, const Color(0xFFF3CA83));
    for (final x in [25.0, 216.0]) {
      _rect(c, x, 71, 58, 150, const Color(0xFFD3A168));
      _polygon(c, [
        Offset(x - 8, 73),
        Offset(x + 29, 41),
        Offset(x + 66, 73),
      ], const Color(0xFFE7BC7E));
      _rect(c, x + 20, 110, 18, 45, const Color(0xFF965F65), radius: 9);
    }
    _rect(c, 78, 89, 141, 18, const Color(0xFFE7BC7E));
    for (var i = 0; i < 9; i++) {
      _rect(c, 78 + i * 16.0, 82, 9, 14, const Color(0xFFF0CE93));
    }
    _rect(c, 24, 214, 258, 30, const Color(0xFFAE6F57));
    // Camel silhouette with two baskets of trade goods.
    final camel = Path()
      ..moveTo(86, 193)
      ..lineTo(90, 162)
      ..quadraticBezierTo(98, 145, 112, 157)
      ..quadraticBezierTo(128, 130, 142, 159)
      ..lineTo(162, 163)
      ..lineTo(172, 123)
      ..lineTo(192, 113)
      ..lineTo(204, 123)
      ..lineTo(184, 130)
      ..lineTo(185, 183)
      ..lineTo(174, 193)
      ..lineTo(171, 227)
      ..lineTo(162, 227)
      ..lineTo(157, 193)
      ..lineTo(112, 193)
      ..lineTo(104, 227)
      ..lineTo(95, 227)
      ..lineTo(96, 192)
      ..close();
    c.drawPath(camel, Paint()..color = const Color(0xFF5D4649));
    _rect(c, 111, 164, 44, 26, const Color(0xFFCB785E), radius: 4);
    _diamond(c, const Offset(133, 177), 9, _gold);
    for (final x in [43.0, 239.0]) {
      _regularPolygon(c, Offset(x, 215), 18, 6, _gold);
      _diamond(c, Offset(x, 210), 9, const Color(0xFF4B7C7E));
    }
  }

  void _kingdomino(Canvas c) {
    _cloud(c, 63, 35, _cream);
    _cloud(c, 238, 59, _cream);
    c.save();
    c.translate(150, 164);
    c.rotate(-0.17);
    final colors = [
      const Color(0xFFE6BD62),
      const Color(0xFF608951),
      const Color(0xFF72B6B5),
      const Color(0xFF9DB878),
    ];
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 4; col++) {
        final x = -118 + col * 60.0;
        final y = -68 + row * 48.0;
        _rect(c, x, y, 57, 45, colors[(row + col) % 4], radius: 3);
        if ((row + col) % 3 == 0) {
          _crown(c, Offset(x + 29, y + 22), 12, _cream);
        } else {
          _pine(c, x + 27, y + 37, 23, const Color(0xFF4B7651));
        }
      }
    }
    c.restore();
    _rect(c, 132, 73, 40, 54, const Color(0xFFF7E1AC));
    _rect(c, 122, 68, 18, 64, const Color(0xFFE8C689));
    _rect(c, 164, 68, 18, 64, const Color(0xFFE8C689));
    _polygon(c, [
      const Offset(117, 69),
      const Offset(131, 49),
      const Offset(145, 69),
    ], const Color(0xFFB46F4E));
    _polygon(c, [
      const Offset(159, 69),
      const Offset(173, 49),
      const Offset(187, 69),
    ], const Color(0xFFB46F4E));
    _rect(c, 145, 106, 16, 25, const Color(0xFF57785B), radius: 8);
    _crown(c, const Offset(152, 30), 31, const Color(0xFFDFAC46));
  }

  void _pandemic(Canvas c) {
    const aqua = Color(0xFF79C4C1);
    _circle(c, const Offset(150, 125), 103, const Color(0xFF25596B));
    for (final width in [72.0, 142.0, 202.0]) {
      c.drawOval(
        Rect.fromCenter(
          center: const Offset(150, 125),
          width: width,
          height: 206,
        ),
        Paint()
          ..color = aqua.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    for (final y in [67.0, 125.0, 183.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(150, y), width: 183, height: 32),
        Paint()
          ..color = aqua.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    _polygon(c, [
      const Offset(71, 83),
      const Offset(98, 52),
      const Offset(131, 69),
      const Offset(121, 97),
      const Offset(97, 105),
      const Offset(112, 125),
      const Offset(93, 122),
    ], aqua);
    _polygon(c, [
      const Offset(115, 133),
      const Offset(139, 148),
      const Offset(127, 182),
      const Offset(110, 207),
      const Offset(102, 175),
    ], aqua);
    _polygon(c, [
      const Offset(159, 72),
      const Offset(191, 51),
      const Offset(229, 81),
      const Offset(213, 117),
      const Offset(184, 102),
      const Offset(170, 128),
      const Offset(151, 107),
    ], aqua);
    _polygon(c, [
      const Offset(169, 126),
      const Offset(195, 141),
      const Offset(185, 185),
      const Offset(160, 165),
    ], aqua);
    final nodes = [
      const Offset(91, 91),
      const Offset(122, 156),
      const Offset(174, 94),
      const Offset(216, 113),
      const Offset(204, 184),
    ];
    for (var i = 0; i < nodes.length - 1; i++) {
      _line(c, nodes[i], nodes[i + 1], _gold, 2);
    }
    for (final point in nodes) {
      _circle(c, point, 7, const Color(0xFFED986C));
      _circle(c, point, 3, _cream);
    }
    for (final point in [const Offset(33, 199), const Offset(254, 41)]) {
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4;
        final end = point + Offset(math.cos(angle) * 20, math.sin(angle) * 20);
        _line(c, point, end, const Color(0xFFDE7964), 3);
        _circle(c, end, 3, const Color(0xFFDE7964));
      }
      _circle(c, point, 11, const Color(0xFFDE7964));
      _circle(c, point.translate(-3, -3), 3, _cream);
    }
  }

  void _patchwork(Canvas c) {
    final colors = [
      const Color(0xFF5E8D96),
      const Color(0xFFC9786B),
      const Color(0xFFDEB766),
      const Color(0xFF839F86),
    ];
    c.save();
    c.translate(150, 120);
    c.rotate(-0.08);
    for (var r = 0; r < 4; r++) {
      for (var col = 0; col < 4; col++) {
        final x = -118 + col * 60.0;
        final y = -110 + r * 56.0;
        _rect(c, x, y, 58, 54, colors[(r + col) % 4], radius: 3);
        for (var i = 0; i < 6; i++) {
          _line(
            c,
            Offset(x + 5 + i * 9, y + 5),
            Offset(x + 9 + i * 9, y + 5),
            _cream,
            1,
          );
          _line(
            c,
            Offset(x + 5 + i * 9, y + 49),
            Offset(x + 9 + i * 9, y + 49),
            _cream,
            1,
          );
        }
        if ((r + col).isEven) {
          _star(c, Offset(x + 29, y + 27), 18, 9, 4, _cream);
        } else {
          _circle(c, Offset(x + 29, y + 27), 13, _cream);
          for (final dx in [-4.0, 4.0]) {
            for (final dy in [-4.0, 4.0]) {
              _circle(
                c,
                Offset(x + 29 + dx, y + 27 + dy),
                2,
                colors[(r + col) % 4],
              );
            }
          }
        }
      }
    }
    c.restore();
    final thread = Path()
      ..moveTo(242, 212)
      ..cubicTo(168, 173, 225, 125, 255, 164)
      ..cubicTo(282, 198, 186, 215, 162, 239);
    c.drawPath(
      thread,
      Paint()
        ..color = const Color(0xFF365C65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _line(c, const Offset(246, 224), const Offset(264, 158), _cream, 4);
    _line(
      c,
      const Offset(259, 170),
      const Offset(262, 160),
      const Color(0xFF587880),
      1,
    );
  }

  void _scout(Canvas c) {
    _polygon(c, [
      const Offset(23, 231),
      const Offset(80, 72),
      const Offset(148, 231),
    ], const Color(0xFFEAC994).withValues(alpha: 0.19));
    _polygon(c, [
      const Offset(143, 231),
      const Offset(222, 62),
      const Offset(286, 231),
    ], const Color(0xFFEAC994).withValues(alpha: 0.19));
    _polygon(c, [
      const Offset(39, 122),
      const Offset(149, 13),
      const Offset(261, 122),
    ], const Color(0xFFDE7D65));
    _polygon(c, [
      const Offset(98, 122),
      const Offset(149, 13),
      const Offset(198, 122),
    ], _cream);
    _rect(c, 45, 121, 211, 108, const Color(0xFFDE7D65));
    for (final x in [65.0, 108.0, 195.0, 238.0]) {
      _rect(c, x, 121, 17, 108, _cream);
    }
    _rect(c, 123, 136, 55, 93, const Color(0xFF274E66), radius: 27);
    _line(c, const Offset(149, 15), const Offset(149, -4), _gold, 2);
    _polygon(c, [
      const Offset(151, -3),
      const Offset(176, 3),
      const Offset(151, 9),
    ], _gold);
    for (var i = 0; i < 3; i++) {
      c.save();
      c.translate(91 + i * 57.0, 180);
      c.rotate((i - 1) * 0.18);
      _rect(c, -24, -37, 48, 74, _cream, radius: 5);
      _text(
        c,
        '${i + 3}',
        -21,
        -27,
        42,
        25,
        const Color(0xFFCF705C),
        weight: FontWeight.w800,
      );
      _star(c, const Offset(0, 16), 12, 5, 5, const Color(0xFF54899A));
      c.restore();
    }
    _star(c, const Offset(42, 34), 11, 4, 5, _gold);
    _star(c, const Offset(262, 31), 9, 3, 5, _gold);
  }

  void _splendor(Canvas c) {
    c.drawCircle(
      const Offset(150, 121),
      104,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    c.drawCircle(
      const Offset(150, 121),
      93,
      Paint()
        ..color = _gold.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    _gem(c, const Offset(150, 101), 58, const Color(0xFF57A5B5));
    _gem(c, const Offset(66, 172), 30, const Color(0xFFD17D83));
    _gem(c, const Offset(237, 168), 32, const Color(0xFF78B499));
    _gem(c, const Offset(82, 43), 22, const Color(0xFFCC9F65));
    _gem(c, const Offset(218, 40), 23, const Color(0xFFADA5CD));
    for (var i = 0; i < 5; i++) {
      _circle(c, Offset(105 + i * 23.0, 220 - (i.isOdd ? 3 : 0)), 13, _gold);
      _circle(
        c,
        Offset(105 + i * 23.0, 220 - (i.isOdd ? 3 : 0)),
        9,
        const Color(0xFFC3934E),
      );
      _star(c, Offset(105 + i * 23.0, 220 - (i.isOdd ? 3 : 0)), 6, 3, 5, _gold);
    }
    _stars(c, _cream, 9);
  }

  void _crew(Canvas c) {
    _stars(c, _cream, 30);
    _circle(c, const Offset(207, 75), 61, const Color(0xFFC98873));
    c.save();
    c.clipPath(Path()..addOval(const Rect.fromLTWH(146, 14, 122, 122)));
    for (var i = 0; i < 6; i++) {
      _line(
        c,
        Offset(143, 26 + i * 19.0),
        Offset(277, 56 + i * 19.0),
        const Color(0xFFEAB580),
        7,
      );
    }
    c.restore();
    c.drawOval(
      const Rect.fromLTWH(124, 60, 166, 39),
      Paint()
        ..color = _cream.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    c.save();
    c.translate(93, 159);
    c.rotate(0.55);
    _polygon(c, [
      const Offset(-17, 34),
      const Offset(0, 89),
      const Offset(17, 34),
    ], const Color(0xFFE8A66B));
    _polygon(c, [
      const Offset(-9, 34),
      const Offset(0, 66),
      const Offset(9, 34),
    ], _cream);
    _polygon(c, [
      const Offset(-17, 18),
      const Offset(-31, 39),
      const Offset(-30, -1),
      const Offset(-13, -14),
    ], const Color(0xFFCD7566));
    _polygon(c, [
      const Offset(17, 18),
      const Offset(31, 39),
      const Offset(30, -1),
      const Offset(13, -14),
    ], const Color(0xFFCD7566));
    final rocket = Path()
      ..moveTo(-17, 34)
      ..lineTo(-17, -25)
      ..quadraticBezierTo(-15, -49, 0, -64)
      ..quadraticBezierTo(15, -49, 17, -25)
      ..lineTo(17, 34)
      ..close();
    c.drawPath(rocket, Paint()..color = _cream);
    _circle(c, const Offset(0, -17), 11, const Color(0xFF4C91A3));
    _circle(c, const Offset(0, -17), 7, const Color(0xFF315269));
    _rect(c, -17, 21, 34, 8, const Color(0xFFCD7566));
    c.restore();
    _circle(c, const Offset(236, 215), 17, const Color(0xFF72839C));
    _circle(c, const Offset(230, 209), 5, const Color(0xFF586985));
    _circle(c, const Offset(242, 221), 3, const Color(0xFF586985));
  }

  void _ticket(Canvas c) {
    _circle(c, const Offset(225, 40), 29, _gold);
    _mountain(c, -20, 164, 166, 129, const Color(0xFF87A8A1));
    _mountain(c, 117, 158, 207, 142, const Color(0xFF658B8D));
    _hill(c, 197, const Color(0xFF426F75));
    _rect(c, 0, 191, 300, 53, const Color(0xFFC5AA7A));
    for (var x = 27.0; x < 300; x += 54) {
      _rect(c, x, 209, 32, 47, const Color(0xFF426F75), radius: 16);
    }
    _line(c, const Offset(0, 189), const Offset(300, 189), _cream, 4);
    _rect(c, 23, 149, 73, 33, const Color(0xFFB66A44), radius: 3);
    for (final x in [32.0, 54.0, 76.0]) {
      _rect(c, x, 156, 14, 13, _cream, radius: 2);
    }
    _rect(c, 103, 149, 63, 33, const Color(0xFFB66A44), radius: 3);
    for (final x in [111.0, 133.0]) {
      _rect(c, x, 156, 17, 13, _cream, radius: 2);
    }
    _rect(c, 176, 133, 38, 50, const Color(0xFF203E4C), radius: 3);
    _rect(c, 182, 140, 24, 18, _gold, radius: 2);
    _rect(c, 211, 154, 52, 27, const Color(0xFF203E4C), radius: 9);
    _rect(c, 239, 134, 11, 29, const Color(0xFF203E4C));
    _rect(c, 235, 131, 19, 6, _gold, radius: 2);
    _polygon(c, [
      const Offset(259, 167),
      const Offset(279, 183),
      const Offset(258, 183),
    ], const Color(0xFF203E4C));
    for (final x in [37.0, 81.0, 116.0, 155.0, 187.0, 221.0, 253.0]) {
      _circle(c, Offset(x, 183), 8, const Color(0xFF203E4C));
      _circle(c, Offset(x, 183), 4, _gold);
    }
    _cloud(c, 230, 108, _cream.withValues(alpha: 0.8));
    _cloud(c, 195, 77, _cream.withValues(alpha: 0.55));
  }

  void _wingspan(Canvas c) {
    _circle(c, const Offset(217, 50), 31, const Color(0xFFF7D997));
    _hill(c, 204, const Color(0xFF9CB69D));
    _hill(c, 243, const Color(0xFF6F998A));
    final branch = Path()
      ..moveTo(14, 221)
      ..quadraticBezierTo(138, 187, 244, 216);
    c.drawPath(
      branch,
      Paint()
        ..color = const Color(0xFF866B4D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    for (var i = 0; i < 7; i++) {
      final x = 38 + i * 29.0;
      _line(c, Offset(x, 213), Offset(x + 7, 182), const Color(0xFF866B4D), 2);
      _polygon(c, [
        Offset(x + 5, 190),
        Offset(x - 12, 178),
        Offset(x - 14, 191),
        Offset(x + 4, 202),
      ], const Color(0xFF789783));
      _polygon(c, [
        Offset(x + 7, 190),
        Offset(x + 20, 174),
        Offset(x + 24, 188),
        Offset(x + 7, 200),
      ], const Color(0xFF9BA96C));
    }
    _bird(c, const Offset(128, 81), 71, const Color(0xFF436E7C));
    _bird(c, const Offset(128, 82), 43, const Color(0xFF89ADB0));
    _bird(c, const Offset(225, 137), 30, const Color(0xFFA56F49));
    _bird(c, const Offset(56, 139), 24, const Color(0xFF6C8F83));
    // A perched songbird, with a warm breast and a small pointed beak.
    c.drawOval(
      const Rect.fromLTWH(119, 153, 47, 36),
      Paint()..color = const Color(0xFF537C83),
    );
    _circle(c, const Offset(156, 151), 13, const Color(0xFF537C83));
    _circle(c, const Offset(150, 170), 13, const Color(0xFFD29B65));
    _polygon(c, [
      const Offset(121, 169),
      const Offset(94, 179),
      const Offset(122, 186),
    ], const Color(0xFF537C83));
    _polygon(c, [
      const Offset(167, 150),
      const Offset(179, 153),
      const Offset(166, 157),
    ], const Color(0xFFB38A4E));
    _circle(c, const Offset(160, 149), 2, const Color(0xFF263F48));
    _line(
      c,
      const Offset(139, 186),
      const Offset(139, 204),
      const Color(0xFF866B4D),
      2,
    );
    _line(
      c,
      const Offset(148, 186),
      const Offset(148, 205),
      const Color(0xFF866B4D),
      2,
    );
  }

  void _wonders(Canvas c) {
    _circle(c, const Offset(212, 57), 47, const Color(0xFFE6B85C));
    _mountain(c, 2, 209, 182, 111, const Color(0xFFA58857));
    _mountain(c, 117, 210, 189, 124, const Color(0xFF806E4B));
    _rect(c, 38, 200, 227, 15, const Color(0xFFE8CEA0));
    _rect(c, 48, 187, 207, 12, const Color(0xFFD2AF74));
    for (var i = 0; i < 6; i++) {
      final x = 62 + i * 33.0;
      _rect(c, x, 95, 16, 93, const Color(0xFFE8CEA0));
      _rect(c, x - 5, 91, 26, 9, const Color(0xFFF3DDB7));
      _rect(c, x - 4, 180, 24, 8, const Color(0xFFF3DDB7));
      _line(
        c,
        Offset(x + 6, 102),
        Offset(x + 6, 178),
        const Color(0xFFBFA06A),
        2,
      );
    }
    _polygon(c, [
      const Offset(40, 91),
      const Offset(151, 34),
      const Offset(262, 91),
    ], const Color(0xFFF1DAB0));
    _polygon(c, [
      const Offset(67, 84),
      const Offset(151, 44),
      const Offset(235, 84),
    ], const Color(0xFFBD985F));
    _star(c, const Offset(151, 66), 13, 6, 7, _cream);
    for (var i = 0; i < 7; i++) {
      _star(c, Offset(55 + i * 32.0, 231), 6, 3, 5, _gold);
    }
  }

  /// A neutral scene for the user's own games: three meeples under a
  /// starry sky.
  void _meeples(Canvas c, _CoverPalette p) {
    _stars(c, p.accent, 9);
    _rect(c, 12, 206, 276, 32, p.background.withValues(alpha: 0.55));
    _meeple(c, 88, 210, 82, p.glow);
    _meeple(c, 212, 210, 82, p.accent);
    _meeple(c, 150, 214, 112, p.ink);
  }

  /// A meeple [size] tall, standing with its feet centred on ([x], [y]).
  void _meeple(Canvas c, double x, double y, double size, Color color) {
    const outline = [
      (-0.34, 0.0),
      (-0.10, 0.0),
      (0.0, -0.20),
      (0.10, 0.0),
      (0.34, 0.0),
      (0.16, -0.42),
      (0.44, -0.50),
      (0.44, -0.62),
      (0.14, -0.68),
      (-0.14, -0.68),
      (-0.44, -0.62),
      (-0.44, -0.50),
      (-0.16, -0.42),
    ];
    _polygon(c, [
      for (final (dx, dy) in outline) Offset(x + dx * size, y + dy * size),
    ], color);
    _circle(c, Offset(x, y - 0.84 * size), 0.17 * size, color);
  }

  void _gem(Canvas c, Offset center, double radius, Color color) {
    final points = List.generate(6, (i) {
      final a = math.pi / 3 * i - math.pi / 2;
      return center + Offset(math.cos(a) * radius, math.sin(a) * radius);
    });
    _polygon(c, points, color);
    for (var i = 0; i < 6; i++) {
      _polygon(
        c,
        [points[i], points[(i + 1) % 6], center],
        i.isEven
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.black.withValues(alpha: 0.13),
      );
    }
    _regularPolygon(c, center, radius * 0.49, 6, color.withValues(alpha: 0.75));
    _star(
      c,
      center.translate(-radius * 0.35, -radius * 0.35),
      radius * 0.2,
      radius * 0.05,
      4,
      _cream,
    );
  }

  void _crown(Canvas c, Offset p, double r, Color color) {
    _polygon(c, [
      p.translate(-r, -r * 0.6),
      p.translate(-r * 0.5, 0),
      p.translate(0, -r),
      p.translate(r * 0.5, 0),
      p.translate(r, -r * 0.6),
      p.translate(r * 0.75, r * 0.65),
      p.translate(-r * 0.75, r * 0.65),
    ], color);
    _line(
      c,
      p.translate(-r * 0.7, r * 0.4),
      p.translate(r * 0.7, r * 0.4),
      _cream.withValues(alpha: 0.7),
      2,
    );
  }

  void _bird(Canvas c, Offset p, double r, Color color) {
    final bird = Path()
      ..moveTo(p.dx - r, p.dy + r * 0.08)
      ..quadraticBezierTo(p.dx - r * 0.55, p.dy - r * 0.7, p.dx, p.dy)
      ..quadraticBezierTo(
        p.dx + r * 0.6,
        p.dy - r * 0.65,
        p.dx + r,
        p.dy - r * 0.1,
      )
      ..quadraticBezierTo(
        p.dx + r * 0.45,
        p.dy - r * 0.15,
        p.dx + r * 0.09,
        p.dy + r * 0.24,
      )
      ..lineTo(p.dx, p.dy + r * 0.36)
      ..lineTo(p.dx - r * 0.11, p.dy + r * 0.22)
      ..quadraticBezierTo(
        p.dx - r * 0.55,
        p.dy - r * 0.1,
        p.dx - r,
        p.dy + r * 0.08,
      )
      ..close();
    c.drawPath(bird, Paint()..color = color);
  }

  void _house(Canvas c, double x, double y, double w, Color color) {
    _rect(c, x, y + w * 0.4, w, w * 0.65, color);
    _polygon(c, [
      Offset(x - 3, y + w * 0.43),
      Offset(x + w / 2, y),
      Offset(x + w + 3, y + w * 0.43),
    ], _cream);
    _rect(
      c,
      x + w * 0.4,
      y + w * 0.65,
      w * 0.2,
      w * 0.4,
      const Color(0xFF566A57),
    );
  }

  void _pine(Canvas c, double x, double base, double h, Color color) {
    _rect(c, x - 2, base - h * 0.5, 4, h * 0.5, color);
    for (var i = 0; i < 3; i++) {
      final y = base - h + i * h * 0.21;
      final w = h * (0.2 + i * 0.09);
      _polygon(c, [
        Offset(x, y),
        Offset(x - w, y + h * 0.5),
        Offset(x + w, y + h * 0.5),
      ], color);
    }
  }

  void _mountain(
    Canvas c,
    double x,
    double base,
    double w,
    double h,
    Color color,
  ) {
    _polygon(c, [
      Offset(x, base),
      Offset(x + w * 0.5, base - h),
      Offset(x + w, base),
    ], color);
    _polygon(c, [
      Offset(x + w * 0.37, base - h * 0.74),
      Offset(x + w * 0.5, base - h),
      Offset(x + w * 0.64, base - h * 0.72),
      Offset(x + w * 0.52, base - h * 0.8),
      Offset(x + w * 0.46, base - h * 0.74),
    ], _cream.withValues(alpha: 0.8));
  }

  void _hill(Canvas c, double y, Color color) {
    final path = Path()
      ..moveTo(0, y + 22)
      ..cubicTo(83, y - 56, 172, y + 50, 300, y - 9)
      ..lineTo(300, 245)
      ..lineTo(0, 245)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  void _cloud(Canvas c, double x, double y, Color color) {
    _circle(c, Offset(x - 17, y), 13, color);
    _circle(c, Offset(x, y - 7), 19, color);
    _circle(c, Offset(x + 20, y), 12, color);
    _rect(c, x - 17, y, 37, 11, color);
  }

  void _stars(Canvas c, Color color, int count) {
    for (var i = 0; i < count; i++) {
      final p = Offset(
        23 + (i * 71 % 254).toDouble(),
        8 + (i * 43 % 218).toDouble(),
      );
      if (i % 4 == 0) {
        _star(c, p, 5, 1.5, 4, color.withValues(alpha: 0.8));
      } else {
        _circle(c, p, i.isEven ? 1.5 : 1, color.withValues(alpha: 0.7));
      }
    }
  }

  void _rect(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    Color color, {
    double radius = 0,
  }) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      Paint()..color = color,
    );
  }

  void _circle(Canvas c, Offset p, double r, Color color) =>
      c.drawCircle(p, r, Paint()..color = color);

  void _line(Canvas c, Offset a, Offset b, Color color, double width) =>
      c.drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );

  void _polygon(Canvas c, List<Offset> points, Color color) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = color);
  }

  void _regularPolygon(
    Canvas c,
    Offset p,
    double r,
    int sides,
    Color color, {
    double rotation = -math.pi / 2,
  }) {
    _polygon(
      c,
      List.generate(sides, (i) {
        final a = rotation + i * 2 * math.pi / sides;
        return p + Offset(math.cos(a) * r, math.sin(a) * r);
      }),
      color,
    );
  }

  void _diamond(Canvas c, Offset p, double r, Color color) =>
      _regularPolygon(c, p, r, 4, color);

  void _star(
    Canvas c,
    Offset p,
    double r,
    double inner,
    int points,
    Color color,
  ) {
    _polygon(
      c,
      List.generate(points * 2, (i) {
        final a = -math.pi / 2 + i * math.pi / points;
        final radius = i.isEven ? r : inner;
        return p + Offset(math.cos(a) * radius, math.sin(a) * radius);
      }),
      color,
    );
  }

  void _text(
    Canvas c,
    String text,
    double x,
    double y,
    double width,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
    double spacing = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontFamily: 'Roboto',
          fontSize: size,
          fontWeight: weight,
          letterSpacing: spacing,
          height: 1.04,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: width);
    painter.paint(c, Offset(x + (width - painter.width) / 2, y));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_GameCoverPainter oldDelegate) => oldDelegate.game != game;
}
