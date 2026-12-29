import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/game_search.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/icon_fact.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_menu_button.dart';
import 'package:my_boardgame_app/widgets/stat_grid.dart';

/// The journal of every play: a summary of this month, a search by game or
/// player, and compact cards grouped by month. A card opens the play, where
/// every player and photo is shown.
class PlayLogPage extends StatefulWidget {
  const PlayLogPage({
    super.key,
    required this.store,
    required this.onBrowse,
    required this.onPlay,
  });

  final CollectionStore store;
  final VoidCallback onBrowse;

  /// Opens the page of a play.
  final ValueChanged<GamePlay> onPlay;

  @override
  State<PlayLogPage> createState() => _PlayLogPageState();
}

class _PlayLogPageState extends State<PlayLogPage> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Whether [play] is of a game, or has a player, called like the search.
  bool _matches(GamePlay play, String query) {
    final game = widget.store.gameById(play.gameId);
    if (game != null && gameMatchesSearch(game, query)) return true;
    final wanted = query.trim().toLowerCase();
    return play.participants.any(
      (player) => player.name.toLowerCase().contains(wanted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final store = widget.store;
    final plays = store.plays;
    final query = _query.trim();
    final found = [
      for (final play in plays)
        if (query.isEmpty || _matches(play, query)) play,
    ];
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.playLogTitle, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.playCount(plays.length),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        if (plays.isEmpty)
          _EmptyJournal(onBrowse: widget.onBrowse)
        else ...[
          _ThisMonth(store: store),
          const SizedBox(height: 16),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              labelText: l10n.playLogSearch,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: l10n.clearSearch,
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: colors.surfaceContainerLow,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
            ),
          ),
          if (found.isEmpty) ...[
            const SizedBox(height: 20),
            Text(
              l10n.playLogNoMatches,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          for (final (month, monthPlays) in _byMonth(found)) ...[
            _MonthHeading(month: month, plays: monthPlays.length),
            for (final play in monthPlays)
              Padding(
                key: ValueKey(play.id),
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: _PlayLogTile(
                    play: play,
                    game: store.gameById(play.gameId),
                    store: store,
                    onTap: () => widget.onPlay(play),
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }
}

/// [plays] (newest first) in groups by calendar month, newest month first.
List<(DateTime, List<GamePlay>)> _byMonth(List<GamePlay> plays) {
  final groups = <(DateTime, List<GamePlay>)>[];
  for (final play in plays) {
    final month = DateTime(play.date.year, play.date.month);
    if (groups.isEmpty || groups.last.$1 != month) groups.add((month, []));
    groups.last.$2.add(play);
  }
  return groups;
}

class _EmptyJournal extends StatelessWidget {
  const _EmptyJournal({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.event_note_rounded, size: 36, color: colors.primary),
            const SizedBox(height: 12),
            Text(
              l10n.emptyLog,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.emptyLogBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onBrowse,
              child: Text(l10n.browseCatalogue),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plays, time played and the most played game in the current month.
class _ThisMonth extends StatelessWidget {
  const _ThisMonth({required this.store});

  final CollectionStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final plays = [
      for (final play in store.plays)
        if (play.date.year == now.year && play.date.month == now.month) play,
    ];
    final minutes = plays.fold<int>(
      0,
      (total, play) => total + (play.durationMinutes ?? 0),
    );
    // Plays are newest first, so ties go to the game played most recently.
    final counts = <String, int>{};
    for (final play in plays) {
      counts.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
    }
    MapEntry<String, int>? top;
    for (final entry in counts.entries) {
      if (top == null || entry.value > top.value) top = entry;
    }
    final topGame = top == null ? null : store.gameById(top.key);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.playLogThisMonth,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 10),
            if (plays.isEmpty)
              Text(l10n.playLogNoneThisMonth)
            else
              Wrap(
                spacing: 20,
                runSpacing: 10,
                children: [
                  IconFact(
                    icon: Icons.event_note_outlined,
                    text: l10n.shelfPlays(plays.length),
                  ),
                  if (minutes > 0)
                    IconFact(
                      icon: Icons.schedule,
                      text: formatPlayTime(l10n, minutes),
                    ),
                  if (topGame != null)
                    IconFact(
                      icon: Icons.casino_outlined,
                      text: l10n.playLogTopGame(topGame.title),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthHeading extends StatelessWidget {
  const _MonthHeading({required this.month, required this.plays});

  final DateTime month;
  final int plays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                toBeginningOfSentenceCase(
                  DateFormat.yMMMM(locale).format(month),
                  locale,
                ),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          Text(
            l10n.shelfPlays(plays),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A play in a line or two: the game, date and players, who won, and the
/// first photo.
class _PlayLogTile extends StatelessWidget {
  const _PlayLogTile({
    required this.play,
    required this.game,
    required this.store,
    required this.onTap,
  });

  final GamePlay play;
  final BoardGame? game;
  final CollectionStore store;
  final VoidCallback onTap;

  /// "Won by Ada, Bruno", "Nobody won", or a result saved before winners.
  String? _result(AppLocalizations l10n) {
    if (!play.hasWinners) return playResultLabel(l10n, play);
    final winners = [
      for (final (:index, :player) in play.leaderboard)
        if (player.won)
          player.name.isEmpty ? l10n.playPlayerNumber(index + 1) : player.name,
    ];
    return l10n.playWonBy(winners.join(', '));
  }

  @override
  Widget build(BuildContext context) {
    final game = this.game;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final date = MaterialLocalizations.of(context).formatMediumDate(play.date);
    final playerCount = play.playerCount;
    final result = _result(l10n);
    final photoId = play.photoIds.firstOrNull;
    // The whole card opens the play; the menu keeps its own tap.
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 4, 12),
        child: Row(
          children: [
            if (game == null)
              const SizedBox.square(
                dimension: 44,
                child: Icon(Icons.casino_outlined),
              )
            else
              SizedBox.square(
                dimension: 44,
                child: ExcludeSemantics(child: GameCover(game: game)),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    game?.title ?? l10n.unavailableGame,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    playerCount == null
                        ? date
                        : '$date · ${l10n.detailPlayerCount(playerCount)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (result != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (play.hasWinners) ...[
                          Icon(
                            Icons.emoji_events,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            result,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (photoId != null) ...[
              const SizedBox(width: 8),
              _PhotoThumbnail(storage: store.photoStorage, id: photoId),
            ],
            PlayMenuButton(play: play, game: game, store: store),
          ],
        ),
      ),
    );
  }
}

/// The first photo of a play, small; nothing shows if it cannot be read.
class _PhotoThumbnail extends StatefulWidget {
  const _PhotoThumbnail({required this.storage, required this.id});

  final PlayPhotoStorage storage;
  final String id;

  @override
  State<_PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<_PhotoThumbnail> {
  late Future<Uint8List?> _bytes = _read();

  Future<Uint8List?> _read() async {
    try {
      return await widget.storage.read(widget.id);
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(_PhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FutureBuilder<Uint8List?>(
          future: _bytes,
          builder: (context, snapshot) {
            final bytes = snapshot.data;
            if (bytes == null) return const SizedBox.shrink();
            return ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: pixels,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            );
          },
        ),
      ),
    );
  }
}
