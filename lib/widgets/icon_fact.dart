import 'package:material_ui/material_ui.dart';

/// A short fact, such as a duration or player count, led by an icon.
class IconFact extends StatelessWidget {
  const IconFact({super.key, required this.icon, required this.text});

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
