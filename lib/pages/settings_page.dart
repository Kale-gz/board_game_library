import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/backup_file_picker.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_share_service.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/text_entry_dialog.dart';

/// Shares a backup file; false when the user dismissed the share sheet.
typedef BackupSharer =
    Future<bool> Function(Uint8List file, String fileName, Rect? origin);

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.store,
    this.pickBackup,
    this.shareBackup,
  });

  final CollectionStore store;

  /// Lets the user choose a backup file, or returns null when cancelled;
  /// the device's file picker by default.
  final Future<Uint8List?> Function()? pickBackup;

  /// The platform share sheet by default.
  final BackupSharer? shareBackup;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _saving = false;
  bool _includePhotos = true;
  bool _creatingBackup = false;
  bool _restoring = false;
  final _createBackupKey = GlobalKey();

  bool get _busy => _saving || _creatingBackup || _restoring;

  /// Where the share popover points on tablets.
  Rect? _originOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Builds the backup and offers to save or send it. Only a backup that was
  /// shared counts as the last backup.
  Future<void> _createBackup() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final origin = _originOf(_createBackupKey);
    setState(() => _creatingBackup = true);
    try {
      final now = DateTime.now();
      final file = await widget.store.createBackup(
        includePhotos: _includePhotos,
        now: now,
      );
      final day = now.toIso8601String().substring(0, 10);
      final shared = await (widget.shareBackup ?? shareBackupFile)(
        file,
        'meeple-shelf-backup-$day.json',
        origin,
      );
      if (shared && !await widget.store.markBackedUp(now)) {
        if (messenger.mounted) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
        }
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.backupError)));
      }
    } finally {
      if (mounted) setState(() => _creatingBackup = false);
    }
  }

  /// Reads the chosen file and, once the user confirms what it holds,
  /// replaces everything with it.
  Future<void> _restoreBackup() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final CollectionBackup backup;
    try {
      final file = await (widget.pickBackup ?? pickBackupFile)();
      if (file == null) return;
      backup = CollectionStore.readBackup(file);
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.backupInvalid)));
      }
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _RestoreDialog(backup: backup),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _restoring = true);
    final restored = await widget.store.restoreBackup(backup);
    if (mounted) setState(() => _restoring = false);
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(restored ? l10n.backupRestored : l10n.storageError),
        ),
      );
    }
  }

  Future<void> _change<T>(T? value, Future<bool> Function(T) update) async {
    if (value == null || _saving) return;
    setState(() => _saving = true);
    final saved = await update(value);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).storageError)),
      );
    }
  }

  Future<void> _editLibraryName() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return TextEntryDialog(
          title: l10n.libraryName,
          initial: widget.store.libraryName,
          hint: l10n.myShelf,
          helper: l10n.libraryNameHelper(l10n.myShelf),
        );
      },
    );
    if (!mounted) return;
    await _change(name, widget.store.setLibraryName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: PageContent(
        children: [
          _LibraryNameField(
            name: store.libraryName.isEmpty ? l10n.myShelf : store.libraryName,
            onEdit: _busy ? null : _editLibraryName,
          ),
          const SizedBox(height: 20),
          _SettingSelect(
            label: l10n.language,
            value: store.language,
            choices: {
              'system': l10n.languageSystem,
              'en': l10n.languageEnglish,
              'it': l10n.languageItalian,
            },
            icon: Icons.language,
            onChanged: _busy
                ? null
                : (value) => _change(value, store.setLanguage),
          ),
          const SizedBox(height: 20),
          _SettingSelect(
            label: l10n.appearance,
            value: store.appearance,
            choices: {
              'system': l10n.themeSystem,
              'light': l10n.themeLight,
              'dark': l10n.themeDark,
            },
            icon: Icons.palette_outlined,
            onChanged: _busy
                ? null
                : (value) => _change(value, store.setAppearance),
          ),
          const SizedBox(height: 20),
          _ColorChoice(
            selected: store.themeColor,
            onSelected: _busy
                ? null
                : (color) => _change(color, store.setThemeColor),
          ),
          const SizedBox(height: 28),
          Semantics(
            header: true,
            child: Text(
              l10n.backupSection,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 4),
          ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final last = store.lastBackupAt;
              final locale = Localizations.localeOf(context).toString();
              return Text(
                last == null
                    ? l10n.backupNever
                    : l10n.backupLast(DateFormat.yMMMd(locale).format(last)),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              );
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.backupIncludePhotos),
            subtitle: Text(l10n.backupIncludePhotosHint),
            value: _includePhotos,
            onChanged: _busy
                ? null
                : (value) => setState(() => _includePhotos = value),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                key: _createBackupKey,
                onPressed: _busy ? null : _createBackup,
                icon: const Icon(Icons.backup_outlined),
                label: Text(
                  _creatingBackup ? l10n.backupCreating : l10n.backupCreate,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _restoreBackup,
                icon: const Icon(Icons.settings_backup_restore),
                label: Text(
                  _restoring ? l10n.backupRestoring : l10n.backupRestore,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Says what a backup holds and what restoring it replaces. Closes with
/// true to restore.
class _RestoreDialog extends StatelessWidget {
  const _RestoreDialog({required this.backup});

  final CollectionBackup backup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.backupRestoreTitle),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.backupFrom(DateFormat.yMMMd(locale).format(backup.createdAt)),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            '${l10n.shelfCount(backup.shelfGames)} · '
            '${l10n.playCount(backup.plays)}',
          ),
          if (backup.photosLeftOut) ...[
            const SizedBox(height: 4),
            Text(l10n.backupWithoutPhotos),
          ],
          const SizedBox(height: 16),
          Text(l10n.backupRestoreWarning),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.backupRestoreConfirm),
        ),
      ],
    );
  }
}

