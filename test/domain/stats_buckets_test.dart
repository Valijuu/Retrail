import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart' show Ride;
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/stats_buckets.dart';
import 'package:retrail/domain/stats_period.dart';

import 'domain_test_helpers.dart';

const wheels = ActivitySelection.group(ActivityGroup.wheels);
const snow = ActivitySelection.group(ActivityGroup.snow);

Ride ride(
  DateTime start, {
  String typ = 'LONGBOARD',
  double km = 1,
  double? descent,
  Duration length = const Duration(hours: 1),
  bool finished = true,
  int id = 1,
}) => buildRide(
  rideId: id,
  typ: typ,
  startTime: start.millisecondsSinceEpoch,
  endTime: finished ? start.add(length).millisecondsSinceEpoch : null,
  date: start.millisecondsSinceEpoch,
  distanceMetres: km * 1000,
  durationMs: length.inMilliseconds,
  avgSpeedKmh: km / (length.inMilliseconds / 3600000),
  maxSpeedKmh: 10,
  descentM: descent,
);

StatsBuckets build(
  List<Ride> rides,
  StatsPeriod period, {
  ActivitySelection selection = wheels,
  DateTime? now,
}) => buildBuckets(
  rides: rides,
  period: period,
  selection: selection,
  now: now ?? DateTime(2026, 12, 9),
);

StatsPeriod periodOf(StatsPeriodKind kind, DateTime day) =>
    StatsPeriod.containing(kind, day);

