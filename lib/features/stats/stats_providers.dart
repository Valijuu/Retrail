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

/// The activity the Home card shows: set by its pill and by a pick on the
/// statistics screen; null follows the newest ride. Kept only while the app
/// runs (#198, #205).
class HomeSelectionNotifier extends Notifier<ActivitySelection?> {
  @override
  ActivitySelection? build() => null;

  void set(ActivitySelection selection) => state = selection;
}

final homeSelectionProvider =
    NotifierProvider<HomeSelectionNotifier, ActivitySelection?>(
      HomeSelectionNotifier.new,
    );

/// The Home card: this week of the picked or default selection.
final homeWeekModelProvider = Provider<StatsModel?>((ref) {
  final rides = ref.watch(statsRidesProvider).asData?.value;
  if (rides == null) return null;
  final now = _now(ref);
  final selection = ref.watch(homeSelectionProvider);
  return buildStatsModel(
    rides,
    StatsView(
      period: StatsPeriod.containing(StatsPeriodKind.week, now),
      selection: selection,
    ),
    now,
  );
});

/// The choices the statistics screen was left on for History. Back from that
/// History reopens the screen there; it is read once and cleared (#198).
class StatsReturnNotifier extends Notifier<StatsView?> {
  @override
  StatsView? build() => null;

  void park(StatsView view) => state = view;

  void clear() => state = null;
}

final statsReturnProvider = NotifierProvider<StatsReturnNotifier, StatsView?>(
  StatsReturnNotifier.new,
);

/// The choices on the open statistics screen. It opens fresh each time and
/// stores nothing (#198).
class StatsViewNotifier extends Notifier<StatsView> {
  @override
  StatsView build() {
    final returning = ref.read(statsReturnProvider);
    if (returning != null) {
      // Provider state may not change while another provider builds.
      Future.microtask(() => ref.read(statsReturnProvider.notifier).clear());
      return returning;
    }
    return StatsView(
      period: StatsPeriod.containing(StatsPeriodKind.week, _now(ref)),
      selection: ref.read(homeSelectionProvider),
    );
  }

  void setKind(StatsPeriodKind kind) =>
      state = state.copyWith(period: state.period.withKind(kind));

  void setPeriod(StatsPeriod period) => state = state.copyWith(period: period);

  /// A pick also becomes the Home card's selection (#205).
  void setSelection(ActivitySelection selection) {
    state = state.copyWith(selection: selection);
    ref.read(homeSelectionProvider.notifier).set(selection);
  }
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
