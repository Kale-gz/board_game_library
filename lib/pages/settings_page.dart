import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.store});

  final CollectionStore store;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _saving = false;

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
      builder: (context) =>
          _LibraryNameDialog(initial: widget.store.libraryName),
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
            onEdit: _saving ? null : _editLibraryName,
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
            onChanged: _saving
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
            onChanged: _saving
                ? null
                : (value) => _change(value, store.setAppearance),
          ),
          const SizedBox(height: 20),
          _ColorChoice(
            selected: store.themeColor,
            onSelected: _saving
                ? null
                : (color) => _change(color, store.setThemeColor),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.localData,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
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

/// Edits the library's name. Closes with the new name, which may be empty to
/// restore the default, or with nothing when cancelled.
class _LibraryNameDialog extends StatefulWidget {
  const _LibraryNameDialog({required this.initial});

  final String initial;

  @override
  State<_LibraryNameDialog> createState() => _LibraryNameDialogState();
}

class _LibraryNameDialogState extends State<_LibraryNameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_name.text.trim());

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.libraryName),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          hintText: l10n.myShelf,
          helperText: l10n.libraryNameHelper(l10n.myShelf),
          helperMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
