import 'package:flutter/material.dart';

import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../domain/activity_group.dart';
import '../../domain/stats_buckets.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import '../stats/stats_labels.dart';
import '../stats/stats_model.dart';

/// Home's week card: the current week of the switched or default group, named
/// by a pill (icon, name, swap icon) that toggles Skate and Snow, with a
/// Monday to Sunday mini bar chart. Tapping the rest opens the statistics
/// (#198).
class WeekCard extends StatelessWidget {
  const WeekCard({
    super.key,
    required this.model,
    required this.onTap,
    required this.onSwitch,
  });

  /// Null while the rides load.
  final StatsModel? model;
  final VoidCallback onTap;

  /// Toggles the card between Skate and Snow.
  final VoidCallback onSwitch;

  static const _barAreaHeight = 44.0;
  static const _minBar = 4.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final snow = model?.selection.group == ActivityGroup.snow;
    final group = snow ? ActivityGroup.snow : ActivityGroup.wheels;
    final total = model?.data.total ?? 0;
    final buckets = model?.data.buckets ?? const [];
    final peak = buckets.fold<double>(0, (m, b) => b.value > m ? b.value : m);
    final ink = colors.onPrimaryContainer;
    final todayIndex = model?.data.currentIndex;
    final name = model == null
        ? ''
        : selectionShortName(model!.selection, l10n);
    final other = snow ? ActivityGroup.wheels : ActivityGroup.snow;
    final figure = figureText(total, group, locale);

    return Semantics(
      button: true,
      label: '$name, ${l10n.statsThisWeek}, $figure',
      hint: l10n.statsOpen,
      child: Material(
        color: colors.primaryContainer,
        borderRadius: AppShapes.heroCard,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppShapes.heroCard,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        button: true,
                        container: true,
                        label: l10n.statsHomeSwitch(groupName(other, l10n)),
                        excludeSemantics: true,
                        child: Material(
                          color: ink.withValues(alpha: 0.14),
                          shape: const StadiumBorder(),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: onSwitch,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (model != null)
                                    selectionIcon(
                                      model!.selection,
                                      size: 18,
                                      color: ink,
                                    ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelLarge?.copyWith(
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.swap_horiz, size: 18, color: ink),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        figure,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.headlineMedium?.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l10n.statsThisWeek,
                        style: text.labelMedium?.copyWith(
                          color: ink.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 140,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: _barAreaHeight,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (var i = 0; i < buckets.length; i++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: Container(
                                    height: buckets[i].value > 0 && peak > 0
                                        ? _minBar +
                                              (_barAreaHeight - _minBar) *
                                                  buckets[i].value /
                                                  peak
                                        : _minBar,
                                    decoration: BoxDecoration(
                                      color: ink.withValues(
                                        alpha: i == todayIndex
                                            ? 0.95
                                            : (buckets[i].value > 0
                                                  ? 0.45
                                                  : 0.18),
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          for (final b in buckets)
                            Expanded(
                              child: Text(
                                bucketLabel(
                                  b,
                                  StatsPeriodKind.week,
                                  BucketUnit.day,
                                  locale,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: text.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: ink.withValues(alpha: 0.7),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