class _SettingSelect extends StatelessWidget {
  const _SettingSelect({
    required this.label,
    required this.value,
    required this.choices,
    required this.icon,
    required this.onChanged,
  });

  final String label;
  final String value;
  final Map<String, String> choices;
  final IconData icon;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          borderRadius: BorderRadius.circular(16),
          value: choices.containsKey(value) ? value : 'system',
          isDense: true,
          isExpanded: true,
          onChanged: onChanged,
          items: [
            for (final entry in choices.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
        ),
      ),
    );
  }
}

String _colorName(AppLocalizations l10n, ThemeColor color) => switch (color) {
  ThemeColor.terracotta => l10n.themeColorTerracotta,
  ThemeColor.forest => l10n.themeColorForest,
  ThemeColor.ocean => l10n.themeColorOcean,
  ThemeColor.plum => l10n.themeColorPlum,
  ThemeColor.slate => l10n.themeColorSlate,
};

/// The main colour, shown as named swatches so it is clear before choosing.
class _ColorChoice extends StatelessWidget {
  const _ColorChoice({required this.selected, required this.onSelected});

  final ThemeColor selected;
  final ValueChanged<ThemeColor>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onSelected = this.onSelected;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.themeColor,
        prefixIcon: const Icon(Icons.format_paint_outlined),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final color in ThemeColor.values)
            ChoiceChip(
              avatar: CircleAvatar(backgroundColor: color.seed),
              label: Text(_colorName(l10n, color)),
              selected: color == selected,
              // Tapping the current colour again changes nothing.
              onSelected: onSelected == null
                  ? null
                  : (_) {
                      if (color != selected) onSelected(color);
                    },
            ),
        ],
      ),
    );
  }
}

/// Shows the library's name, as on the home screen, and opens the editor.
class _LibraryNameField extends StatelessWidget {
  const _LibraryNameField({required this.name, required this.onEdit});

  final String name;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onEdit,
      borderRadius: BorderRadius.circular(16),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: l10n.libraryName,
          prefixIcon: const Icon(Icons.label_outline),
          suffixIcon: const Icon(Icons.edit_outlined),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
