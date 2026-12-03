import 'package:collection/collection.dart';

import '../../data/db/saved_route_dao.dart';
import '../../domain/activity_type.dart';
import '../../domain/time_bounds.dart';

/// How the saved routes are ordered.
enum SavedRouteSort { newest, distance }

const _setEq = SetEquality<ActivityType>();

/// What the saved routes view shows (#169): a search in the title, the
/// activities, the year and month range they were saved in, and the order. It
/// is the view's own state: the ride filters of the History list and map do
/// not touch it.
class SavedRouteFilter {
  const SavedRouteFilter({
    this.sort = SavedRouteSort.newest,
    this.query = '',
    this.activities = const {},
    this.year,
    this.monthFrom,
    this.monthTo,
  });

  final SavedRouteSort sort;
  final String query;

  /// Any-of; empty means every activity.
  final Set<ActivityType> activities;

  /// The year the route was saved in; null means every year.
  final int? year;

  /// The month range (1-12, inclusive); a missing side is open. With no year
  /// it means those months in every year, as in the History filter.
  final int? monthFrom;
  final int? monthTo;

  SavedRouteFilter copyWith({
    SavedRouteSort? sort,
    String? query,
    Set<ActivityType>? activities,
    int? year,
    bool clearYear = false,
    int? monthFrom,
    int? monthTo,
  }) => SavedRouteFilter(
    sort: sort ?? this.sort,
    query: query ?? this.query,
    activities: activities ?? this.activities,
    year: clearYear ? null : (year ?? this.year),
    monthFrom: monthFrom ?? this.monthFrom,
    monthTo: monthTo ?? this.monthTo,
  );

  @override
  bool operator ==(Object other) =>
      other is SavedRouteFilter &&
      other.sort == sort &&
      other.query == query &&
      _setEq.equals(other.activities, activities) &&
      other.year == year &&
      other.monthFrom == monthFrom &&
      other.monthTo == monthTo;

  @override
  int get hashCode => Object.hash(
    sort,
    query,
    _setEq.hash(activities),
    year,
    monthFrom,
    monthTo,
  );
}

/// The routes that pass [filter], in its order. The title search ignores case
/// and surrounding blanks.
List<SavedRouteSummary> filterSavedRoutes(
  List<SavedRouteSummary> routes,
  SavedRouteFilter filter,
) {
  final query = filter.query.trim().toLowerCase();
  final kept = [
    for (final route in routes)
      if (_matches(route, filter, query)) route,
  ];
  // The list arrives newest first; only the distance order needs a sort.
  if (filter.sort == SavedRouteSort.distance) {
    kept.sort((a, b) {
      final byLength = b.distanceM.compareTo(a.distanceM);
      return byLength != 0 ? byLength : b.id.compareTo(a.id);
    });
  }
  return kept;
}

bool _matches(SavedRouteSummary route, SavedRouteFilter f, String query) {
  if (query.isNotEmpty && !route.title.toLowerCase().contains(query)) {
    return false;
  }
  if (f.activities.isNotEmpty &&
      !f.activities.any((type) => type.id == route.typ)) {
    return false;
  }
  if (f.year != null &&
      DateTime.fromMillisecondsSinceEpoch(route.savedAt).year != f.year) {
    return false;
  }
  if (f.monthFrom != null || f.monthTo != null) {
    return monthOfYearInRange(
      route.savedAt,
      monthFrom: f.monthFrom,
      monthTo: f.monthTo,
    );
  }
  return true;
}

/// How many filter sections differ from the default, for the badge. The
/// search has its own bar and is not counted.
int activeSavedFilterCount(SavedRouteFilter f) {
  var count = 0;
  if (f.sort != SavedRouteSort.newest) count++;
  if (f.activities.isNotEmpty) count++;
  if (f.year != null) count++;
  if (f.monthFrom != null || f.monthTo != null) count++;
  return count;
}

/// Whether [f] can hide routes: an empty result then means "no match", not
/// "nothing saved yet".
bool narrowsSavedRoutes(SavedRouteFilter f) =>
    f.query.trim().isNotEmpty ||
    f.activities.isNotEmpty ||
    f.year != null ||
    f.monthFrom != null ||
    f.monthTo != null;
