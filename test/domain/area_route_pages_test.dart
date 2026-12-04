import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/area_route_pages.dart';

AreaRide _ride(int id, int route, double metres, [int at = 0]) =>
    AreaRide(rideId: id, routeKey: route, distanceM: metres, timestampMs: at);

void main() {
  test('rides of one route make one page, nearest ride first', () {
    final pages = areaRoutePages([
      _ride(1, 10, 500),
      _ride(2, 10, 200),
      _ride(3, 20, 100),
    ]);
    expect(pages.map((p) => p.routeKey), [20, 10]);
    expect(pages[1].rideIds, [2, 1]);
    expect(pages[1].distancesM, [200, 500]);
    expect(pages[1].distanceM, 200);
  });

  test('the nearest route is the first page', () {
    final pages = areaRoutePages([_ride(1, 1, 900), _ride(2, 2, 40)]);
    expect(pages.first.routeKey, 2);
  });

  test('routes in the same 10 m step go newest first', () {
    final pages = areaRoutePages([
      _ride(1, 1, 101, 1000),
      _ride(2, 2, 108, 2000),
    ]);
    expect(pages.map((p) => p.routeKey), [2, 1]);
  });

  test('routes in different steps go by distance, not by age', () {
    final pages = areaRoutePages([
      _ride(1, 1, 99, 1000),
      _ride(2, 2, 111, 2000),
    ]);
    expect(pages.map((p) => p.routeKey), [1, 2]);
  });

  test('there are at most 50 pages, the nearest ones', () {
    final pages = areaRoutePages([
      for (var i = 0; i < 60; i++) _ride(i, i, i * 100.0),
    ]);
    expect(pages, hasLength(50));
    expect(pages.last.routeKey, 49);
  });

  test('a route ranks by its newest ride, not by the one nearest the pin', () {
    // Route 1: nearest ride (newest-blind) is old, but it has a new ride too.
    // Route 2 has one ride, newer than route 1's nearest one, same step.
    final pages = areaRoutePages([
      _ride(1, 1, 101, 1000),
      _ride(2, 1, 150, 9000),
      _ride(3, 2, 105, 5000),
    ]);
    expect(pages.map((p) => p.routeKey), [1, 2]);
  });

  test('no rides, no pages', () {
    expect(areaRoutePages(const []), isEmpty);
  });
}
