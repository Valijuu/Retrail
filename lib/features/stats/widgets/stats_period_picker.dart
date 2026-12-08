import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../domain/stats_period.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the calendar-style picker for [current]'s kind: a month calendar
/// that selects a week, a grid of months, or a grid of years, limited to the
/// periods [limits] allows (#198).
Future<StatsPeriod?> pickStatsPeriod(
  BuildContext context, {
  required StatsPeriodLimits limits,
  required StatsPeriod current,
  required String locale,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<StatsPeriod>(
    context: context,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              l10n.statsChoosePeriod,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: context.colors.onSurface),
            ),
          ),
          switch (current.kind) {
            StatsPeriodKind.week => _WeekCalendar(
              limits: limits,
              current: current,
              locale: locale,
            ),
            StatsPeriodKind.month => _MonthGrid(
              limits: limits,
              current: current,
              locale: locale,
            ),
            _ => _YearGrid(limits: limits, current: current),
          },
        ],
      ),
    ),
  );
}

const _cellHeight = 44.0;

/// The pager row above a calendar or month grid: title between two arrows.
class _PagerHeader extends StatelessWidget {
  const _PagerHeader({
    required this.title,
    required this.onPrevious,
    required this.onNext,
  });

  final String title;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: l10n.statsPrevious,
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: context.colors.onSurface),
          ),
        ),
        IconButton(
          tooltip: l10n.statsNext,
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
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

/// A month calendar, Monday first; a tap on a day selects its whole week.
class _WeekCalendar extends StatefulWidget {
  const _WeekCalendar({
    required this.limits,
    required this.current,
    required this.locale,
  });

  final StatsPeriodLimits limits;
  final StatsPeriod current;
  final String locale;

  @override
  State<_WeekCalendar> createState() => _WeekCalendarState();
}

class _WeekCalendarState extends State<_WeekCalendar> {
  late DateTime _month = DateTime(
    widget.current.anchor.year,
    widget.current.anchor.month,
  );

  StatsPeriod get _first => widget.limits.earliest(StatsPeriodKind.week);
  StatsPeriod get _last => widget.limits.latest(StatsPeriodKind.week);

  bool _allowed(DateTime day) {
    final week = StatsPeriod.containing(StatsPeriodKind.week, day);
    return !week.anchor.isBefore(_first.anchor) &&
        !week.anchor.isAfter(_last.anchor);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final monday = DateTime(2024, 1, 1); // a Monday, only for the names
    final firstOfMonth = _month;
    final gridStart = StatsPeriod.containing(
      StatsPeriodKind.week,
      firstOfMonth,
    ).anchor;
    final monthEnd = DateTime(_month.year, _month.month + 1);
    final weeks = <DateTime>[];
    for (
      var w = gridStart;
      w.isBefore(monthEnd);
      w = DateTime(w.year, w.month, w.day + 7)
    ) {
      weeks.add(w);
    }
    final canPrevious = DateTime(
      _month.year,
      _month.month,
    ).isAfter(DateTime(_first.anchor.year, _first.anchor.month));
    final canNext = DateTime(
      _month.year,
      _month.month,
    ).isBefore(DateTime(_last.anchor.year, _last.anchor.month));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PagerHeader(
          title: DateFormat.yMMMM(widget.locale).format(_month),
          onPrevious: canPrevious
              ? () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                )
              : null,
          onNext: canNext
              ? () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                )
              : null,
        ),
        Row(
          children: [
            for (var i = 0; i < DateTime.daysPerWeek; i++)
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat.E(widget.locale)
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
        for (final week in weeks)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 1),
            decoration: BoxDecoration(
              color: week == widget.current.anchor
                  ? colors.primaryContainer
                  : null,
              borderRadius: BorderRadius.circular(_cellHeight / 2),
            ),
            child: Row(
              children: [
                for (var i = 0; i < DateTime.daysPerWeek; i++)
                  _day(context, DateTime(week.year, week.month, week.day + i)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _day(BuildContext context, DateTime day) {
    final colors = context.colors;
    final inMonth = day.month == _month.month;
    final enabled = _allowed(day);
    final today =
        StatsPeriod.containing(StatsPeriodKind.week, day).anchor ==
        widget.current.anchor;
    return Expanded(
      child: Semantics(
        button: true,
        enabled: enabled,
        selected: today,
        label: DateFormat.MMMMEEEEd(widget.locale).format(day),
        excludeSemantics: true,
        child: InkWell(
          onTap: enabled
              ? () => Navigator.of(
                  context,
                ).pop(StatsPeriod.containing(StatsPeriodKind.week, day))
              : null,
          borderRadius: BorderRadius.circular(_cellHeight / 2),
          child: SizedBox(
            height: _cellHeight,
            child: Center(
              child: Text(
                '${day.day}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: !enabled
                      ? colors.onSurface.withValues(alpha: 0.3)
                      : today
                      ? colors.onPrimaryContainer
                      : inMonth
                      ? colors.onSurface
                      : colors.subtleText,
                  fontWeight: today ? FontWeight.w600 : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Twelve months of one year, the year paged by arrows.
class _MonthGrid extends StatefulWidget {
  const _MonthGrid({
    required this.limits,
    required this.current,
    required this.locale,
  });

  final StatsPeriodLimits limits;
  final StatsPeriod current;
  final String locale;

  @override
  State<_MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<_MonthGrid> {
  late int _year = widget.current.anchor.year;

  @override
  Widget build(BuildContext context) {
    final first = widget.limits.earliest(StatsPeriodKind.month).anchor;
    final last = widget.limits.latest(StatsPeriodKind.month).anchor;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PagerHeader(
          title: '$_year',
          onPrevious: _year > first.year ? () => setState(() => _year--) : null,
          onNext: _year < last.year ? () => setState(() => _year++) : null,
        ),
        for (var row = 0; row < 4; row++)
          Row(
            children: [
              for (var col = 0; col < 3; col++)
                Expanded(
                  child: _month(context, first, last, row * 3 + col + 1),
                ),
            ],
          ),
      ],
    );
  }

  Widget _month(BuildContext context, DateTime first, DateTime last, int m) {
    final anchor = DateTime(_year, m);
    return _Cell(
      label: DateFormat.MMM(widget.locale).format(anchor).replaceAll('.', ''),
      selected: anchor == widget.current.anchor,
      enabled: !anchor.isBefore(first) && !anchor.isAfter(last),
      onTap: () => Navigator.of(
        context,
      ).pop(StatsPeriod.containing(StatsPeriodKind.month, anchor)),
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
