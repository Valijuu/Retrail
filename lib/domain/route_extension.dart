import 'distance_calculator.dart';
import 'heading.dart' show LatLng;
import 'ride_outline.dart' show segmentDistanceM;
import 'route_match.dart' show RouteMatch;

/// A follow's line split into the stretches on the followed route and the
/// stretches beyond it (#190).
typedef RouteSplit = ({List<List<LatLng>> onRoute, List<List<LatLng>> beyond});

/// Splits [follow] against [route]: a point within [RouteMatch.toleranceM] of a
/// segment of [route] is on the route, any other is beyond it. A run that
/// changes kind starts on the last point of the run before it, so the two
/// drawn lines meet. Without a route to compare with (fewer than two points)
/// nothing is guessed: the whole follow is on the route.
RouteSplit splitOnRoute(
  List<LatLng> follow,
  List<LatLng> route, {
  DistanceCalculator distance = const HaversineDistanceCalculator(),
}) {
  if (follow.length < 2) {
    return (onRoute: const [], beyond: const []);
  }
  if (route.length < 2) {
    return (onRoute: [follow], beyond: const []);
  }
  final onRoute = <List<LatLng>>[];
  final beyond = <List<LatLng>>[];
  List<LatLng>? run;
  bool? runOnRoute;
  for (final point in _densified(follow, distance)) {
    final on = _nearestM(point, route, distance) <= RouteMatch.toleranceM;
    if (run == null || on != runOnRoute) {
      final border = run?.last;
      run = [?border, point];
      runOnRoute = on;
      (on ? onRoute : beyond).add(run);
    } else {
      run.add(point);
    }
  }
  return (onRoute: onRoute, beyond: beyond);
}

double _nearestM(LatLng p, List<LatLng> route, DistanceCalculator distance) {
  var nearest = double.infinity;
  for (var i = 1; i < route.length; i++) {
    final d = segmentDistanceM(p, route[i - 1], route[i], distance);
    if (d < nearest) nearest = d;
  }
  return nearest;
}

/// Metres between the points added along a long segment, so a simplified
/// outline (two points on a straight) still changes kind where it leaves the
/// route, not at its ends.
const double _stepM = 10;

/// [points] with a point every [_stepM] along each segment, the original
/// points kept.
List<LatLng> _densified(List<LatLng> points, DistanceCalculator distance) {
  final out = <LatLng>[points.first];
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    final steps =
        (distance.distanceBetween(a.lat, a.lng, b.lat, b.lng) / _stepM).floor();
    for (var k = 1; k < steps; k++) {
      final t = k / steps;
      out.add((
        lat: a.lat + (b.lat - a.lat) * t,
        lng: a.lng + (b.lng - a.lng) * t,
      ));
    }
    out.add(b);
  }
  return out;
}
