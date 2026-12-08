import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart' show Ride;
import '../../data/repositories/data_providers.dart';
import '../../domain/activity_group.dart';
import '../../domain/stats_period.dart';
import '../home/home_providers.dart' show nowMsProvider;
import 'stats_model.dart';

/// Every ride, for the statistics and the Home week card. Rows only, no
/// trackpoints.
final statsRidesProvider = StreamProvider<List<Ride>>(
  (ref) => ref.watch(rideRepositoryProvider).getRidesInRange(),
);

DateTime _now(Ref ref) =>
    DateTime.fromMillisecondsSinceEpoch(ref.watch(nowMsProvider)());

/// The Home card: this week of the default group.
final homeWeekModelProvider = Provider<StatsModel?>((ref) {
  final rides = ref.watch(statsRidesProvider).asData?.value;
  return rides == null ? null : buildStatsModel(rides, null, _now(ref));
});

/// The choices on the open statistics screen. It opens fresh each time and
/// stores nothing (#198).
class StatsViewNotifier extends Notifier<StatsView> {
  @override
  StatsView build() => StatsView(
    period: StatsPeriod.containing(StatsPeriodKind.week, _now(ref)),
  );

  void setKind(StatsPeriodKind kind) =>
      state = state.copyWith(period: state.period.withKind(kind));

  void setPeriod(StatsPeriod period) => state = state.copyWith(period: period);

  void setSelection(ActivitySelection selection) =>
      state = state.copyWith(selection: selection);
}

final statsViewProvider =
    NotifierProvider.autoDispose<StatsViewNotifier, StatsView>(
      StatsViewNotifier.new,
    );

final statsModelProvider = Provider.autoDispose<StatsModel?>((ref) {
  final rides = ref.watch(statsRidesProvider).asData?.value;
  if (rides == null) return null;
  return buildStatsModel(rides, ref.watch(statsViewProvider), _now(ref));
});
