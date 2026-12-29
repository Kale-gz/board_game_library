import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/player_group.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/storage_error_text.dart';

/// Creates a group of people, starting with [initialMembers], or edits (or
/// deletes) [group]. It saves the change itself and closes with the saved
/// group, or with nothing when cancelled or deleted.
class PlayerGroupDialog extends StatefulWidget {
  const PlayerGroupDialog({
    super.key,
    required this.store,
    this.group,
    this.initialMembers = const [],
  });

  final CollectionStore store;
  final PlayerGroup? group;
  final List<String> initialMembers;

  @override
  State<PlayerGroupDialog> createState() => _PlayerGroupDialogState();
}

class _PlayerGroupDialogState extends State<PlayerGroupDialog> {
  late final _name = TextEditingController(text: widget.group?.name);

  /// The chosen members, in the order they were chosen.
  late final _members = [...?widget.group?.members, ...widget.initialMembers];
  bool _saving = false;
  bool _validate = false;
  bool _storageError = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static String _key(String name) => name.trim().toLowerCase();

  /// The user first, then everyone they play with, then members who are
  /// neither any more.
  List<String> _choices() {
    final you = widget.store.profileName.trim();
    final choices = <String>[];
    final seen = <String>{};
    for (final name in [
      if (you.isNotEmpty) you,
      ...widget.store.people,
      ..._members,
    ]) {
      if (seen.add(_key(name))) choices.add(name);
    }
    return choices;
  }

  bool _isMember(String name) =>
      _members.any((member) => _key(member) == _key(name));

  void _toggle(String name, bool selected) {
    setState(() {
      _members.removeWhere((member) => _key(member) == _key(name));
      if (selected) _members.add(name);
    });
  }

  Future<void> _save() async {
    setState(() => _validate = true);
    final name = _name.text.trim();
    if (name.isEmpty || _members.length < 2) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final group = PlayerGroup(
      id: widget.group?.id ?? newGroupId(),
      name: name,
      members: List.of(_members),
    );
    final saved = await widget.store.saveGroup(group);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(group);
    } else {
      setState(() {
        _saving = false;
        _storageError = true;
      });
    }
  }

  Future<void> _delete() async {
    final group = widget.group;
    if (group == null) return;
    setState(() {
      _saving = true;
      _storageError = false;
    });
    final deleted = await widget.store.deleteGroup(group.id);
    if (!mounted) return;
    if (deleted) {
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
    final theme = Theme.of(context);
    final you = _key(widget.store.profileName);
    final nameMissing = _validate && _name.text.trim().isEmpty;
    final tooFew = _validate && _members.length < 2;
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.group == null ? l10n.playersNewGroup : l10n.playersEditGroup,
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            enabled: !_saving,
            autofocus: widget.group == null,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (nameMissing) setState(() {});
            },
            decoration: InputDecoration(
              labelText: l10n.playersGroupName,
              errorText: nameMissing ? l10n.playersGroupNameRequired : null,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              l10n.playersGroupMembers,
              style: theme.textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in _choices())
                FilterChip(
                  label: Text(
                    _key(name) == you && you.isNotEmpty
                        ? l10n.statsYou(name)
                        : name,
                  ),
                  selected: _isMember(name),
                  onSelected: _saving
                      ? null
                      : (selected) => _toggle(name, selected),
                ),
            ],
          ),
          if (tooFew) ...[
            const SizedBox(height: 8),
            Text(
              l10n.playersGroupNeedsMembers,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          if (_storageError) ...[
            const SizedBox(height: 12),
            const StorageErrorText(),
          ],
        ],
      ),
      actions: [
        if (widget.group != null)
          TextButton(
            onPressed: _saving ? null : _delete,
            child: Text(l10n.playersDeleteGroup),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
