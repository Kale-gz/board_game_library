import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/custom_game_dialog.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';
import 'package:my_boardgame_app/widgets/icon_fact.dart';
import 'package:my_boardgame_app/widgets/play_dialog.dart';
import 'package:my_boardgame_app/widgets/play_menu_button.dart';
import 'package:my_boardgame_app/widgets/play_recorded_details.dart';
import 'package:my_boardgame_app/widgets/stat_grid.dart';
import 'package:my_boardgame_app/widgets/storage_error_text.dart';

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({super.key, required this.game, required this.store});

  final BoardGame game;
  final CollectionStore store;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  bool _saving = false;

  /// The game as last saved: the user's own games can be edited.
  BoardGame get _game => widget.store.gameById(widget.game.id) ?? widget.game;

  Future<void> _edit() async {
    await showCustomGameDialog(context, store: widget.store, game: _game);
  }

  /// Asks first, since the game's plays and photos go with it.
  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final game = _game;
    final plays = widget.store.playsFor(game.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.customGameDeleteQuestion(game.title)),
        content: Text(l10n.customGameDeleteBody(plays)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.playDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    final deleted = await widget.store.deleteCustomGame(game.id);
    if (!mounted) return;
    if (!deleted) {
      setState(() => _saving = false);
      _showStorageError();
      return;
    }
    // Something may have opened on top meanwhile; close this page, not that.
    if (route != null && route.isCurrent) {
      navigator.pop();
    } else if (route != null && route.isActive) {
      navigator.removeRoute(route);
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.customGameDeleted(game.title))),
    );
  }

  Future<void> _toggleOwned() async {
    setState(() => _saving = true);
    final saved = await widget.store.toggleOwned(widget.game.id);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) _showStorageError();
  }

  void _showStorageError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).storageError)),
    );
  }

  Future<void> _logPlay() async {
    await showDialog<void>(
      context: context,
      builder: (context) => PlayDialog(game: _game, store: widget.store),
    );
  }

  Future<void> _editField({String? name}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _CustomFieldDialog(
        game: _game,
        store: widget.store,
        originalName: name,
      ),
    );
  }

  Future<void> _removeField(String name) async {
    setState(() => _saving = true);
    final fields = Map<String, String>.of(
      widget.store.fieldsFor(widget.game.id),
    )..remove(name);
    final saved = await widget.store.setFields(widget.game.id, fields);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) _showStorageError();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.detailTitle),
        actions: [
          if (widget.game.isCustom) ...[
            IconButton(
              onPressed: _saving ? null : _edit,
              tooltip: l10n.customGameEditTitle,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: _saving ? null : _delete,
              tooltip: l10n.customGameDelete,
              icon: const Icon(Icons.delete_outline),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.store,
          builder: (context, _) {
            final game = _game;
            final plays = widget.store.playsFor(game.id);
            final fields = widget.store.fieldsFor(game.id);
            final owned = widget.store.owns(game.id);
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    _GameSummary(game: game),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: _saving ? null : _logPlay,
                          icon: const Icon(Icons.add_circle_outline),
                          label: Text(l10n.detailLogPlay),
                        ),
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _toggleOwned,
                          icon: Icon(owned ? Icons.check_circle : Icons.add),
                          label: Text(
                            owned
                                ? l10n.detailRemoveFromShelf
                                : l10n.detailAddToShelf,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      owned ? l10n.detailOnShelf : l10n.detailNotOnShelf,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    _GameStatistics(
                      plays: plays,
                      profileName: widget.store.profileName,
                    ),
                    const SizedBox(height: 24),
                    _SectionHeading(
                      title: l10n.detailCustomFields,
                      action: TextButton.icon(
                        onPressed: _saving ? null : () => _editField(),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.detailAddField),
                      ),
                    ),
                    Text(
                      l10n.detailCustomFieldsHint,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    if (fields.isEmpty)
                      _EmptyState(
                        icon: Icons.label_outline,
                        text: l10n.detailNoFields,
                      )
                    else
                      ...fields.entries.map(
                        (field) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        field.key,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(field.value),
                                    ],
                                  ),
                                ),
                                Column(
                                  children: [
                                    IconButton(
                                      tooltip: l10n.detailEditField(field.key),
                                      onPressed: _saving
                                          ? null
                                          : () => _editField(name: field.key),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: l10n.detailRemoveField(
                                        field.key,
                                      ),
                                      onPressed: _saving
                                          ? null
                                          : () => _removeField(field.key),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    _SectionHeading(title: l10n.detailPlayHistory),
                    const SizedBox(height: 8),
                    if (plays.isEmpty)
                      _EmptyState(
                        icon: Icons.casino_outlined,
                        text: l10n.detailNoPlays,
                      )
                    else
                      ...plays.map(
                        (play) => _PlayHistoryCard(
                          key: ValueKey(play.id),
                          play: play,
                          game: game,
                          store: widget.store,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GameSummary extends StatelessWidget {
  const _GameSummary({required this.game});

  final BoardGame game;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final description = Localizations.localeOf(context).languageCode == 'it'
        ? game.descriptionIt
        : game.descriptionEn;
    final cover = SizedBox(
      width: 168,
      height: 220,
      child: GameCover(game: game),
    );
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(game.title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            if (game.year case final year?)
              IconFact(
                icon: Icons.calendar_today_outlined,
                text: l10n.detailPublished(year),
              ),
            IconFact(
              icon: Icons.people_outline,
              text: game.minPlayers == game.maxPlayers
                  ? l10n.detailPlayerCount(game.minPlayers)
                  : l10n.detailPlayerRange(game.minPlayers, game.maxPlayers),
            ),
            IconFact(
              icon: Icons.schedule,
              text: l10n.detailMinutes(game.playMinutes),
            ),
          ],
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(description, style: theme.textTheme.bodyLarge),
        ],
      ],
    );
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 600) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  cover,
                  const SizedBox(width: 24),
                  Expanded(child: facts),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: cover),
                const SizedBox(height: 20),
                facts,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      ?action,
    ],
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class _GameStatistics extends StatelessWidget {
  const _GameStatistics({required this.plays, required this.profileName});

  final List<GamePlay> plays;

  /// Finds the user among each play's players.
  final String profileName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final outcomes = [for (final play in plays) play.outcomeFor(profileName)];
    final wins = outcomes.where((outcome) => outcome == PlayOutcome.win).length;
    final recorded = outcomes
        .where((outcome) => outcome != PlayOutcome.unrecorded)
        .length;
    final minutes = plays.fold<int>(
      0,
      (total, play) => total + (play.durationMinutes ?? 0),
    );
    final values = [
      (label: l10n.detailTotalPlays, value: '${plays.length}'),
      (label: l10n.detailWins, value: '$wins'),
      (
        label: l10n.detailWinRate,
        value: recorded == 0
            ? l10n.detailNoRecordedOutcome
            : l10n.detailPercent((wins * 100 / recorded).round()),
      ),
      (label: l10n.detailRecordedTime, value: formatPlayTime(l10n, minutes)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(title: l10n.detailStatistics),
        const SizedBox(height: 12),
        StatGrid(values: values),
        const SizedBox(height: 8),
        Text(
          l10n.detailStatisticsHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _PlayHistoryCard extends StatelessWidget {
  const _PlayHistoryCard({
    super.key,
    required this.play,
    required this.game,
    required this.store,
  });

  final GamePlay play;
  final BoardGame game;
  final CollectionStore store;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = MaterialLocalizations.of(context).formatFullDate(play.date);
    final result = playResultLabel(l10n, play);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    date,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                PlayMenuButton(play: play, game: game, store: store),
              ],
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                if (result != null)
                  IconFact(icon: Icons.flag_outlined, text: result),
                if (play.playerCount != null)
                  IconFact(
                    icon: Icons.people_outline,
                    text: l10n.detailPlayerCount(play.playerCount!),
                  ),
                if (play.durationMinutes != null)
                  IconFact(
                    icon: Icons.schedule,
                    text: l10n.detailMinutes(play.durationMinutes!),
                  ),
              ],
            ),
            if (play.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(play.notes),
            ],
            PlayRecordedDetails(
              play: play,
              photoStorage: store.photoStorage,
              padding: const EdgeInsets.only(top: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomFieldDialog extends StatefulWidget {
  const _CustomFieldDialog({
    required this.game,
    required this.store,
    this.originalName,
  });

  final BoardGame game;
  final CollectionStore store;
  final String? originalName;

  @override
  State<_CustomFieldDialog> createState() => _CustomFieldDialogState();
}

class _CustomFieldDialogState extends State<_CustomFieldDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _value;
  bool _saving = false;
  bool _storageError = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.originalName ?? '');
    _value = TextEditingController(
      text: widget.store.fieldsFor(widget.game.id)[widget.originalName] ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final saved = await widget.store.saveField(
      widget.game.id,
      originalName: widget.originalName,
      name: _name.text.trim(),
      value: _value.text.trim(),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _storageError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(
          widget.originalName == null
              ? l10n.detailAddField
              : l10n.detailEditFieldTitle,
        ),
        content: SizedBox(
          width: 440,
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  autofocus: true,
                  decoration: InputDecoration(labelText: l10n.detailFieldName),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    final name = value?.trim() ?? '';
                    if (name.isEmpty) return l10n.detailFieldRequired;
                    if (name != widget.originalName &&
                        widget.store
                            .fieldsFor(widget.game.id)
                            .containsKey(name)) {
                      return l10n.detailFieldDuplicate;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _value,
                  enabled: !_saving,
                  decoration: InputDecoration(labelText: l10n.detailFieldValue),
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? l10n.detailFieldRequired
                      : null,
                ),
                if (_storageError) ...[
                  const SizedBox(height: 16),
                  const StorageErrorText(),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? l10n.detailSaving : l10n.save),
          ),
        ],
      ),
    );
  }
}
