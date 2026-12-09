import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/saved_route_dao.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/share_route/saved_route_filter.dart';
import 'package:retrail/features/share_route/saved_route_filter_providers.dart';
import 'package:retrail/features/share_route/saved_route_items.dart';

SavedRouteSummary _route(
  int id,
  String title, {
  String typ = 'LONGBOARD',
  double km = 1,
  DateTime? saved,
}) => (
  id: id,
  title: title,
  typ: typ,
  pointCount: 30,
  distanceM: km * 1000,
  savedAt: (saved ?? DateTime(2026, 3, 10, 12)).millisecondsSinceEpoch,
);

void main() {
  final routes = [
    _route(3, 'Elbe Runde', km: 12, saved: DateTime(2026, 5, 2, 9)),
    _route(
      2,
      'Park Loop',
      typ: 'ROLLERBLADES',
      km: 4,
      saved: DateTime(2026, 3, 10),
    ),
    _route(1, 'elbe Bridge', km: 7, saved: DateTime(2025, 11, 20, 18)),
  ];

  List<int> ids(SavedRouteFilter f) => [
    for (final r in filterSavedRoutes(routes, f)) r.id,
  ];

  test('the default filter keeps every route in the given order', () {
    expect(ids(const SavedRouteFilter()), [3, 2, 1]);
    expect(activeSavedFilterCount(const SavedRouteFilter()), 0);
    expect(narrowsSavedRoutes(const SavedRouteFilter()), isFalse);
  });

  test('the search matches the title, ignoring case and blanks', () {
    expect(ids(const SavedRouteFilter(query: '  ELBE ')), [3, 1]);
    expect(ids(const SavedRouteFilter(query: 'nothing')), isEmpty);
  });

  test('activities keep routes of any chosen type', () {
    expect(ids(SavedRouteFilter(activities: {ActivityType.rollerblades})), [2]);
    expect(
      ids(
        SavedRouteFilter(
          activities: {ActivityType.rollerblades, ActivityType.longboard},
        ),
      ),
      [3, 2, 1],
    );
  });

  test('the year is the year the route was saved in', () {
    expect(ids(const SavedRouteFilter(year: 2025)), [1]);
    expect(ids(const SavedRouteFilter(year: 2026)), [3, 2]);
  });

  test('months are those of every year without a year, one year with it', () {
    expect(ids(const SavedRouteFilter(monthFrom: 3, monthTo: 5)), [3, 2]);
    expect(
      ids(const SavedRouteFilter(year: 2025, monthFrom: 3, monthTo: 5)),
      isEmpty,
    );
    expect(ids(const SavedRouteFilter(monthFrom: 11)), [1]);
  });

  test('the distance order puts the longest route first', () {
    expect(ids(const SavedRouteFilter(sort: SavedRouteSort.distance)), [
      3,
      1,
      2,
    ]);
  });

  test('the badge counts the changed sections, not the search', () {
    final f = SavedRouteFilter(
      query: 'x',
      sort: SavedRouteSort.distance,
      activities: {ActivityType.rollerblades},
      year: 2026,
      monthFrom: 1,
    );
    expect(activeSavedFilterCount(f), 4);
    expect(narrowsSavedRoutes(const SavedRouteFilter(query: 'x')), isTrue);
    expect(
      narrowsSavedRoutes(const SavedRouteFilter(sort: SavedRouteSort.distance)),
      isFalse,
    );
  });

  test('the date order has day headers, the distance order has none', () {
    expect(
      savedRouteItems(
        routes,
        SavedRouteSort.newest,
      ).whereType<SavedDayHeader>(),
      isNotEmpty,
    );
    expect(
      savedRouteItems(
        routes,
        SavedRouteSort.distance,
      ).whereType<SavedDayHeader>(),
      isEmpty,
    );
  });

  test('a confirmed period sets year and months and keeps the rest', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(savedRouteFilterProvider.notifier);
    n.setSort(SavedRouteSort.distance);
    n.setPeriod(year: 2026, monthFrom: 3, monthTo: 5);
    var f = c.read(savedRouteFilterProvider);
    expect((f.year, f.monthFrom, f.monthTo), (2026, 3, 5));
    expect(f.sort, SavedRouteSort.distance);

    n.setPeriod();
    f = c.read(savedRouteFilterProvider);
    expect((f.year, f.monthFrom, f.monthTo), (null, null, null));
  });
}
