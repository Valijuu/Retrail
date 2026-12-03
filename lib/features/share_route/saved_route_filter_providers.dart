import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/saved_route_dao.dart' show SavedRouteSummary;
import '../../domain/activity_type.dart';
import 'saved_route_filter.dart';
import 'saved_routes_providers.dart';

/// The saved routes view's filter (#169), kept apart from the History filter.
final savedRouteFilterProvider =
    NotifierProvider<SavedRouteFilterNotifier, SavedRouteFilter>(
      SavedRouteFilterNotifier.new,
    );

class SavedRouteFilterNotifier extends Notifier<SavedRouteFilter> {
  @override
  SavedRouteFilter build() => const SavedRouteFilter();

  void setSort(SavedRouteSort sort) => state = state.copyWith(sort: sort);

  void setQuery(String query) => state = state.copyWith(query: query);

  void toggleActivity(ActivityType type) {
    final next = {...state.activities};
    if (!next.remove(type)) next.add(type);
    state = state.copyWith(activities: next);
  }

  void clearActivities() => state = state.copyWith(activities: const {});

  void setYear(int? year) => state = year == null
      ? state.copyWith(clearYear: true)
      : state.copyWith(year: year);

  /// Pulls the end of the range up to a later start, like the History filter.
  void setMonthFrom(int month) => state = state.copyWith(
    monthFrom: month,
    monthTo: state.monthTo != null && month > state.monthTo!
        ? month
        : state.monthTo,
  );

  /// Pulls the start of the range down to an earlier end.
  void setMonthTo(int month) => state = state.copyWith(
    monthTo: month,
    monthFrom: state.monthFrom != null && month < state.monthFrom!
        ? month
        : state.monthFrom,
  );

  void reset() => state = const SavedRouteFilter();
}

/// The saved routes that pass the filter.
final filteredSavedRoutesProvider =
    Provider<AsyncValue<List<SavedRouteSummary>>>((ref) {
      final filter = ref.watch(savedRouteFilterProvider);
      return ref
          .watch(savedRoutesProvider)
          .whenData((routes) => filterSavedRoutes(routes, filter));
    });

/// The years the routes were saved in, always with the current year and the
/// chosen one, newest first.
final savedRouteYearsProvider = Provider<List<int>>((ref) {
  final routes = ref.watch(savedRoutesProvider).asData?.value ?? const [];
  final chosen = ref.watch(savedRouteFilterProvider.select((f) => f.year));
  final years = {
    for (final route in routes)
      DateTime.fromMillisecondsSinceEpoch(route.savedAt).year,
    DateTime.now().year,
    ?chosen,
  };
  return years.toList()..sort((a, b) => b.compareTo(a));
});
