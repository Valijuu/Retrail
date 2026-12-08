import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/stats_period.dart';

StatsPeriod week(DateTime day) =>
    StatsPeriod.containing(StatsPeriodKind.week, day);
StatsPeriod month(DateTime day) =>
    StatsPeriod.containing(StatsPeriodKind.month, day);
StatsPeriod year(DateTime day) =>
    StatsPeriod.containing(StatsPeriodKind.year, day);

DateTime endOf(StatsPeriod p) =>
    DateTime.fromMillisecondsSinceEpoch(p.bounds!.$2);
DateTime startOf(StatsPeriod p) =>
    DateTime.fromMillisecondsSinceEpoch(p.bounds!.$1);

void main() {
  group('StatsPeriod bounds', () {
    test('week starts on Monday and ends Sunday 23:59:59.999', () {
      final p = week(DateTime(2026, 12, 9)); // Wednesday
      expect(startOf(p), DateTime(2026, 12, 7));
      expect(endOf(p), DateTime(2026, 12, 13, 23, 59, 59, 999));
    });

    test('a Sunday belongs to the week that started on Monday', () {
      expect(startOf(week(DateTime(2026, 12, 13, 22))), DateTime(2026, 12, 7));
    });

    test('week of 2026-03-30 ends 2026-04-05 across a month change', () {
      final p = week(DateTime(2026, 4, 2));
      expect(startOf(p), DateTime(2026, 3, 30));
      expect(endOf(p), DateTime(2026, 4, 5, 23, 59, 59, 999));
    });

    test('month covers the first to the last day of that month', () {
      final p = month(DateTime(2026, 2, 14));
      expect(startOf(p), DateTime(2026, 2));
      expect(endOf(p), DateTime(2026, 2, 28, 23, 59, 59, 999));
    });

    test('year covers January 1 to December 31', () {
      final p = year(DateTime(2026, 6, 1));
      expect(startOf(p), DateTime(2026));
      expect(endOf(p), DateTime(2026, 12, 31, 23, 59, 59, 999));
    });

    test('all has no bounds of its own', () {
      final p = StatsPeriod.containing(
        StatsPeriodKind.all,
        DateTime(2026, 6, 1),
      );
      expect(p.bounds, isNull);
    });

    test('a week over a DST change still spans seven calendar days', () {
      // 2026-03-29 is the European DST change (harmless elsewhere).
      final p = week(DateTime(2026, 3, 29));
      final days = endOf(p).difference(startOf(p)).inHours;
      expect(p.days, hasLength(7));
      expect(p.days.first, DateTime(2026, 3, 23));
      expect(p.days.last, DateTime(2026, 3, 29));
      expect(days, inInclusiveRange(166, 168));
    });
  });

  group('StatsPeriod paging', () {
    test('shifting moves one unit for week, month and year', () {
      expect(
        week(DateTime(2026, 12, 9)).shifted(-1).anchor,
        DateTime(2026, 11, 30),
      );
      expect(month(DateTime(2026, 12, 9)).shifted(1).anchor, DateTime(2027));
      expect(year(DateTime(2026, 12, 9)).shifted(-1).anchor, DateTime(2025));
    });

    test('previous across a year end goes to December', () {
      expect(
        month(DateTime(2026, 1, 15)).shifted(-1).anchor,
        DateTime(2025, 12),
      );
    });

    test('all has neither previous nor next', () {
      final limits = StatsPeriodLimits(
        now: DateTime(2026, 12, 9),
        oldestRide: DateTime(2020, 1, 1),
      );
      final all = StatsPeriod.containing(
        StatsPeriodKind.all,
        DateTime(2026, 12, 9),
      );
      expect(limits.previous(all), isNull);
      expect(limits.next(all), isNull);
    });
  });

  group('StatsPeriod switching the kind', () {
    test('week of 2025-03-10 switched to year shows 2025', () {
      final p = week(DateTime(2025, 3, 12)).withKind(StatsPeriodKind.year);
      expect(p.anchor, DateTime(2025));
    });

    test('week switched to month shows the month of its first day', () {
      // Week 2026-03-30 .. 04-05 starts in March.
      final p = week(DateTime(2026, 4, 2)).withKind(StatsPeriodKind.month);
      expect(p.anchor, DateTime(2026, 3));
    });

    test('month switched to week shows the week holding the first day', () {
      // 2026-04-01 is a Wednesday; its week starts 2026-03-30.
      final p = month(DateTime(2026, 4, 20)).withKind(StatsPeriodKind.week);
      expect(p.anchor, DateTime(2026, 3, 30));
    });

    test('week to all and back to month keeps the month', () {
      final p = week(
        DateTime(2026, 5, 13),
      ).withKind(StatsPeriodKind.all).withKind(StatsPeriodKind.month);
      expect(p.anchor, DateTime(2026, 5));
    });
  });

  group('StatsPeriod limits', () {
    final now = DateTime(2026, 4, 15);

    test('earliest is the period of the oldest ride', () {
      final limits = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2026, 3, 9),
      );
      expect(limits.earliest(StatsPeriodKind.month).anchor, DateTime(2026, 3));
    });

    test('previous stops at the earliest period (oldest ride March)', () {
      final limits = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2026, 3, 9),
      );
      final april = month(now);
      final march = limits.previous(april)!;
      expect(march.anchor, DateTime(2026, 3));
      expect(limits.previous(march), isNull);
    });

    test('next is unavailable at the current period', () {
      final limits = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2026, 3, 9),
      );
      expect(limits.next(month(now)), isNull);
      expect(
        limits.next(month(DateTime(2026, 3, 9)))!.anchor,
        DateTime(2026, 4),
      );
    });

    test('a ride dated next week makes that week the latest', () {
      final next = DateTime(2026, 4, 22);
      final limits = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2026, 4, 1),
        newestRide: next,
      );
      expect(limits.latest(StatsPeriodKind.week), week(next));
      expect(limits.next(week(now)), week(next));
      expect(limits.next(week(next)), isNull);
    });

    test('with no ride both previous and next are unavailable', () {
      final limits = StatsPeriodLimits(now: now);
      expect(limits.previous(month(now)), isNull);
      expect(limits.next(month(now)), isNull);
    });
  });

  group('StatsPeriod picker list', () {
    final now = DateTime(2026, 12, 9);
    final longAgo = DateTime(2015, 1, 1);

    test('weeks list the last 52 weeks newest first', () {
      final list = StatsPeriodLimits(
        now: now,
        oldestRide: longAgo,
      ).picker(StatsPeriodKind.week);
      expect(list, hasLength(52));
      expect(list.first, week(now));
      expect(list.last, week(now).shifted(-51));
    });

    test('months list the last 24 months newest first', () {
      final list = StatsPeriodLimits(
        now: now,
        oldestRide: longAgo,
      ).picker(StatsPeriodKind.month);
      expect(list, hasLength(24));
      expect(list.first, month(now));
      expect(list.last.anchor, DateTime(2025));
    });

    test('years list every year from the latest back to the earliest', () {
      final list = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2024, 6, 1),
      ).picker(StatsPeriodKind.year);
      expect(list.map((p) => p.anchor.year), [2026, 2025, 2024]);
    });

    test('the list stops at the earliest period', () {
      final list = StatsPeriodLimits(
        now: now,
        oldestRide: DateTime(2026, 10, 3),
      ).picker(StatsPeriodKind.month);
      expect(list.map((p) => p.anchor.month), [12, 11, 10]);
    });

    test('all has no picker', () {
      final list = StatsPeriodLimits(
        now: now,
        oldestRide: longAgo,
      ).picker(StatsPeriodKind.all);
      expect(list, isEmpty);
    });
  });
}
