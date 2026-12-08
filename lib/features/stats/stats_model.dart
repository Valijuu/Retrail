import '../../data/db/app_database.dart' show Ride;
import '../../domain/activity_group.dart';
import '../../domain/stats_buckets.dart';
import '../../domain/stats_period.dart';

/// What the rider has chosen on the statistics screen. A null [selection] means
/// the default of [group], and without a group of the newest ride.
class StatsView {
  const StatsView({required this.period, this.selection, this.group});

  final StatsPeriod period;
  final ActivitySelection? selection;
  final ActivityGroup? group;

  StatsView copyWith({StatsPeriod? period, ActivitySelection? selection}) =>
      StatsView(
        period: period ?? this.period,
        selection: selection ?? this.selection,
        group: group,
      );
}

/// Everything the screen and the Home week card draw, derived from the rides.
class StatsModel {
  const StatsModel({
    required this.period,
    required this.selection,
    required this.choices,
    required this.limits,
    required this.data,
  });

  final StatsPeriod period;
  final ActivitySelection selection;
  final ActivityChoices choices;
  final StatsPeriodLimits limits;
  final StatsBuckets data;

  StatsPeriod? get previous => limits.previous(period);
  StatsPeriod? get next => limits.next(period);
}

DateTime? _rideTime(Ride ride) {
  final ms = ride.date ?? ride.startTime;
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

/// The model for [view] at [now]; a null [view] is Week of [now] with the
/// default selection (what the Home card shows).
StatsModel buildStatsModel(List<Ride> rides, StatsView? view, DateTime now) {
  final finished = [
    for (final ride in rides)
      if (ride.endTime != null && _rideTime(ride) != null) ride,
  ]..sort((a, b) => _rideTime(b)!.compareTo(_rideTime(a)!));

  final choices = ActivityChoices([for (final r in finished) r.typ]);
  final selection =
      view?.selection ??
      (view?.group != null
          ? choices.defaultFor(view!.group!)
          : choices.defaultSelection);
  final matching = [
    for (final r in finished)
      if (selection.matches(r.typ)) r,
  ];
  final limits = StatsPeriodLimits(
    now: now,
    oldestRide: matching.isEmpty ? null : _rideTime(matching.last),
    newestRide: matching.isEmpty ? null : _rideTime(matching.first),
  );
  final period =
      view?.period ?? StatsPeriod.containing(StatsPeriodKind.week, now);
  return StatsModel(
    period: period,
    selection: selection,
    choices: choices,
    limits: limits,
    data: buildBuckets(
      rides: finished,
      period: period,
      selection: selection,
      now: now,
    ),
  );
}
