import 'package:material_ui/material_ui.dart';

/// One page reachable from [FloatingNavigation].
class FloatingDestination {
  const FloatingDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;

  /// Shown as a tooltip and read by screen readers.
  final String label;
}

/// Icon tabs in a toolbar that floats above the page, with the app's main
/// action beside it. Use as [Scaffold.bottomNavigationBar] together with
/// `extendBody: true`, so pages scroll behind it.
class FloatingNavigation extends StatelessWidget {
  const FloatingNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.action,
  });

  final List<FloatingDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Usually a [FloatingActionButton].
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            // On wide screens the bar stays compact instead of stretching.
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: colors.surfaceContainerHigh,
                    elevation: 3,
                    shadowColor: colors.shadow,
                    shape: const StadiumBorder(),
                    child: SizedBox(
                      height: 64,
                      // Equal slots: on narrow phones the buttons shrink
                      // instead of overflowing.
                      child: Row(
                        children: [
                          for (final (index, destination)
                              in destinations.indexed)
                            Expanded(
                              child: Center(
                                child: _DestinationButton(
                                  destination: destination,
                                  selected: index == selectedIndex,
                                  onPressed: () => onSelected(index),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                action,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DestinationButton extends StatelessWidget {
  const _DestinationButton({
    required this.destination,
    required this.selected,
    required this.onPressed,
  });

  final FloatingDestination destination;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: IconButton(
        tooltip: destination.label,
        onPressed: onPressed,
        icon: Icon(selected ? destination.selectedIcon : destination.icon),
        style: IconButton.styleFrom(
          minimumSize: const Size(64, 48),
          backgroundColor: selected ? colors.secondaryContainer : null,
          foregroundColor: selected
              ? colors.onSecondaryContainer
              : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
