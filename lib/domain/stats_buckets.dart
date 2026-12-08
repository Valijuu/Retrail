import '../data/db/app_database.dart' show Ride;
import 'activity_group.dart';
import 'ride_stats.dart';
import 'stats_aggregation.dart';
import 'stats_period.dart';

/// One bar of the statistics chart: the day, month or year it starts on.
class StatsBucket {
  const StatsBucket(this.start, this.value);

  final DateTime start;
  final double value;
}

/// Bars, figure and totals of one period and selection.
/// What one bar stands for.
enum BucketUnit { day, month, year }

class StatsBuckets {
  const StatsBuckets({
    required this.buckets,
    required this.total,
    required this.withoutElevation,
    required this.bestIndex,
    required this.stats,
    required this.unit,
    required this.currentIndex,
  });

  final List<StatsBucket> buckets;

  /// Sum of the bars: km for Wheels, descent metres for Snow.
  final double total;

  /// Snow rides of the period with no stored descent (counted as `0`).
  final int withoutElevation;

  /// The highest bar, the earliest on a tie; null when [total] is `0`.
  final int? bestIndex;

  /// Rides, Ø speed and duration of the same rides.
  final WeeklyStats stats;

  /// Whether a bar is a day, a month or a year.
  final BucketUnit unit;

  /// The bar holding today (the injected now), or null when the period does
  /// not hold it.
  final int? currentIndex;
}

DateTime? _rideDay(Ride ride) {
  final ms = ride.date ?? ride.startTime;
  if (ms == null) return null;
  final time = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(time.year, time.month, time.day);
}

const _metresPerKilometre = 1000.0;

double _figure(Ride ride, ActivityGroup group) => switch (group) {
  ActivityGroup.wheels =>
    (storedRideStats(ride) ?? statsWithoutTrackpoints(ride)).distanceMetres /
        _metresPerKilometre,
  ActivityGroup.snow => ride.descentM ?? 0.0,
};

/// Splits the finished rides of [selection] over the bars of [period], from
/// the values stored with each ride; a ride counts whole on the calendar day it
/// starts.
StatsBuckets buildBuckets({
  required List<Ride> rides,
  required StatsPeriod period,
  required ActivitySelection selection,
  required DateTime now,
}) {
  final days = <Ride, DateTime>{};
  for (final ride in rides) {
    final day = _rideDay(ride);
    if (ride.endTime == null || day == null) continue;
    if (!selection.matches(ride.typ)) continue;
    days[ride] = day;
  }

  final axis = _axisFor(period, days.values, now);
  final starts = axis.starts;
  final bounds = period.bounds;
  final inPeriod = [
    for (final entry in days.entries)
      if (bounds == null ||
          (entry.value.millisecondsSinceEpoch >= bounds.$1 &&
              entry.value.millisecondsSinceEpoch <= bounds.$2))
        entry.key,
  ];

  final group = selection.group;
  final values = List<double>.filled(starts.length, 0);
  var withoutElevation = 0;
  for (final ride in inPeriod) {
    final index = axis.indexOf(days[ride]!);
    values[index] += _figure(ride, group);
    if (group == ActivityGroup.snow && ride.descentM == null) {
      withoutElevation++;
    }
  }

  final total = values.fold<double>(0, (sum, v) => sum + v);
  return StatsBuckets(
    buckets: [
      for (var i = 0; i < starts.length; i++) StatsBucket(starts[i], values[i]),
    ],
    total: total,
    withoutElevation: withoutElevation,
    bestIndex: total > 0 ? _firstMaxIndex(values) : null,
    stats: aggregateStats(inPeriod),
    unit: axis.unit,
    currentIndex: axis.indexOfOrNull(DateTime(now.year, now.month, now.day)),
  );
}

/// The bar starts of a chart and the rule that puts a ride day on its bar, so
/// the two can never disagree.
class _BucketAxis {
  _BucketAxis(this.starts, this.unit)
    : _indexByStart = {for (var i = 0; i < starts.length; i++) starts[i]: i};

  final List<DateTime> starts;
  final BucketUnit unit;
  final Map<DateTime, int> _indexByStart;

  DateTime _startOf(DateTime day) => switch (unit) {
    BucketUnit.day => day,
    BucketUnit.month => DateTime(day.year, day.month),
    BucketUnit.year => DateTime(day.year),
  };

  int indexOf(DateTime day) => _indexByStart[_startOf(day)]!;

  int? indexOfOrNull(DateTime day) => _indexByStart[_startOf(day)];
}

_BucketAxis _monthsOf(int year) => _BucketAxis([
  for (var m = DateTime.january; m <= DateTime.december; m++) DateTime(year, m),
], BucketUnit.month);

_BucketAxis _axisFor(
  StatsPeriod period,
  Iterable<DateTime> rideDays,
  DateTime now,
) {
  switch (period.kind) {
    case StatsPeriodKind.week:
    case StatsPeriodKind.month:
      return _BucketAxis(period.days, BucketUnit.day);
    case StatsPeriodKind.year:
      return _monthsOf(period.anchor.year);
    case StatsPeriodKind.all:
      final years = [now.year, ...rideDays.map((d) => d.year)]..sort();
      final first = years.first;
      final last = years.last;
      if (first == last) return _monthsOf(first);
      return _BucketAxis([
        for (var y = first; y <= last; y++) DateTime(y),
      ], BucketUnit.year);
  }
}

int _firstMaxIndex(List<double> values) {
  var best = 0;
  for (var i = 1; i < values.length; i++) {
    if (values[i] > values[best]) best = i;
  }
  return best;
}
