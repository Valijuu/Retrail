import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../domain/activity_group.dart';
import '../../domain/activity_type.dart';
import '../../domain/formatters.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import '../history/history_filter.dart';
import '../shell/history_request.dart';
import 'stats_labels.dart';
import 'stats_model.dart';
import 'stats_providers.dart';
import 'widgets/stats_chart.dart';
import 'widgets/stats_sheets.dart';

/// Statistics: period switch, paging, activity chip, one big number, bars and
/// a stat row (#198).
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final model = ref.watch(statsModelProvider);
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        title: Text(l10n.statsTitle),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: model == null
          ? const Center(child: CircularProgressIndicator())
          : _StatsBody(model: model),
    );
  }
}

class _StatsBody extends ConsumerWidget {
  const _StatsBody({required this.model});
  final StatsModel model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final view = ref.read(statsViewProvider.notifier);
    final period = model.period;
    final group = model.selection.group;
    final data = model.data;
    final stats = data.stats;
    final isAll = period.kind == StatsPeriodKind.all;
    final hasRides = model.choices.options.isNotEmpty;

    final kinds = {
      StatsPeriodKind.week: l10n.statsKindWeek,
      StatsPeriodKind.month: l10n.statsKindMonth,
      StatsPeriodKind.year: l10n.statsKindYear,
      StatsPeriodKind.all: l10n.statsKindAll,
    };
    final today = DateTime.now();
    final accent = _accentIndex(model, today);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        SegmentedButton<StatsPeriodKind>(
          showSelectedIcon: false,
          segments: [
            for (final e in kinds.entries)
              ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {period.kind},
          onSelectionChanged: (s) => view.setKind(s.first),
        ),
        const SizedBox(height: 16),
        if (!isAll)
          Row(
            children: [
              IconButton(
                tooltip: l10n.statsPrevious,
                onPressed: model.previous == null
                    ? null
                    : () => view.setPeriod(model.previous!),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () async {
                    final picked = await pickStatsPeriod(
                      context,
                      periods: model.limits.picker(period.kind),
                      current: period,
                      locale: locale,
                    );
                    if (picked != null) view.setPeriod(picked);
                  },
                  child: Text(
                    periodTitle(period, l10n, locale),
                    style: text.titleMedium?.copyWith(color: colors.onSurface),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.statsNext,
                onPressed: model.next == null
                    ? null
                    : () => view.setPeriod(model.next!),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          )
        else
          Center(
            child: Text(
              periodTitle(period, l10n, locale),
              style: text.titleMedium?.copyWith(color: colors.onSurface),
            ),
          ),
        if (model.choices.showChip) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: Icon(
                group == ActivityGroup.snow
                    ? Icons.downhill_skiing
                    : Icons.skateboarding,
                size: 18,
              ),
              label: Text(selectionLabel(model.selection, l10n)),
              onPressed: () async {
                final picked = await pickStatsActivity(
                  context,
                  options: model.choices.options,
                  current: model.selection,
                );
                if (picked != null) view.setSelection(picked);
              },
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          group == ActivityGroup.snow ? l10n.statsDescent : l10n.statsDistance,
          style: text.labelMedium?.copyWith(color: colors.subtleText),
        ),
        Text(
          figureText(data.total, group, locale),
          style: text.displayMedium?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (group == ActivityGroup.snow && data.withoutElevation > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.statsWithoutElevation(data.withoutElevation),
              style: text.bodySmall?.copyWith(color: colors.subtleText),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            _StatCell(label: l10n.statRides, value: '${stats.rideCount}'),
            const SizedBox(width: 8),
            _StatCell(
              label: l10n.statTempoKmh,
              value: 'Ø ${formatDecimal(stats.avgSpeedKmh, 1, locale: locale)}',
            ),
            const SizedBox(width: 8),
            _StatCell(
              label: l10n.statDurationLabel,
              value: durationText(stats.totalDurationSeconds),
            ),
            if (group == ActivityGroup.snow) ...[
              const SizedBox(width: 8),
              _StatCell(
                label: l10n.statsDistance,
                value: '${formatDecimal(stats.totalKm, 1, locale: locale)} km',
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
        Semantics(
          container: true,
          label: _chartSummary(l10n, model, locale),
          child: StatsChart(
            buckets: data.buckets,
            accentIndex: accent,
            labelOf: (b) => bucketLabel(b, period.kind, data.buckets, locale),
            valueText: (v) => figureText(v, group, locale),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final i in _edgeLabelIndexes(data.buckets.length))
              Text(
                bucketLabel(data.buckets[i], period.kind, data.buckets, locale),
                style: text.labelSmall?.copyWith(color: colors.subtleText),
              ),
          ],
        ),
        if (hasRides) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _showInHistory(context, ref, model),
              icon: const Icon(Icons.list),
              label: Text(l10n.statsShowInHistory),
            ),
          ),
        ],
      ],
    );
  }

  static List<int> _edgeLabelIndexes(int length) =>
      length <= 1 ? [0] : [0, length ~/ 2, length - 1];

  /// The bar of today, this month or this year, when the period holds it.
  static int? _accentIndex(StatsModel model, DateTime today) {
    final buckets = model.data.buckets;
    final kind = model.period.kind;
    for (var i = 0; i < buckets.length; i++) {
      final s = buckets[i].start;
      final hit = switch (kind) {
        StatsPeriodKind.week || StatsPeriodKind.month =>
          s.year == today.year && s.month == today.month && s.day == today.day,
        StatsPeriodKind.year => s.year == today.year && s.month == today.month,
        StatsPeriodKind.all =>
          buckets.length == 12 && buckets[1].start.year == s.year
              ? s.year == today.year && s.month == today.month
              : s.year == today.year,
      };
      if (hit) return i;
    }
    return null;
  }

  static String _chartSummary(
    AppLocalizations l10n,
    StatsModel model,
    String locale,
  ) {
    final data = model.data;
    final group = model.selection.group;
    final period = periodTitle(model.period, l10n, locale);
    final total = figureText(data.total, group, locale);
    final best = data.bestIndex;
    if (best == null) return l10n.statsChartSummary(period, total);
    return l10n.statsChartBest(
      period,
      total,
      bucketLabel(data.buckets[best], model.period.kind, data.buckets, locale),
    );
  }

  void _showInHistory(BuildContext context, WidgetRef ref, StatsModel model) {
    final selection = model.selection;
    final types = selection.type != null
        ? {selection.type!}
        : {
            for (final t in ActivityType.values)
              if (groupOf(t) == selection.group) t,
          };
    ref
        .read(historyFilterRequestProvider.notifier)
        .request(HistoryFilter(activities: types, range: model.period.bounds));
    context.pop();
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          borderRadius: AppShapes.card,
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelSmall?.copyWith(color: colors.subtleText),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
