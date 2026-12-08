import 'time_bounds.dart';

enum StatsPeriodKind { week, month, year, all }

const _daysInWeek = DateTime.daysPerWeek;

/// A period of the statistics screen: a [kind] and the local first day of the
/// period as [anchor]. `all` keeps the day it was entered from, so switching
/// back from it lands where the rider came from.
class StatsPeriod {
  const StatsPeriod._(this.kind, this.anchor);

  factory StatsPeriod.containing(StatsPeriodKind kind, DateTime moment) {
    final day = DateTime(moment.year, moment.month, moment.day);
    return switch (kind) {
      StatsPeriodKind.week => StatsPeriod._(
        kind,
        DateTime(
          day.year,
          day.month,
          day.day - (day.weekday - DateTime.monday),
        ),
      ),
      StatsPeriodKind.month => StatsPeriod._(
        kind,
        DateTime(day.year, day.month),
      ),
      StatsPeriodKind.year => StatsPeriod._(kind, DateTime(day.year)),
      StatsPeriodKind.all => StatsPeriod._(kind, day),
    };
  }

  final StatsPeriodKind kind;
  final DateTime anchor;

  /// Inclusive local bounds, or null for `all`.
  Bounds? get bounds {
    if (kind == StatsPeriodKind.all) return null;
    return (
      anchor.millisecondsSinceEpoch,
      shifted(1).anchor.millisecondsSinceEpoch - 1,
    );
  }

  /// The calendar days of a week or month period, in order.
  List<DateTime> get days {
    final next = shifted(1).anchor;
    final result = <DateTime>[];
    for (
      var d = anchor;
      d.isBefore(next);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      result.add(d);
    }
    return result;
  }

  StatsPeriod shifted(int units) => switch (kind) {
    StatsPeriodKind.week => StatsPeriod._(
      kind,
      DateTime(anchor.year, anchor.month, anchor.day + _daysInWeek * units),
    ),
    StatsPeriodKind.month => StatsPeriod._(
      kind,
      DateTime(anchor.year, anchor.month + units),
    ),
    StatsPeriodKind.year => StatsPeriod._(kind, DateTime(anchor.year + units)),
    StatsPeriodKind.all => this,
  };

  StatsPeriod withKind(StatsPeriodKind other) =>
      StatsPeriod.containing(other, anchor);

  @override
  bool operator ==(Object other) =>
      other is StatsPeriod && other.kind == kind && other.anchor == anchor;

  @override
  int get hashCode => Object.hash(kind, anchor);
}

/// How far a rider can page: from the oldest ride's period to the later of the
/// current period and the newest ride's period.
class StatsPeriodLimits {
  const StatsPeriodLimits({
    required this.now,
    this.oldestRide,
    this.newestRide,
  });

  final DateTime now;
  final DateTime? oldestRide;
  final DateTime? newestRide;

  static const _weeksInPicker = 52;
  static const _monthsInPicker = 24;

  StatsPeriod earliest(StatsPeriodKind kind) =>
      StatsPeriod.containing(kind, oldestRide ?? now);

  StatsPeriod latest(StatsPeriodKind kind) {
    final current = StatsPeriod.containing(kind, now);
    final newest = newestRide;
    if (newest == null) return current;
    final ofNewest = StatsPeriod.containing(kind, newest);
    return ofNewest.anchor.isAfter(current.anchor) ? ofNewest : current;
  }

  StatsPeriod? previous(StatsPeriod period) {
    if (period.kind == StatsPeriodKind.all) return null;
    if (!period.anchor.isAfter(earliest(period.kind).anchor)) return null;
    return period.shifted(-1);
  }

  StatsPeriod? next(StatsPeriod period) {
    if (period.kind == StatsPeriodKind.all) return null;
    if (!period.anchor.isBefore(latest(period.kind).anchor)) return null;
    return period.shifted(1);
  }

  /// Periods to pick from, newest first, down to the earliest.
  List<StatsPeriod> picker(StatsPeriodKind kind) {
    final max = switch (kind) {
      StatsPeriodKind.week => _weeksInPicker,
      StatsPeriodKind.month => _monthsInPicker,
      StatsPeriodKind.year => null,
      StatsPeriodKind.all => 0,
    };
    final result = <StatsPeriod>[];
    var current = latest(kind);
    final stop = earliest(kind).anchor;
    while (current.kind != StatsPeriodKind.all &&
        !current.anchor.isBefore(stop) &&
        (max == null || result.length < max)) {
      result.add(current);
      current = current.shifted(-1);
    }
    return result;
  }
}
