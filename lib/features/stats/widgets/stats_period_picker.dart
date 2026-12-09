import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/wheel_picker.dart';
import '../../../domain/stats_period.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the period wheels for [current]'s kind (#203): Week | Year with each
/// week named "W49 · Nov 30 – Dec 6", Month | Year, or the year alone. Only
/// periods inside [limits] are listed. Returns the period on Confirm only.
Future<StatsPeriod?> pickStatsPeriod(
  BuildContext context, {
  required StatsPeriodLimits limits,
  required StatsPeriod current,
  required String locale,
}) {
  final groups = _PeriodsByYear.of(limits, current.kind);
  return showWheelSheet<StatsPeriod>(
    context: context,
    title: AppLocalizations.of(context).choosePeriod,
    // A period outside the limits opens on the nearest one shown, so Confirm
    // never returns a row the rider did not see.
    initial: groups.shown(current),
    builder: (context, period, onChanged) => _StatsPeriodWheels(
      groups: groups,
      period: period,
      locale: locale,
      onChanged: onChanged,
    ),
  );
}

/// The ISO week of a Monday-anchored week: the year and number of the week's
/// Thursday, so "KW 1" is the week holding the year's first Thursday.
(int year, int week) _isoWeek(DateTime monday) {
  final thursday = DateTime(monday.year, monday.month, monday.day + 3);
  // UTC dates: a local spring DST day has 23 h and would round a day down.
  final dayOfYear = DateTime.utc(
    thursday.year,
    thursday.month,
    thursday.day,
  ).difference(DateTime.utc(thursday.year)).inDays;
  return (thursday.year, dayOfYear ~/ DateTime.daysPerWeek + 1);
}

/// Every selectable period of one kind, grouped by its (ISO) year, oldest
/// first.
class _PeriodsByYear {
  const _PeriodsByYear(this.years, this.periods);

  factory _PeriodsByYear.of(StatsPeriodLimits limits, StatsPeriodKind kind) {
    final last = limits.latest(kind);
    final byYear = <int, List<StatsPeriod>>{};
    for (
      var p = limits.earliest(kind);
      !p.anchor.isAfter(last.anchor);
      p = p.shifted(1)
    ) {
      byYear.putIfAbsent(yearOf(p), () => []).add(p);
    }
    final years = byYear.keys.toList()..sort();
    return _PeriodsByYear(years, [for (final y in years) byYear[y]!]);
  }

  final List<int> years;
  final List<List<StatsPeriod>> periods;

  static int yearOf(StatsPeriod p) =>
      p.kind == StatsPeriodKind.week ? _isoWeek(p.anchor).$1 : p.anchor.year;

  StatsPeriod shown(StatsPeriod p) {
    if (p.kind == StatsPeriodKind.year) {
      return periods[yearIndexOf(p)].single;
    }
    return periods[yearIndexOf(p)].contains(p) ? p : inYear(yearIndexOf(p), p);
  }

  int yearIndexOf(StatsPeriod p) {
    final year = yearOf(p);
    final i = years.indexOf(year);
    if (i >= 0) return i;
    return year > years.last ? years.length - 1 : 0;
  }

  /// The period of year [yearIndex] closest to [p] by its number in the year
  /// (week or month), so turning the year keeps "March" or "W12".
  StatsPeriod inYear(int yearIndex, StatsPeriod p) {
    final list = periods[yearIndex];
    int number(StatsPeriod x) =>
        x.kind == StatsPeriodKind.week ? _isoWeek(x.anchor).$2 : x.anchor.month;
    final wanted = number(p);
    for (final x in list) {
      if (number(x) >= wanted) return x;
    }
    return list.last;
  }
}

class _StatsPeriodWheels extends StatelessWidget {
  const _StatsPeriodWheels({
    required this.groups,
    required this.period,
    required this.locale,
    required this.onChanged,
  });

  final _PeriodsByYear groups;
  final StatsPeriod period;
  final String locale;
  final ValueChanged<StatsPeriod> onChanged;

  String _label(StatsPeriod p, AppLocalizations l10n) {
    if (p.kind == StatsPeriodKind.month) {
      return DateFormat.MMMM(locale).format(p.anchor);
    }
    final end = DateTime(p.anchor.year, p.anchor.month, p.anchor.day + 6);
    final day = DateFormat.MMMd(locale);
    return l10n.statsWeekRow(
      _isoWeek(p.anchor).$2,
      '${day.format(p.anchor)} – ${day.format(end)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final yearIndex = groups.yearIndexOf(period);
    WheelColumn yearColumn({int flex = 1}) => WheelColumn(
      flex: flex,
      semanticLabel: l10n.a11yWheelYear,
      itemCount: groups.years.length,
      selected: yearIndex,
      label: (i) => '${groups.years[i]}',
      onChanged: (i) => onChanged(
        period.kind == StatsPeriodKind.year
            ? groups.periods[i].single
            : groups.inYear(i, period),
      ),
    );
    if (period.kind == StatsPeriodKind.year) {
      return WheelPicker(columns: [yearColumn()]);
    }
    final inYear = groups.periods[yearIndex];
    final index = inYear.indexOf(period);
    return WheelPicker(
      columns: [
        WheelColumn(
          flex: 3,
          semanticLabel: period.kind == StatsPeriodKind.week
              ? l10n.a11yWheelWeek
              : l10n.a11yWheelMonth,
          // Another year's rows: rebuilt on the kept month, not scrolled.
          rows: yearIndex,
          itemCount: inYear.length,
          selected: index,
          label: (i) => _label(inYear[i], l10n),
          onChanged: (i) => onChanged(inYear[i]),
        ),
        yearColumn(flex: period.kind == StatsPeriodKind.week ? 1 : 2),
      ],
    );
  }
}
