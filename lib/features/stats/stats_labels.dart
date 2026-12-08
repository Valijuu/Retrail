import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../../domain/activity_group.dart';
import '../../domain/formatters.dart';
import '../../domain/stats_buckets.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/activity_type_ui.dart';

const _bigNumberNoDecimalsFrom = 100;
const _wholeHoursFrom = 100;
const _secondsPerHour = 3600;

/// The title between the paging arrows: "7 – 13 Dec", "December 2026", "2026".
String periodTitle(StatsPeriod p, AppLocalizations l10n, String locale) {
  switch (p.kind) {
    case StatsPeriodKind.week:
      // Calendar arithmetic, not 24 h steps: a DST week has a 23 h day.
      final end = DateTime(p.anchor.year, p.anchor.month, p.anchor.day + 6);
      return '${DateFormat.MMMd(locale).format(p.anchor)} – '
          '${DateFormat.yMMMd(locale).format(end)}';
    case StatsPeriodKind.month:
      return DateFormat.yMMMM(locale).format(p.anchor);
    case StatsPeriodKind.year:
      return DateFormat.y(locale).format(p.anchor);
    case StatsPeriodKind.all:
      return l10n.statsAllPeriods;
  }
}

/// The label of one bar: a week day as `Mo`, a month day as its number, a
/// month as its abbreviation, a year as the year.
String bucketLabel(
  StatsBucket b,
  StatsPeriodKind kind,
  BucketUnit unit,
  String locale,
) => switch (unit) {
  BucketUnit.day =>
    kind == StatsPeriodKind.week
        ? DateFormat.E(locale).format(b.start).replaceAll('.', '')
        : '${b.start.day}',
  BucketUnit.month => DateFormat.MMM(
    locale,
  ).format(b.start).replaceAll('.', ''),
  BucketUnit.year => '${b.start.year}',
};

/// The big number's text: km with one decimal, or whole metres of descent;
/// from 100 on no decimals.
String figureText(double value, ActivityGroup group, String locale) {
  String grouped(int decimals) => NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: decimals,
  ).format(value);
  if (group == ActivityGroup.snow) return '${grouped(0)} m ↓';
  return '${grouped(value >= _bigNumberNoDecimalsFrom ? 0 : 1)} km';
}

/// Durations of 100 h or more show whole hours.
String durationText(int seconds) => seconds >= _wholeHoursFrom * _secondsPerHour
    ? '${seconds ~/ _secondsPerHour} h'
    : formatDuration(seconds * 1000);

String selectionLabel(ActivitySelection s, AppLocalizations l10n) {
  if (s.type != null) return s.type!.label(l10n);
  return s.group == ActivityGroup.wheels
      ? l10n.statsGroupWheels
      : l10n.statsGroupSnow;
}

/// The group's own name ("Wheels", "Snow"), as a section title and on Home.
String groupName(ActivityGroup group, AppLocalizations l10n) =>
    group == ActivityGroup.wheels
    ? l10n.statsSectionWheels
    : l10n.statsSectionSnow;

/// The icon of a whole group: four wheels for Skate (drawn for the app,
/// `group_wheels.svg`), a snowflake for Snow. A single type has its own glyph,
/// so no icon repeats (#198).
Widget groupIcon(ActivityGroup group, {double size = 24, Color? color}) =>
    group == ActivityGroup.snow
    ? Icon(Icons.ac_unit, size: size, color: color)
    : Builder(
        builder: (context) {
          final tint = color ?? IconTheme.of(context).color;
          return SvgPicture.asset(
            'assets/icons/activity/group_wheels.svg',
            width: size,
            height: size,
            colorFilter: tint == null
                ? null
                : ColorFilter.mode(tint, BlendMode.srcIn),
          );
        },
      );

/// The icon of a selection: the glyph of a single type, else its group's icon.
Widget selectionIcon(ActivitySelection s, {double size = 24, Color? color}) =>
    s.type != null
    ? s.type!.glyph(size: size, color: color)
    : groupIcon(s.group, size: size, color: color);

/// What Home calls the selection: the single sport, else its group.
String selectionShortName(ActivitySelection s, AppLocalizations l10n) =>
    s.type != null ? s.type!.label(l10n) : groupName(s.group, l10n);
