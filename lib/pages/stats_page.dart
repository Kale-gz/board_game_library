import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/models/player_stats.dart';
import 'package:my_boardgame_app/pages/game_stats_page.dart';
import 'package:my_boardgame_app/pages/player_page.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/player_group_dialog.dart';
import 'package:my_boardgame_app/widgets/profile_avatar.dart';
import 'package:my_boardgame_app/widgets/text_entry_dialog.dart';

enum _StatsView { games, players }

/// The games the user has played, most recently played first, or the people
/// they play with. Tapping one opens its stats.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.store});

  final CollectionStore store;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  // The chosen list lasts for the session; it is not saved.
  var _view = _StatsView.games;

  void _push(String name, WidgetBuilder builder) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name),
        builder: builder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final games = _view == _StatsView.games;
    return PageContent(
      children: [
        Semantics(
          header: true,
          child: Text(l10n.stats, style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 10),
        Text(
          games ? l10n.statsIntro : l10n.playersIntro,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<_StatsView>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: _StatsView.games,
              icon: const Icon(Icons.casino_outlined),
              label: Text(l10n.statsGames),
            ),
            ButtonSegment(
              value: _StatsView.players,
              icon: const Icon(Icons.people_outline),
              label: Text(l10n.statsPlayers),
            ),
          ],
          selected: {_view},
          onSelectionChanged: (selection) =>
              setState(() => _view = selection.first),
        ),
        const SizedBox(height: 20),
        if (games) ..._games(l10n, colors) else ..._players(l10n, colors),
      ],
    );
  }

  /// Saves someone who has not played yet, so the match form offers them.
  Future<void> _addPerson() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final store = widget.store;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TextEntryDialog(
        title: l10n.playersAddPerson,
        initial: '',
        hint: l10n.playersPersonName,
        capitalization: TextCapitalization.words,
      ),
    );
    if (name == null || name.isEmpty) return;
    final key = name.toLowerCase();
    final known = [
      store.profileName,
      ...store.people,
    ].any((person) => person.trim().toLowerCase() == key);
    if (known) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.playersPersonExists(name))),
      );
      return;
    }
    if (!await store.addContact(name) && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
  }

  Future<void> _removePerson(String name) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await widget.store.removeContact(name) && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
  }

  Future<void> _editGroup([PlayerGroup? group]) {
    return showDialog<PlayerGroup>(
      context: context,
      builder: (context) =>
          PlayerGroupDialog(store: widget.store, group: group),
    );
  }

  List<Widget> _players(AppLocalizations l10n, ColorScheme colors) {
    final store = widget.store;
    final players = PlayerStats.all(store.plays, store.profileName);
    final unplayed = store.unplayedContacts;
    final groups = store.groups;
    final hasName = store.profileName.trim().isNotEmpty;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _addPerson,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: Text(l10n.playersAddPerson),
          ),
          OutlinedButton.icon(
            onPressed: _editGroup,
            icon: const Icon(Icons.group_add_outlined),
            label: Text(l10n.playersNewGroup),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (players.isEmpty && unplayed.isEmpty && groups.isEmpty)
        _EmptyCard(
          icon: Icons.people_outline,
          text: l10n.playersEmpty,
          color: colors.primary,
        )
      else ...[
        if (groups.isNotEmpty) ...[
          _ListHeading(l10n.playersGroups),
          for (final group in groups)
            Padding(
              key: ValueKey(group.id),
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => _editGroup(group),
                  leading: const CircleAvatar(
                    child: Icon(Icons.groups_outlined),
                  ),
                  title: Text(group.name),
                  subtitle: Text(group.members.join(', ')),
                  trailing: const Icon(Icons.edit_outlined),
                ),
              ),
            ),
          if (players.isNotEmpty || unplayed.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ListHeading(l10n.playersPeople),
          ],
        ],
        for (final player in players)
          Padding(
            key: ValueKey(player.key),
            padding: const EdgeInsets.only(bottom: 8),
            child: _PlayerTile(
              player: player,
              showRecord: hasName,
              onTap: () => _push(
                'player',
                (context) => PlayerPage(store: store, name: player.name),
              ),
            ),
          ),
        for (final name in unplayed)
          Padding(
            key: ValueKey('contact-$name'),
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                // The title names the person for screen readers.
                leading: ExcludeSemantics(
                  child: CircleAvatar(child: Text(profileInitials(name))),
                ),
                title: Text(name),
                subtitle: Text(l10n.playersNoPlaysYet),
                trailing: IconButton(
                  onPressed: () => _removePerson(name),
                  tooltip: l10n.playersDeletePerson(name),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> _games(AppLocalizations l10n, ColorScheme colors) {
    final store = widget.store;
    // Plays are newest first, so each game's first play is its latest.
    final latest = <String, GamePlay>{};
    final counts = <String, int>{};
    for (final play in store.plays) {
      latest.putIfAbsent(play.gameId, () => play);
      counts.update(play.gameId, (count) => count + 1, ifAbsent: () => 1);
    }
    final games = [for (final id in latest.keys) ?store.gameById(id)];
    if (games.isEmpty) {
      return [
        _EmptyCard(
          icon: Icons.insights_rounded,
          text: l10n.statsEmpty,
          color: colors.primary,
        ),
      ];
    }
    return [
      for (final game in games)
        Padding(
          key: ValueKey(game.id),
          padding: const EdgeInsets.only(bottom: 8),
          child: _PlayedGameTile(
            game: game,
            plays: counts[game.id]!,
            lastPlayed: latest[game.id]!.date,
            onTap: () => _push(
              'game_stats',
              (context) => GameStatsPage(game: game, store: store),
            ),
          ),
        ),
    ];
  }
}

class _ListHeading extends StatelessWidget {
  const _ListHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 36, color: color),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// A person the user plays with, with their head-to-head record once the
/// user's name is known.
class _PlayerTile extends StatelessWidget {
  const _PlayerTile({
    required this.player,
    required this.showRecord,
    required this.onTap,
  });

  final PlayerStats player;
  final bool showRecord;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.yMMMd(locale).format(player.lastPlayed);
    final wins = player.winsAgainst;
    final losses = player.lossesAgainst;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        // The title names the player for screen readers.
        leading: ExcludeSemantics(
          child: CircleAvatar(child: Text(profileInitials(player.name))),
        ),
        title: Text(player.name),
        subtitle: Text(
          '${l10n.shelfPlays(player.plays.length)} · '
          '${l10n.shelfLastPlayed(date)}',
        ),
        trailing: showRecord && wins + losses > 0
            ? Text(
                '$wins–$losses',
                semanticsLabel: l10n.playerRecordSemantics(wins, losses),
                style: Theme.of(context).textTheme.titleMedium,
              )
            : const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _PlayedGameTile extends StatelessWidget {
  const _PlayedGameTile({
    required this.game,
    required this.plays,
    required this.lastPlayed,
    required this.onTap,
  });

  final BoardGame game;
  final int plays;
  final DateTime lastPlayed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.yMMMd(locale).format(lastPlayed);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        // The title names the game for screen readers.
        leading: SizedBox.square(
          dimension: 44,
          child: ExcludeSemantics(child: GameCover(game: game)),
        ),
        title: Text(game.title),
        subtitle: Text(
          '${l10n.shelfPlays(plays)} · ${l10n.shelfLastPlayed(date)}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
