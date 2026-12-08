import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../domain/stats_period.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the picker for [current]'s kind in a tall sheet that scrolls
/// vertically: month calendars that select a week, years with their twelve
/// months, or a grid of years. The newest period is at the bottom and the list
/// opens on [current] (#198).
Future<StatsPeriod?> pickStatsPeriod(
  BuildContext context, {
  required StatsPeriodLimits limits,
  required StatsPeriod current,
  required String locale,
}) {
  final l10n = AppLocalizations.of(context);
  final height = MediaQuery.sizeOf(context).height * 0.7;
  return showAppBottomSheet<StatsPeriod>(
    context: context,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SizedBox(
        height: current.kind == StatsPeriodKind.year ? null : height,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                l10n.statsChoosePeriod,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: context.colors.onSurface,
                ),
              ),
            ),
            switch (current.kind) {
              StatsPeriodKind.week => Expanded(
                child: _WeekCalendars(
                  limits: limits,
                  current: current,
                  locale: locale,
                ),
              ),
              StatsPeriodKind.month => Expanded(
                child: _MonthYears(
                  limits: limits,
                  current: current,
                  locale: locale,
                ),
              ),
              _ => _YearGrid(limits: limits, current: current),
            },
          ],
        ),
      ),
    ),
  );
}

const _cellHeight = 44.0;
const _headerHeight = 48.0;
const _rowMargin = 1.0;
const _rowHeight = _cellHeight + 2 * _rowMargin;

/// A vertically scrolling list of [count] blocks, the newest at the bottom
/// (`reverse`), opening on the block [selected] (0 = newest). Block heights are
/// known up front, so the start offset is exact.
class _BlockList extends StatelessWidget {
  const _BlockList({
    required this.count,
    required this.selected,
    required this.extent,
    required this.blockBuilder,
  });

  final int count;
  final int selected;
  final double Function(int index) extent;
  final Widget Function(BuildContext context, int index) blockBuilder;

  @override
  Widget build(BuildContext context) {
    var offset = 0.0;
    for (var i = 0; i < selected; i++) {
      offset += extent(i);
    }
    return ListView.builder(
      reverse: true,
      controller: ScrollController(initialScrollOffset: offset),
      itemCount: count,
      itemExtentBuilder: (index, _) => extent(index),
      itemBuilder: blockBuilder,
    );
  }
}

class _BlockTitle extends StatelessWidget {
  const _BlockTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _headerHeight,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: context.colors.onSurface),
        ),
      ),
    ),
  );
}

/// Month calendars, Monday first, one after the other; a tap on a day selects
/// its whole week.
class _WeekCalendars extends StatelessWidget {
  const _WeekCalendars({
    required this.limits,
    required this.current,
    required this.locale,
  });

  final StatsPeriodLimits limits;
  final StatsPeriod current;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final first = limits.earliest(StatsPeriodKind.week).anchor;
    final last = limits.latest(StatsPeriodKind.week).anchor;
    final lastDay = DateTime(last.year, last.month, last.day + 6);
    final firstMonth = DateTime(first.year, first.month);
    final lastMonth = DateTime(lastDay.year, lastDay.month);
    final count =
        (lastMonth.year - firstMonth.year) * 12 +
        lastMonth.month -
        firstMonth.month +
        1;
    // Index 0 is the newest month.
    DateTime monthAt(int i) => DateTime(lastMonth.year, lastMonth.month - i);
    List<DateTime> weeksOf(DateTime month) {
      final end = DateTime(month.year, month.month + 1);
      return [
        for (
          var w = StatsPeriod.containing(StatsPeriodKind.week, month).anchor;
          w.isBefore(end);
          w = DateTime(w.year, w.month, w.day + 7)
        )
          w,
      ];
    }

