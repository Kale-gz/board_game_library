import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';

/// Inline, announced error for a form whose changes could not be saved.
class StorageErrorText extends StatelessWidget {
  const StorageErrorText({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      AppLocalizations.of(context).storageError,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
