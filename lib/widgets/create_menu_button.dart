import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';

/// The main "+" button. It opens a small menu, right above itself, to log a
/// play, add a game or import a play a friend shared; while the menu is open
/// the "+" turns into a close icon.
class CreateMenuButton extends StatefulWidget {
  const CreateMenuButton({
    super.key,
    required this.onLogPlay,
    required this.onAddGame,
    required this.onImportPlay,
  });

  final VoidCallback onLogPlay;
  final VoidCallback onAddGame;
  final VoidCallback onImportPlay;

  @override
  State<CreateMenuButton> createState() => _CreateMenuButtonState();
}

class _CreateMenuButtonState extends State<CreateMenuButton> {
  bool _open = false;

  void _setOpen(bool open) {
    if (mounted && open != _open) setState(() => _open = open);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, -8),
      onOpen: () => _setOpen(true),
      onClose: () => _setOpen(false),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.add_circle_outline),
          onPressed: widget.onLogPlay,
          child: Text(l10n.detailLogPlay),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.library_add_outlined),
          onPressed: widget.onAddGame,
          child: Text(l10n.addGameTitle),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.link),
          onPressed: widget.onImportPlay,
          child: Text(l10n.playImportTitle),
        ),
      ],
      builder: (context, controller, child) => FloatingActionButton(
        tooltip: _open
            ? MaterialLocalizations.of(context).closeButtonTooltip
            : l10n.createMenu,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: Icon(_open ? Icons.close : Icons.add, key: ValueKey(_open)),
        ),
      ),
    );
  }
}