void main() {
  group('bucket shape', () {
    test('a week has seven day buckets, Monday first', () {
      final b = build(
        [],
        periodOf(StatsPeriodKind.week, DateTime(2026, 12, 9)),
      );
      expect(b.buckets, hasLength(7));
      expect(b.buckets.first.start, DateTime(2026, 12, 7));
      expect(b.buckets.last.start, DateTime(2026, 12, 13));
    });

    test('a month without rides still has 31 buckets, all 0 (March)', () {
      final b = build(
        [],
        periodOf(StatsPeriodKind.month, DateTime(2026, 3, 5)),
      );
      expect(b.buckets, hasLength(31));
      expect(b.buckets.every((x) => x.value == 0), isTrue);
    });

    test('a year has twelve month buckets', () {
      final b = build([], periodOf(StatsPeriodKind.year, DateTime(2026, 5, 5)));
      expect(
        b.buckets.map((x) => x.start.month),
        List.generate(12, (i) => i + 1),
      );
    });

    test('all with rides only in 2026 has twelve month buckets of 2026', () {
      final b = build([
        ride(DateTime(2026, 2, 3)),
      ], periodOf(StatsPeriodKind.all, DateTime(2026, 12, 9)));
      expect(b.buckets, hasLength(12));
      expect(b.buckets.first.start, DateTime(2026));
    });

    test('all with rides in 2024 and 2026 has three year buckets', () {
      final b = build([
        ride(DateTime(2024, 5, 1)),
        ride(DateTime(2026, 1, 1), id: 2),
      ], periodOf(StatsPeriodKind.all, DateTime(2026, 12, 9)));
      expect(b.buckets.map((x) => x.start.year), [2024, 2025, 2026]);
      expect(b.buckets[1].value, 0);
    });

    test('all with rides only in 2025, now 2026: two buckets', () {
      final b = build([
        ride(DateTime(2025, 5, 1)),
      ], periodOf(StatsPeriodKind.all, DateTime(2026, 12, 9)));
      expect(b.buckets.map((x) => x.start.year), [2025, 2026]);
    });
  });

  group('bucket assignment', () {
    final week = periodOf(StatsPeriodKind.week, DateTime(2026, 12, 9));

    test('a Sunday ride sits in the seventh bucket', () {
      final b = build([ride(DateTime(2026, 12, 13, 10), km: 4)], week);
      expect(b.buckets[6].value, 4);
    });

    test('a ride over midnight stays on its start day', () {
      final b = build([
        ride(
          DateTime(2026, 12, 13, 23, 30),
          length: const Duration(hours: 1),
          km: 3,
        ),
      ], week);
      expect(b.buckets[6].value, 3);
      expect(b.buckets.take(6).every((x) => x.value == 0), isTrue);
    });

    test('31 December 23:50 belongs to December of the old year', () {
      final b = build([
        ride(DateTime(2025, 12, 31, 23, 50), km: 2),
      ], periodOf(StatsPeriodKind.year, DateTime(2025, 6, 1)));
      expect(b.buckets[11].value, 2);
    });

    test('an unfinished ride is not counted', () {
      final b = build([ride(DateTime(2026, 12, 9), finished: false)], week);
      expect(b.stats.rideCount, 0);
      expect(b.total, 0);
    });

    test('rides outside the period are ignored', () {
      final b = build([ride(DateTime(2026, 11, 20))], week);
      expect(b.stats.rideCount, 0);
    });
  });

  group('figures', () {
    final week = periodOf(StatsPeriodKind.week, DateTime(2026, 12, 9));

    test('snow rides never count as kilometres', () {
      final rides = [
        ride(DateTime(2026, 12, 8), km: 10),
        ride(DateTime(2026, 12, 9), typ: 'SKI', km: 8, descent: 500, id: 2),
      ];
      expect(build(rides, week).total, 10);
      expect(build(rides, week).stats.rideCount, 1);
    });

    test('snow sums the stored descent in metres', () {
      final rides = [
        ride(DateTime(2026, 12, 8), typ: 'SKI', descent: 400),
        ride(DateTime(2026, 12, 8, 14), typ: 'SNOWBOARD', descent: 250, id: 2),
      ];
      final b = build(rides, week, selection: snow);
      expect(b.total, 650);
      expect(b.buckets[1].value, 650);
      expect(b.withoutElevation, 0);
    });

    test('old snow rides without descent are flagged', () {
      final rides = [
        for (var i = 0; i < 3; i++)
          ride(DateTime(2026, 12, 8 + i), typ: 'SKI', id: i + 1),
      ];
      final b = build(rides, week, selection: snow);
      expect(b.total, 0);
      expect(b.withoutElevation, 3);
    });

    test('wheels rides never report missing elevation', () {
      expect(build([ride(DateTime(2026, 12, 8))], week).withoutElevation, 0);
    });

    test('a single type counts only its own rides with its group figure', () {
      final rides = [
        ride(DateTime(2026, 12, 8), km: 5),
        ride(DateTime(2026, 12, 9), typ: 'SKATEBOARD', km: 7, id: 2),
      ];
      final b = build(
        rides,
        week,
        selection: const ActivitySelection.type(ActivityType.skateboard),
      );
      expect(b.total, 7);
    });

    test('totals use aggregateStats over the same rides', () {
      final rides = [
        ride(DateTime(2026, 12, 8), km: 10),
        ride(DateTime(2026, 12, 9), km: 20, id: 2),
      ];
      final b = build(rides, week);
      expect(b.stats.rideCount, 2);
      expect(b.stats.totalKm, 30);
      expect(b.stats.totalDurationSeconds, 7200);
      expect(b.stats.avgSpeedKmh, closeTo(15, 1e-9));
    });
  });

  group('unit and current bar', () {
    test('week bars are days and today is accented', () {
      final b = build(
        [],
        periodOf(StatsPeriodKind.week, DateTime(2026, 12, 9)),
      );
      expect(b.unit, BucketUnit.day);
      expect(b.currentIndex, 2); // Wednesday
    });

    test('a past week has no current bar', () {
      final b = build(
        [],
        periodOf(StatsPeriodKind.week, DateTime(2026, 11, 9)),
      );
      expect(b.currentIndex, isNull);
    });

    test('year bars are months, all over several years are years', () {
      expect(
        build([], periodOf(StatsPeriodKind.year, DateTime(2026))).unit,
        BucketUnit.month,
      );
      final all = build([
        ride(DateTime(2024, 5, 1)),
      ], periodOf(StatsPeriodKind.all, DateTime(2026, 12, 9)));
      expect(all.unit, BucketUnit.year);
      expect(all.currentIndex, 2);
    });

    test('all within one year has month bars', () {
      final all = build([
        ride(DateTime(2026, 5, 1)),
      ], periodOf(StatsPeriodKind.all, DateTime(2026, 12, 9)));
      expect(all.unit, BucketUnit.month);
      expect(all.currentIndex, 11);
    });
  });

  group('best bucket', () {
    final week = periodOf(StatsPeriodKind.week, DateTime(2026, 12, 9));

    test('is the highest bucket, the earliest on a tie', () {
      final rides = [
        ride(DateTime(2026, 12, 9), km: 5),
        ride(DateTime(2026, 12, 11), km: 5, id: 2),
        ride(DateTime(2026, 12, 8), km: 2, id: 3),
      ];
      expect(build(rides, week).bestIndex, 2);
    });

    test('is none when the total is 0', () {
      expect(build([], week).bestIndex, isNull);
    });
  });
}
