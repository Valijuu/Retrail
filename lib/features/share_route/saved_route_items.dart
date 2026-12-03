import '../../data/db/saved_route_dao.dart';
import '../../domain/formatters.dart';
import 'saved_route_filter.dart';

/// One row of the saved routes list: a day header or a route.
sealed class SavedRouteListItem {
  const SavedRouteListItem();
}

/// The day (`yyyy-MM-dd`) the routes below it were saved.
final class SavedDayHeader extends SavedRouteListItem {
  const SavedDayHeader(this.dayKey);

  final String dayKey;
}

final class SavedRouteEntry extends SavedRouteListItem {
  const SavedRouteEntry(this.route);

  final SavedRouteSummary route;
}

/// Groups saved routes by the day they were saved, newest day first, each day
/// under its header and its routes newest first (#169). Like the History list.
List<SavedRouteListItem> groupSavedRoutes(List<SavedRouteSummary> routes) {
  final byDay = <String, List<SavedRouteSummary>>{};
  for (final route in routes) {
    (byDay[formatRideDayKey(route.savedAt)] ??= []).add(route);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days) ...[
      SavedDayHeader(day),
      for (final route in (byDay[day]!..sort(_newestFirst)))
        SavedRouteEntry(route),
    ],
  ];
}

int _newestFirst(SavedRouteSummary a, SavedRouteSummary b) {
  final byTime = b.savedAt.compareTo(a.savedAt);
  return byTime != 0 ? byTime : b.id.compareTo(a.id);
}

/// The rows of the list for [routes], already in the order of [sort]: by day
/// with headers for the date order, a plain list for the distance order.
List<SavedRouteListItem> savedRouteItems(
  List<SavedRouteSummary> routes,
  SavedRouteSort sort,
) => sort == SavedRouteSort.newest
    ? groupSavedRoutes(routes)
    : [for (final route in routes) SavedRouteEntry(route)];
