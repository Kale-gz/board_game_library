import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/shared_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/icon_fact.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/play_recorded_details.dart';

/// Shows a play a friend shared before anything is saved, and asks which
/// player is the user. Closes with the saved play.
class ImportPlayPage extends StatefulWidget {
  const ImportPlayPage({super.key, required this.store, required this.shared});

  final CollectionStore store;
  final SharedPlay shared;

  @override
  State<ImportPlayPage> createState() => _ImportPlayPageState();
}

class _ImportPlayPageState extends State<ImportPlayPage> {
  /// The user among the players: preselected by their profile name.
  late int? _you = _findYou();
  bool _saving = false;

  int? _findYou() {
    final you = widget.store.profileName.trim().toLowerCase();
    if (you.isEmpty) return null;
    final participants = widget.shared.play.participants;
    // Whoever the user was in an earlier import of this play comes first.
    final earlier = widget.store.importedPlay(widget.shared)?.participants;
    for (final players in [?earlier, participants]) {
      final index = players.indexWhere(
        (player) => player.name.trim().toLowerCase() == you,
      );
      if (index != -1 && index < participants.length) return index;
    }
    return null;
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final play = await widget.store.importSharedPlay(widget.shared, you: _you);
    if (!mounted) return;
    if (play == null) {
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      return;
    }
    Navigator.of(context).pop(play);
    messenger.showSnackBar(SnackBar(content: Text(l10n.playImported)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final store = widget.store;
    final shared = widget.shared;
    final play = shared.play;
    final here = store.sharedGame(shared);
    final game = here ?? shared.customGame;
    final again = store.importedPlay(shared) != null;
    final named = [
      for (final (index, player) in play.participants.indexed)
        if (player.name.isNotEmpty) (index: index, name: player.name),
    ];
    final duration = play.durationMinutes;
    final playerCount = play.playerCount;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playImportTitle)),
      body: PageContent(
        children: [
          if (game == null)
            Text(l10n.playImportUnknownGame)
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 84, height: 118, child: GameCover(game: game)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(game.title, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatFullDate(play.date),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (here == null) ...[
                        const SizedBox(height: 8),
                        Text(l10n.playImportNewGame),
                      ] else if (here.id != play.gameId) ...[
                        const SizedBox(height: 8),
                        Text(l10n.playImportYourGame),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 20,
              runSpacing: 12,
              children: [
                if (play.nobodyWon)
                  IconFact(icon: Icons.flag_outlined, text: l10n.playNobodyWon),
                if (playerCount != null)
                  IconFact(
                    icon: Icons.people_outline,
                    text: l10n.detailPlayerCount(playerCount),
                  ),
                if (duration != null)
                  IconFact(
                    icon: Icons.schedule,
                    text: l10n.detailMinutes(duration),
                  ),
              ],
            ),
            PlayRecordedDetails(
              play: play,
              photoStorage: store.photoStorage,
              padding: const EdgeInsets.only(top: 20),
            ),
            if (named.isNotEmpty) ...[
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  l10n.playImportWhoAreYou,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                store.profileName.trim().isEmpty
                    ? l10n.playImportNoProfile
                    : l10n.playImportWhoHint,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (:index, :name) in named)
                    ChoiceChip(
                      label: Text(name),
                      selected: _you == index,
                      onSelected: _saving
                          ? null
                          : (selected) =>
                                setState(() => _you = selected ? index : null),
                    ),
                  ChoiceChip(
                    label: Text(l10n.playImportNotMe),
                    selected: _you == null,
                    onSelected: _saving
                        ? null
                        : (_) => setState(() => _you = null),
                  ),
                ],
              ),
            ],
            if (again) ...[
              const SizedBox(height: 20),
              Text(l10n.playImportAgain, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _import,
              icon: const Icon(Icons.download_done),
              label: Text(l10n.playImportAdd),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens [ImportPlayPage] for [shared]; completes with the saved play.
Future<GamePlay?> showImportPlay(
  BuildContext context, {
  required CollectionStore store,
  required SharedPlay shared,
}) {
  return Navigator.of(context).push<GamePlay>(
    MaterialPageRoute(
      settings: const RouteSettings(name: 'import_play'),
      builder: (context) => ImportPlayPage(store: store, shared: shared),
    ),
  );
}
