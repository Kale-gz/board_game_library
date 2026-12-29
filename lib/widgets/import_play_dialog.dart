import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/shared_play.dart';

/// Asks for a play a friend shared: the link, or their whole message. Closes
/// with the play it holds, or with nothing when cancelled.
class ImportPlayDialog extends StatefulWidget {
  const ImportPlayDialog({super.key});

  @override
  State<ImportPlayDialog> createState() => _ImportPlayDialogState();
}

class _ImportPlayDialogState extends State<ImportPlayDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _text.text = text;
    setState(() => _error = null);
  }

  void _continue() {
    try {
      Navigator.of(context).pop(SharedPlay.parse(_text.text));
    } on FormatException {
      setState(() => _error = AppLocalizations.of(context).playImportInvalid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.playImportTitle),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.playImportHint),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: l10n.playImportLink,
              alignLabelWithHint: true,
              errorText: _error,
              errorMaxLines: 4,
              suffixIcon: IconButton(
                onPressed: _paste,
                tooltip: l10n.playImportPaste,
                icon: const Icon(Icons.content_paste),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _continue,
          child: Text(l10n.playImportContinue),
        ),
      ],
    );
  }
}
