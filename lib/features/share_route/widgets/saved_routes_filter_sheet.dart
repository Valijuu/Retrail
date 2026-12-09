import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/filter_parts.dart';
import '../../../core/widgets/month_period_sheet.dart';
import '../../../domain/activity_type.dart';
import '../../../l10n/app_localizations.dart';
import '../../onboarding/activity_type_ui.dart';
import '../../settings/settings_providers.dart';
import '../saved_route_filter.dart';
import '../saved_route_filter_providers.dart';

/// Sort, activity, year and month filter of the saved routes (#169). Like the
/// History sheet it applies live: there is no Apply step. The year and months
/// are those the routes were saved in.
class SavedRoutesFilterSheet extends ConsumerWidget {
  const SavedRoutesFilterSheet({super.key, this.scrollController});

  /// The enclosing sheet's controller, so a drag down closes the sheet.
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final filter = ref.watch(savedRouteFilterProvider);
    final notifier = ref.read(savedRouteFilterProvider.notifier);
    final years = ref.watch(savedRouteYearsProvider);
    final locale = ref.watch(dateFormatLocaleProvider);
    final period = MonthPeriod.ofFilter(
      year: filter.year,
      monthFrom: filter.monthFrom,
      monthTo: filter.monthTo,
    );
    final sorts = <(String, SavedRouteSort)>[
      (l10n.sortNewest, SavedRouteSort.newest),
      (l10n.sortDistance, SavedRouteSort.distance),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.historyFilterTitle,
                    style: text.titleLarge?.copyWith(color: colors.onSurface),
                  ),
                ),
                TextButton(
                  onPressed: notifier.reset,
                  child: Text(
                    l10n.actionReset,
                    style: TextStyle(color: colors.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilterSectionLabel(l10n.historySectionPeriod),
            const SizedBox(height: 8),
            FilterRowButton(
              label: monthPeriodLabel(period, l10n, locale),
              icon: Icons.unfold_more,
              onTap: () async {
                final picked = await showMonthPeriodSheet(
                  context,
                  initial: period,
                  years: years,
                  locale: locale,
                );
                if (picked != null && picked != period) {
                  notifier.setPeriod(
                    year: picked.year,
                    monthFrom: picked.monthFrom,
                    monthTo: picked.monthTo,
                  );
                }
              },
            ),
            const SizedBox(height: 20),
            FilterSectionLabel(l10n.historySectionSort),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, value) in sorts)
                  FilterChip(
                    selected: filter.sort == value,
                    onSelected: (_) => notifier.setSort(value),
                    label: Text(label),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilterSectionLabel(l10n.historySectionActivity),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  selected: filter.activities.isEmpty,
                  onSelected: (_) => notifier.clearActivities(),
                  label: Text(l10n.activityAll),
                ),
                for (final type in ActivityType.values)
                  FilterChip(
                    selected: filter.activities.contains(type),
                    onSelected: (_) => notifier.toggleActivity(type),
                    avatar: type.glyph(size: 18),
                    showCheckmark: false,
                    label: Text(type.label(l10n)),
                  ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
