import 'dart:math' as math;

/// One ride inside the area, as the pager ranks it (#195).
class AreaRide {
  const AreaRide({
    required this.rideId,
    required this.routeKey,
    required this.distanceM,
    required this.timestampMs,
  });

  final int rideId;

  /// The route (rides on one line) the ride belongs to.
  final int routeKey;

  /// How far the ride's line passes from the pin, metres.
  final double distanceM;

  final int timestampMs;
}

/// One page of the area pager: a route and all its rides inside the area.
class AreaRoutePage {
  const AreaRoutePage({
    required this.routeKey,
    required this.rideIds,
    required this.distancesM,
    required this.distanceM,
  });

  final int routeKey;

  /// The route's rides inside the area, nearest first.
  final List<int> rideIds;

  /// The pin distance of each of [rideIds], same order.
  final List<double> distancesM;

  /// The route's distance from the pin: that of its nearest ride.
  final double distanceM;
}

/// Pages are at most this many routes.
const int maxAreaRoutePages = 50;

/// Distances within one step count as equally near; the newest ride wins.
const double areaRouteTieStepM = 10;

/// The routes of [rides], nearest to the pin first, at most [maxAreaRoutePages]
/// (#195). Routes whose nearest rides lie in the same [areaRouteTieStepM] step
/// are ordered newest first, so the order never flips with float noise.
List<AreaRoutePage> areaRoutePages(Iterable<AreaRide> rides) {
  final byRoute = <int, List<AreaRide>>{};
  for (final ride in rides) {
    (byRoute[ride.routeKey] ??= []).add(ride);
  }
  final pages = <({AreaRoutePage page, int newestMs})>[];
  for (final MapEntry(key: routeKey, value: group) in byRoute.entries) {
    group.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    pages.add((
      page: AreaRoutePage(
        routeKey: routeKey,
        rideIds: [for (final r in group) r.rideId],
        distancesM: [for (final r in group) r.distanceM],
        distanceM: group.first.distanceM,
      ),
      // The route's newest ride, not the one nearest the pin (#195).
      newestMs: group.map((r) => r.timestampMs).reduce(math.max),
    ));
  }
  int step(double metres) => (metres / areaRouteTieStepM).floor();
  pages.sort((a, b) {
    final byStep = step(a.page.distanceM).compareTo(step(b.page.distanceM));
    if (byStep != 0) return byStep;
    final byNewest = b.newestMs.compareTo(a.newestMs);
    return byNewest != 0
        ? byNewest
        : a.page.routeKey.compareTo(b.page.routeKey);
  });
  return [for (final p in pages.take(maxAreaRoutePages)) p.page];
}
