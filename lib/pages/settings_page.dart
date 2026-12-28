import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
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

  Future<void> _change(
    String? value,
    Future<bool> Function(String) update,
  ) async {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: PageContent(
        children: [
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