    final currentMonth = DateTime(current.anchor.year, current.anchor.month);
    final selectedIndex =
        [
          for (var i = 0; i < count; i++)
            if (monthAt(i) == currentMonth) i,
        ].firstOrNull ??
        0;
    final monday = DateTime(2024, 1, 1); // a Monday, only for the names
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < DateTime.daysPerWeek; i++)
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat.E(locale)
                        .format(DateTime(monday.year, monday.month, i + 1))
                        .replaceAll('.', ''),
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: colors.subtleText),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _BlockList(
            count: count,
            selected: selectedIndex,
            extent: (i) =>
                _headerHeight + weeksOf(monthAt(i)).length * _rowHeight,
            blockBuilder: (context, i) {
              final month = monthAt(i);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _BlockTitle(DateFormat.yMMMM(locale).format(month)),
                  for (final week in weeksOf(month))
                    Container(
                      height: _cellHeight,
                      margin: const EdgeInsets.symmetric(vertical: _rowMargin),
                      decoration: BoxDecoration(
                        color: week == current.anchor
                            ? colors.primaryContainer
                            : null,
                        borderRadius: BorderRadius.circular(_cellHeight / 2),
                      ),
                      child: Row(
                        children: [
                          for (var d = 0; d < DateTime.daysPerWeek; d++)
                            _day(
                              context,
                              month,
                              DateTime(week.year, week.month, week.day + d),
                              first,
                              last,
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _day(
    BuildContext context,
    DateTime month,
    DateTime day,
    DateTime first,
    DateTime last,
  ) {
    if (day.month != month.month) return const Expanded(child: SizedBox());
    final colors = context.colors;
    final week = StatsPeriod.containing(StatsPeriodKind.week, day);
    final enabled = !week.anchor.isBefore(first) && !week.anchor.isAfter(last);
    final shown = week.anchor == current.anchor;
    return Expanded(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: shown,
        label: DateFormat.MMMMEEEEd(locale).format(day),
        excludeSemantics: true,
        child: InkWell(
          onTap: enabled ? () => Navigator.of(context).pop(week) : null,
          borderRadius: BorderRadius.circular(_cellHeight / 2),
          child: Center(
            child: Text(
              '${day.day}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: !enabled
                    ? colors.onSurface.withValues(alpha: 0.3)
                    : shown
                    ? colors.onPrimaryContainer
                    : colors.onSurface,
                fontWeight: shown ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Years one after the other, each with its twelve months.
class _MonthYears extends StatelessWidget {
  const _MonthYears({
    required this.limits,
    required this.current,
    required this.locale,
  });

  final StatsPeriodLimits limits;
  final StatsPeriod current;
  final String locale;

  static const _columns = 3;

  @override
  Widget build(BuildContext context) {
    final first = limits.earliest(StatsPeriodKind.month).anchor;
    final last = limits.latest(StatsPeriodKind.month).anchor;
    final count = last.year - first.year + 1;
    return _BlockList(
      count: count,
      selected: last.year - current.anchor.year,
      extent: (_) => _headerHeight + 4 * _cellHeight,
      blockBuilder: (context, i) {
        final year = last.year - i;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BlockTitle('$year'),
            for (var row = 0; row < 4; row++)
              Row(
                children: [
                  for (var col = 0; col < _columns; col++)
                    Expanded(
                      child: _month(
                        context,
                        DateTime(year, row * _columns + col + 1),
                        first,
                        last,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _month(
    BuildContext context,
    DateTime anchor,
    DateTime first,
    DateTime last,
  ) => _Cell(
    label: DateFormat.MMM(locale).format(anchor).replaceAll('.', ''),
    selected: anchor == current.anchor,
    enabled: !anchor.isBefore(first) && !anchor.isAfter(last),
    onTap: () => Navigator.of(
      context,
    ).pop(StatsPeriod.containing(StatsPeriodKind.month, anchor)),
  );
}

/// One tappable cell, filled when it is the shown period.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(_cellHeight / 2),
        child: Container(
          height: _cellHeight,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colors.primary : null,
            borderRadius: BorderRadius.circular(_cellHeight / 2),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: selected
                  ? colors.onPrimary
                  : enabled
                  ? colors.onSurface
                  : colors.onSurface.withValues(alpha: 0.3),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every year from the first ride to the latest period.
class _YearGrid extends StatelessWidget {
  const _YearGrid({required this.limits, required this.current});

  final StatsPeriodLimits limits;
  final StatsPeriod current;

  static const _columns = 4;

  @override
  Widget build(BuildContext context) {
    final first = limits.earliest(StatsPeriodKind.year).anchor.year;
    final last = limits.latest(StatsPeriodKind.year).anchor.year;
    final years = [for (var y = first; y <= last; y++) y];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < years.length; i += _columns)
          Row(
            children: [
              for (var j = i; j < i + _columns; j++)
                Expanded(
                  child: j < years.length
                      ? _Cell(
                          label: '${years[j]}',
                          selected: years[j] == current.anchor.year,
                          enabled: true,
                          onTap: () => Navigator.of(context).pop(
                            StatsPeriod.containing(
                              StatsPeriodKind.year,
                              DateTime(years[j]),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
      ],
    );
  }
}
