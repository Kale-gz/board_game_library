import 'dart:convert';

import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';

/// A play passed to a friend as a link, `meepleshelf://play?d=…`, where `d`
/// is base64url JSON. It holds the game, date, duration and the players with
/// their scores and wins; notes and photos stay with the sender.
class SharedPlay {
  SharedPlay._(this.play, this.customGame);

  /// The play as the sender recorded it, under the sender's play ID so that
  /// importing it again updates it. Its game is [customGame], or a catalogue
  /// game.
  final GamePlay play;

  /// The sender's own game, when the play is of one.
  final BoardGame? customGame;

  static const scheme = 'meepleshelf';
  static const _host = 'play';
  static const _version = 1;
  static final _link = RegExp(
    '${RegExp.escape('$scheme://$_host?d=')}([A-Za-z0-9_-]+)',
  );
  static final _id = RegExp(r'^[A-Za-z0-9-]{1,64}$');
  static final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// The link that shares [play] of [game].
  static Uri link(GamePlay play, BoardGame game) {
    final json = {
      'v': _version,
      'i': play.id,
      'g': game.id,
      if (game.isCustom)
        'cg': {
          't': game.title,
          'n': game.minPlayers,
          'x': game.maxPlayers,
          'm': game.playMinutes,
          if (game.year != null) 'y': game.year,
        },
      'd': play.date.toIso8601String().substring(0, 10),
      if (play.durationMinutes != null) 'm': play.durationMinutes,
      if (play.playerCount != null) 'c': play.playerCount,
      if (play.participants.isNotEmpty)
        'p': [
          for (final player in play.participants)
            [player.name, player.score, if (player.won) 1],
        ],
      if (play.nobodyWon) 'w': 1,
    };
    final data = base64Url.encode(utf8.encode(jsonEncode(json)));
    return Uri(
      scheme: scheme,
      host: _host,
      queryParameters: {'d': data.replaceAll('=', '')},
    );
  }

  /// Finds a shared play in [text]: a whole pasted message, or the link the
  /// app was opened with. Throws a [FormatException] when there is none, or
  /// when it is damaged or comes from a newer version of the app.
  static SharedPlay parse(String text) {
    final match = _link.firstMatch(text);
    if (match == null) throw const FormatException('No play link');
    try {
      final bytes = base64Url.decode(base64Url.normalize(match.group(1)!));
      return _read(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
    } on FormatException {
      rethrow;
    } catch (error) {
      throw FormatException('Damaged play link: $error');
    }
  }

  /// Checks every value: the link comes from someone else.
  static SharedPlay _read(Map<String, dynamic> json) {
    final version = json['v'];
    if (version is! int || version < 1 || version > _version) {
      throw const FormatException('Unsupported play link version');
    }
    final id = _match(json['i'], _id);
    final gameId = _match(json['g'], _id);
    BoardGame? customGame;
    if (gameId.startsWith('custom-')) {
      final game = json['cg'] as Map<String, dynamic>;
      final minPlayers = _count(game['n'], 1, 99);
      customGame = BoardGame.custom(
        id: gameId,
        title: _text(game['t'], 100),
        minPlayers: minPlayers,
        maxPlayers: _count(game['x'], minPlayers, 99),
        playMinutes: _count(game['m'], 1, 10000),
        year: game['y'] == null ? null : _count(game['y'], 1, 9999),
      );
    }
    final day = DateTime.parse(_match(json['d'], _day));
    final players = json['p'] as List<dynamic>? ?? const [];
    if (players.length > 99) throw const FormatException('Too many players');
    final participants = [
      for (final player in players) _participant(player as List<dynamic>),
    ];
    final winners = participants.any((player) => player.won);
    return SharedPlay._(
      GamePlay(
        id: id,
        gameId: gameId,
        date: DateTime(day.year, day.month, day.day),
        playerCount: json['c'] == null
            ? null
            : _count(json['c'], participants.isEmpty ? 1 : players.length, 99),
        participants: participants,
        durationMinutes: json['m'] == null ? null : _count(json['m'], 1, 10000),
        // Winners and "nobody won" never go together.
        nobodyWon: json['w'] == 1 && !winners,
      ),
      customGame,
    );
  }

  static PlayParticipant _participant(List<dynamic> player) {
    if (player.length < 2 || player.length > 3) {
      throw const FormatException('Unexpected player');
    }
    final score = player[1];
    if (score != null && (score is! num || !score.isFinite)) {
      throw const FormatException('Unexpected score');
    }
    return PlayParticipant(
      name: _text(player[0], 60, allowEmpty: true),
      score: score as num?,
      won: player.length == 3 && player[2] == 1,
    );
  }

  static String _text(Object? value, int maxLength, {bool allowEmpty = false}) {
    if (value is! String) throw const FormatException('Expected text');
    final text = value.trim();
    if ((text.isEmpty && !allowEmpty) || text.length > maxLength) {
      throw const FormatException('Unexpected text');
    }
    return text;
  }

  static String _match(Object? value, RegExp pattern) {
    if (value is! String || !pattern.hasMatch(value)) {
      throw const FormatException('Unexpected value');
    }
    return value;
  }

  static int _count(Object? value, int min, int max) {
    if (value is! int || value < min || value > max) {
      throw const FormatException('Number out of range');
    }
    return value;
  }
}
