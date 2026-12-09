import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/activity_type.dart';
import '../../data/repositories/data_providers.dart';
import '../active_ride/active_ride_providers.dart';
import '../settings/settings_providers.dart';
import 'history_controller.dart';
import 'history_filter.dart';
import 'history_items.dart';
import 'history_range.dart';

/// Mutable history filter state. Mirrors the original `RideHistoryViewModel`
/// filter flows + setters.
class HistoryFilterNotifier extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() => _defaultFilter();

  /// The app's default filter: "All years"/unrestricted — the period wheels
  /// start on "All", the month range is unrestricted, and the filter badge
  /// starts at 0 (see `activeFilterCount`). [setPeriod] changes both.
  static HistoryFilter _defaultFilter() => const HistoryFilter();

  void setSort(SortOrder s) => state = state.copyWith(sort: s);
  void setQuery(String q) => state = state.copyWith(query: q);
  void setFavoritesOnly(bool v) => state = state.copyWith(favoritesOnly: v);

  /// Adds/removes [a] from the multi-select activity set (any-of semantics).
  void toggleActivity(ActivityType a) {
    final s = {...state.activities};
    if (!s.remove(a)) s.add(a);
    state = state.copyWith(activities: s);
  }

  /// Replaces the selected activity types (the map legend, #96).
  void setActivities(Set<ActivityType> types) =>
      state = state.copyWith(activities: types);

  /// The "All" activity chip: clears the selection (= every activity).
  void clearActivities() => state = state.copyWith(activities: const {});

  /// Replaces the whole filter, as the statistics link does (#198).
  void replace(HistoryFilter filter) => state = filter;

  /// Drops the fixed date range set from the statistics screen.
  void clearRange() => state = state.copyWith(clearRange: true);

  /// Sets year and month range at once, as the period wheels confirm them
  /// (#203); drops the fixed range from the statistics.
  void setPeriod({int? year, int? monthFrom, int? monthTo}) =>
      state = HistoryFilter(
        sort: state.sort,
        query: state.query,
        favoritesOnly: state.favoritesOnly,
        activities: state.activities,
        routeIds: state.routeIds,
        year: year,
        monthFrom: monthFrom,
        monthTo: monthTo,
      );

  /// Shows only these followed routes, by their original's id (Spec 20);
  /// empty = all rides.
  void setRouteIds(Set<int> ids) => state = state.copyWith(routeIds: ids);

  /// Forgets deleted rides among the chosen routes: a choice whose
  /// original is gone would hide every ride (Spec 20).
  void dropRoutes(Iterable<int> deletedRideIds) {
    final kept = state.routeIds.difference(deletedRideIds.toSet());
    if (kept.length != state.routeIds.length) {
      state = state.copyWith(routeIds: kept);
    }
  }

  void reset() => state = _defaultFilter();
}

final historyFilterProvider =
    NotifierProvider<HistoryFilterNotifier, HistoryFilter>(
      HistoryFilterNotifier.new,
    );

/// Count of active non-default filters (search excluded) for the icon badge.
final activeFilterCountProvider = Provider<int>(
  (ref) => activeFilterCount(ref.watch(historyFilterProvider)),
);

/// Whether the filter/search can hide rides (see [narrowsRides]) — picks the
/// History empty state.
final historyNarrowsRidesProvider = Provider<bool>(
  (ref) => narrowsRides(ref.watch(historyFilterProvider)),
);

/// Whether the history holds any ride at all, filters aside (#122): without
/// one, History shows "No rides yet" and offers no map, also under a search.
final historyHasRidesProvider = StreamProvider<bool>(
  (ref) => ref.watch(rideRepositoryProvider).watchHasRides(),
);

/// The filtered/sorted/date-grouped history list. Recomputes when rides or the
/// filter change. Widget tests stub this with a finite stream (Drift `.watch()`
/// never closes — see the established test rule).
final historyItemsProvider = StreamProvider<List<HistoryItem>>((ref) {
  final filter = ref.watch(historyFilterProvider);
  final locale = ref.watch(dateFormatLocaleProvider);
  final repo = ref.watch(rideRepositoryProvider);
  final (start, end) = effectiveRange(filter);
  return repo
      .getRidesInRange(startMs: start, endMs: end)
      .map((rides) => buildHistoryItems(rides, filter, locale: locale));
});

/// Distinct calendar years present in the ride history, descending (newest
/// first) — feeds the filter sheet's year picker. Derived in Dart from the
/// plain ride list (small, rarely-changing; no trackpoint join needed) rather
/// than a new SQL query. `autoDispose` so the underlying `watch()` stream
/// closes once the filter sheet (its only consumer) is no longer open.
final availableHistoryYearsProvider = StreamProvider.autoDispose<List<int>>((
  ref,
) {
  final repo = ref.watch(rideRepositoryProvider);
  return repo.getAllRides().map((rides) {
    final years = <int>{
      for (final ride in rides)
        if (ride.date != null || ride.startTime != null)
          DateTime.fromMillisecondsSinceEpoch(
            ride.date ?? ride.startTime!,
          ).year,
    };
    return years.toList()..sort((a, b) => b.compareTo(a));
  });
});

/// The years the period wheels offer: [availableHistoryYearsProvider]'s years,
/// always unioned with the current calendar year (so the year the app just
/// rolled into is selectable immediately, without waiting for a first ride
/// to be recorded in it — this is what replaces the old "This year" period
/// chip) and defensively unioned with the currently selected year (in case
/// its rides were just bulk-deleted and it dropped out of the DB-derived
/// list, so the wheel still shows the chosen year). A dedicated
/// provider rather than an inline widget computation so it only recomputes
/// when the years list or the selected year actually change, not on every
/// `HistoryFilterSheet` rebuild (e.g. toggling sort/activity/favorites no
/// longer touches this).
final yearPickerItemsProvider = Provider<List<int>>((ref) {
  final years =
      ref.watch(availableHistoryYearsProvider).asData?.value ?? const [];
  final selectedYear = ref.watch(historyFilterProvider.select((f) => f.year));
  final combined = {...years, DateTime.now().year, ?selectedYear};
  return combined.toList()..sort((a, b) => b.compareTo(a));
});

final historyControllerProvider = Provider<HistoryController>(
  (ref) => HistoryController(
    ref.watch(rideRepositoryProvider),
    ref.watch(routePreviewCacheProvider),
  ),
);
