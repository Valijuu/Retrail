import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme_context.dart';
import 'wheel_picker.dart';

/// The period of the History and saved-route filters: one [year] (null = every
/// year) and the months [from] to [to] (1-12, inclusive) (#203).
@immutable
class MonthPeriod {
  const MonthPeriod({
    this.year,
    this.from = DateTime.january,
    this.to = DateTime.december,
  }) : assert(from <= to);

  /// A filter's period, where a missing month means the end of the year.
  factory MonthPeriod.ofFilter({int? year, int? monthFrom, int? monthTo}) {
    final from = monthFrom ?? DateTime.january;
    final to = monthTo ?? DateTime.december;
    return MonthPeriod(year: year, from: from, to: to < from ? from : to);
  }

  final int? year;
  final int from;
  final int to;

  /// The start month as the filter stores it: null for January.
  int? get monthFrom => from == DateTime.january ? null : from;

  /// The end month as the filter stores it: null for December.
  int? get monthTo => to == DateTime.december ? null : to;

  bool get coversWholeYear =>
      from == DateTime.january && to == DateTime.december;

  MonthPeriod withYear(int? year) =>
      MonthPeriod(year: year, from: from, to: to);

  /// A start after the end carries the end along.
  MonthPeriod withFrom(int month) =>
      MonthPeriod(year: year, from: month, to: month > to ? month : to);

  /// An end before the start carries the start along.
  MonthPeriod withTo(int month) =>
      MonthPeriod(year: year, from: month < from ? month : from, to: month);

  @override
  bool operator ==(Object other) =>
      other is MonthPeriod &&
      other.year == year &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(year, from, to);
}

String _month(int month, String locale) =>
    DateFormat.MMMM(locale).format(DateTime(2000, month));

/// The period row's text: "All years", "2026", "March – August 2026",
/// "March – August, every year".
String monthPeriodLabel(MonthPeriod p, AppLocalizations l10n, String locale) {
  final year = p.year;
  if (p.coversWholeYear) return year == null ? l10n.historyYearAll : '$year';
  final months = p.from == p.to
      ? _month(p.from, locale)
      : '${_month(p.from, locale)} – ${_month(p.to, locale)}';
  return year == null ? l10n.historyPeriodEveryYear(months) : '$months $year';
}

/// Opens the period wheels: the tiles From and To over the columns Month |
/// Year, "All" first in the year column. Returns the period on Confirm only.
/// [years] are the years to offer, in any order; [initial]'s year is added.
Future<MonthPeriod?> showMonthPeriodSheet(
  BuildContext context, {
  required MonthPeriod initial,
  required List<int> years,
  required String locale,
}) async {
  final l10n = AppLocalizations.of(context);
  final yearItems = <int?>[
    null,
    ...({...years, ?initial.year}.toList()..sort()),
  ];
  final draft = await showWheelSheet<_Draft>(
    context: context,
    title: l10n.choosePeriod,
    initial: _Draft(initial, editingTo: false),
    builder: (context, draft, onChanged) => _PeriodWheels(
      draft: draft,
      yearItems: yearItems,
      locale: locale,
      onChanged: onChanged,
    ),
  );
  return draft?.period;
}

class _Draft {
  const _Draft(this.period, {required this.editingTo});
  final MonthPeriod period;
  final bool editingTo;

  _Draft copyWith({MonthPeriod? period, bool? editingTo}) =>
      _Draft(period ?? this.period, editingTo: editingTo ?? this.editingTo);
}

class _PeriodWheels extends StatelessWidget {
  const _PeriodWheels({
    required this.draft,
    required this.yearItems,
    required this.locale,
    required this.onChanged,
  });

  final _Draft draft;
  final List<int?> yearItems;
  final String locale;
  final ValueChanged<_Draft> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final period = draft.period;
    final month = draft.editingTo ? period.to : period.from;
    final yearText = period.year?.toString() ?? l10n.historyYearAll;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Tile(
                label: l10n.historyMonthFromLabel,
                caption: yearText,
                value: _month(period.from, locale),
                selected: !draft.editingTo,
                onTap: () => onChanged(draft.copyWith(editingTo: false)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Tile(
                label: l10n.historyMonthToLabel,
                caption: yearText,
                value: _month(period.to, locale),
                selected: draft.editingTo,
                onTap: () => onChanged(draft.copyWith(editingTo: true)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        WheelPicker(
          columns: [
            WheelColumn(
              flex: 3,
              semanticLabel: l10n.a11yWheelMonth,
              itemCount: DateTime.monthsPerYear,
              selected: month - 1,
              label: (i) => _month(i + 1, locale),
              onChanged: (i) => onChanged(
                draft.copyWith(
                  period: draft.editingTo
                      ? period.withTo(i + 1)
                      : period.withFrom(i + 1),
                ),
              ),
            ),
            WheelColumn(
              flex: 2,
              semanticLabel: l10n.a11yWheelYear,
              itemCount: yearItems.length,
              selected: yearItems.indexOf(period.year),
              label: (i) =>
                  yearItems[i]?.toString() ?? l10n.historyYearAllShort,
              onChanged: (i) => onChanged(
                draft.copyWith(period: period.withYear(yearItems[i])),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One of the From/To tiles: filled in the primary colour while its month is
/// on the wheel, like the start and end tiles of a date range picker.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.caption,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String caption;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final ink = selected ? colors.onPrimary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $value, $caption',
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.primary : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Column(
              children: [
                Text(
                  '$label · $caption',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: ink),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: text.titleLarge?.copyWith(
                      color: selected ? colors.onPrimary : colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
