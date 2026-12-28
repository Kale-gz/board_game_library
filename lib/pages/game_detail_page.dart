import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/board_game.dart';
import 'package:my_boardgame_app/models/game_play.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({super.key, required this.game, required this.store});

  final BoardGame game;
  final CollectionStore store;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  bool _saving = false;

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
      builder: (context) =>
          _LogPlayDialog(game: widget.game, store: widget.store),
    );
  }

  Future<void> _editField({String? name}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _CustomFieldDialog(
        game: widget.game,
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
      appBar: AppBar(title: Text(l10n.detailTitle)),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.store,
          builder: (context, _) {
            final game = widget.game;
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
                          onPressed: _logPlay,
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
                    _GameStatistics(plays: plays),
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
                      ...plays.map((play) => _PlayHistoryCard(play: play)),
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
            _Fact(
              icon: Icons.calendar_today_outlined,
              text: l10n.detailPublished(game.year),
            ),
            _Fact(
              icon: Icons.people_outline,
              text: game.minPlayers == game.maxPlayers
                  ? l10n.detailPlayerCount(game.minPlayers)
                  : l10n.detailPlayerRange(game.minPlayers, game.maxPlayers),
            ),
            _Fact(
              icon: Icons.schedule,
              text: l10n.detailMinutes(game.playMinutes),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(description, style: theme.textTheme.bodyLarge),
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

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Flexible(child: Text(text)),
    ],
  );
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
  const _GameStatistics({required this.plays});

  final List<GamePlay> plays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wins = plays.where((play) => play.outcome == PlayOutcome.win).length;
    final recorded = plays
        .where((play) => play.outcome != PlayOutcome.unrecorded)
        .length;
    final minutes = plays.fold<int>(
      0,
      (total, play) => total + (play.durationMinutes ?? 0),
    );
    final values = [
      (l10n.detailTotalPlays, '${plays.length}'),
      (l10n.detailWins, '$wins'),
      (
        l10n.detailWinRate,
        recorded == 0
            ? l10n.detailNoRecordedOutcome
            : l10n.detailPercent((wins * 100 / recorded).round()),
      ),
      (l10n.detailRecordedTime, l10n.detailMinutes(minutes)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(title: l10n.detailStatistics),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final largeText = MediaQuery.textScalerOf(context).scale(16) > 24;
            final columns = !largeText && constraints.maxWidth >= 600
                ? 4
                : !largeText && constraints.maxWidth >= 320
                ? 2
                : 1;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: values.map((stat) {
                return SizedBox(
                  width: width,
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stat.$2,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(stat.$1),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          l10n.detailStatisticsHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _outcomeLabel(AppLocalizations l10n, PlayOutcome outcome) {
  return switch (outcome) {
    PlayOutcome.unrecorded => l10n.detailOutcomeUnrecorded,
    PlayOutcome.win => l10n.detailOutcomeWin,
    PlayOutcome.loss => l10n.detailOutcomeLoss,
    PlayOutcome.draw => l10n.detailOutcomeDraw,
  };
}

class _PlayHistoryCard extends StatelessWidget {
  const _PlayHistoryCard({required this.play});

  final GamePlay play;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = MaterialLocalizations.of(context).formatFullDate(play.date);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(date, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _Fact(
                  icon: Icons.flag_outlined,
                  text: _outcomeLabel(l10n, play.outcome),
                ),
                if (play.playerCount != null)
                  _Fact(
                    icon: Icons.people_outline,
                    text: l10n.detailPlayerCount(play.playerCount!),
                  ),
                if (play.durationMinutes != null)
                  _Fact(
                    icon: Icons.schedule,
                    text: l10n.detailMinutes(play.durationMinutes!),
                  ),
              ],
            ),
            if (play.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(play.notes),
            ],
          ],
        ),
      ),
    );
  }
}

class _LogPlayDialog extends StatefulWidget {
  const _LogPlayDialog({required this.game, required this.store});

  final BoardGame game;
  final CollectionStore store;

  @override
  State<_LogPlayDialog> createState() => _LogPlayDialogState();
}

class _LogPlayDialogState extends State<_LogPlayDialog> {
  final _formKey = GlobalKey<FormState>();
  final _players = TextEditingController();
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  PlayOutcome _outcome = PlayOutcome.unrecorded;
  bool _saving = false;
  bool _storageError = false;

  @override
  void dispose() {
    _players.dispose();
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateUtils.dateOnly(DateTime.now()),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  String? _validateNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final number = int.tryParse(text);
    return number == null || number <= 0
        ? AppLocalizations.of(context).detailPositiveNumber
        : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final saved = await widget.store.addPlay(
      GamePlay(
        gameId: widget.game.id,
        date: _date,
        playerCount: int.tryParse(_players.text.trim()),
        durationMinutes: int.tryParse(_duration.text.trim()),
        outcome: _outcome,
        notes: _notes.text.trim(),
      ),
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
        title: Text(l10n.detailLogPlay),
        content: SizedBox(
          width: 440,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.game.title),
                const SizedBox(height: 12),
                Text(
                  l10n.detailLogPlayHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Text(l10n.detailPlayDate),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    MaterialLocalizations.of(context).formatFullDate(_date),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _players,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.detailPlayersOptional,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  validator: _validateNumber,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _duration,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.detailDurationOptional,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  validator: _validateNumber,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<PlayOutcome>(
                  initialValue: _outcome,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.detailOutcomeOptional,
                  ),
                  items: PlayOutcome.values.map((outcome) {
                    return DropdownMenuItem(
                      value: outcome,
                      child: Text(_outcomeLabel(l10n, outcome)),
                    );
                  }).toList(),
                  onChanged: _saving
                      ? null
                      : (outcome) {
                          if (outcome != null) {
                            setState(() => _outcome = outcome);
                          }
                        },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notes,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: l10n.detailNotesOptional,
                    alignLabelWithHint: true,
                  ),
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                ),
                if (_storageError) ...[
                  const SizedBox(height: 16),
                  _StorageError(),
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
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? l10n.detailSaving : l10n.detailSavePlay),
          ),
        ],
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
                  _StorageError(),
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

class _StorageError extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      AppLocalizations.of(context).storageError,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
