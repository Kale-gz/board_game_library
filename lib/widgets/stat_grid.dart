import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';

/// A figure and what it measures, for [StatGrid].
typedef StatValue = ({String label, String value});

/// Totals such as plays or win rate as cards: four across on wide screens,
/// two on phones and one with large text.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.values});

  final List<StatValue> values;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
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
          children: [
            for (final stat in values)
              SizedBox(
                width: width,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stat.value,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(stat.label),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// [minutes] as "45 min", or in hours from one hour on: "2 h 30 min".
String formatPlayTime(AppLocalizations l10n, int minutes) {
  if (minutes < 60) return l10n.detailMinutes(minutes);
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0
      ? l10n.statsHours(hours)
      : l10n.statsHoursMinutes(hours, rest);
}
