import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/pages/game_detail_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/icon_fact.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/play_actions.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_recorded_details.dart';

/// Everything recorded about one play, with its edit, share and delete
/// actions. A play of a game that is no longer in the catalogue can only be
/// deleted.
class PlayDetailPage extends StatefulWidget {
  const PlayDetailPage({super.key, required this.play, required this.store});

  /// The play as it was when the page opened.
  final GamePlay play;
  final CollectionStore store;

  @override
  State<PlayDetailPage> createState() => _PlayDetailPageState();
}

class _PlayDetailPageState extends State<PlayDetailPage> {
  /// The latest saved version of the play.
  late GamePlay _play = widget.play;

  /// Whether the play is no longer saved, e.g. deleted from the game page.
  bool _gone = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_storeChanged);
  }

  @override
  void dispose() {
    widget.store.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    final id = widget.play.id;
    final saved = widget.store.plays.where((play) => play.id == id).firstOrNull;
    setState(() {
      // Undo can bring the play back, so it may reappear later.
      _gone = saved == null;
      if (saved != null) _play = saved;
    });
  }

  Future<void> _delete() async {
    if (_deleting) return;
    final route = ModalRoute.of(context);
    setState(() => _deleting = true);
    final deleted = await deletePlayWithUndo(
      context,
      play: _play,
      store: widget.store,
    );
    if (!mounted) return;
    // A back gesture may already have closed this page; popping again would
    // close the screen below it.
    if (deleted && (route?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    } else {
      setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = widget.store;
    final game = store.gameById(widget.play.gameId);
    final play = _play;
    // While this page deletes the play it keeps showing it as it closes.
    final showDeleted = _gone && !_deleting;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.playDetailTitle),
        actions: [
          if (!showDeleted) ...[
            if (game != null) ...[
              // The image or a link a friend can import.
              Builder(
                builder: (button) => PopupMenuButton<bool>(
                  tooltip: l10n.playShare,
                  enabled: !_deleting,
                  icon: const Icon(Icons.share_outlined),
                  onSelected: (asLink) => asLink
                      ? sharePlayLink(
                          context,
                          game: game,
                          play: play,
                          origin: shareOriginOf(button),
                        )
                      : sharePlay(
                          context,
                          game: game,
                          play: play,
                          store: store,
                        ),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: false,
                      child: Text(l10n.playShareImage),
                    ),
                    PopupMenuItem(
                      value: true,
                      child: Text(l10n.playShareLink),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.playEdit,
                onPressed: _deleting
                    ? null
                    : () => editPlay(
                        context,
                        game: game,
                        play: play,
                        store: store,
                      ),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
            IconButton(
              tooltip: l10n.playDelete,
              onPressed: _deleting ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: showDeleted
            ? PageContent(
                children: [_DeletedNotice(text: l10n.playDeletedNotice)],
              )
            : PageContent(
                children: [
                  _Header(game: game, play: play, store: store),
                  ..._details(context, l10n, play),
                  PlayRecordedDetails(
                    play: play,
                    photoStorage: store.photoStorage,
                    padding: const EdgeInsets.only(top: 24),
                  ),
                ],
              ),
      ),
    );
  }

  List<Widget> _details(
    BuildContext context,
    AppLocalizations l10n,
    GamePlay play,
  ) {
    final playerCount = play.playerCount;
    final duration = play.durationMinutes;
    final result = playResultLabel(l10n, play);
    final facts = [
      if (result != null) IconFact(icon: Icons.flag_outlined, text: result),
      if (playerCount != null)
        IconFact(
          icon: Icons.people_outline,
          text: l10n.detailPlayerCount(playerCount),
        ),
      if (duration != null)
        IconFact(icon: Icons.schedule, text: l10n.detailMinutes(duration)),
    ];
    return [
      if (facts.isNotEmpty) ...[
        const SizedBox(height: 20),
        Wrap(spacing: 20, runSpacing: 12, children: facts),
      ],
      if (play.notes.trim().isNotEmpty) ...[
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(
            l10n.playNotes,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: 6),
        Text(play.notes),
      ],
    ];
  }
}

class _DeletedNotice extends StatelessWidget {
  const _DeletedNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          children: [
            Icon(Icons.delete_outline, color: colors.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.game, required this.play, required this.store});

  final BoardGame? game;
  final GamePlay play;
  final CollectionStore store;

  void _openGame(BuildContext context, BoardGame game) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'game_detail'),
        builder: (context) => GameDetailPage(game: game, store: store),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final game = this.game;
    final date = MaterialLocalizations.of(context).formatFullDate(play.date);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (game != null) ...[
          SizedBox(width: 84, height: 118, child: GameCover(game: game)),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                game?.title ?? l10n.unavailableGame,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                date,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (game != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _openGame(context, game),
                  icon: const Icon(Icons.casino_outlined),
                  label: Text(l10n.playOpenGame),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
