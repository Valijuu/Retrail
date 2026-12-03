import 'dart:math' as math;

import 'distance_calculator.dart';
import 'heading.dart' show LatLng;
import 'geo_constants.dart';
import 'ride_outline.dart'
    show normaliseLongitude, segmentDistanceM, unwrapLongitude;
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
  if (follow.isEmpty) {
    return (onRoute: const [], beyond: const []);
  }
  if (follow.length < 2 || route.length < 2) {
    return (onRoute: [follow], beyond: const []);
  }
  final onRoute = <List<LatLng>>[];
  final beyond = <List<LatLng>>[];
  final segments = _segmentsOf(route);
  List<LatLng>? run;
  bool? runOnRoute;
  for (final point in _densified(follow, distance)) {
    final on = _isNear(point, segments, distance);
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

/// A segment of the route with its bounding box grown by the tolerance, so a
/// point far from it skips the distance calculation.
typedef _Segment = ({
  LatLng a,
  LatLng b,
  double south,
  double north,
  double west,
  double east,
});

List<_Segment> _segmentsOf(List<LatLng> route) {
  const latMargin = RouteMatch.toleranceM / metresPerDegree;
  final segments = <_Segment>[];
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1];
    final b = route[i];
    final bLng = unwrapLongitude(b.lng, a.lng);
    final k = math.max(math.cos(a.lat * radiansPerDegree), 1e-6);
    final lngMargin = latMargin / k;
    segments.add((
      a: a,
      b: b,
      south: math.min(a.lat, b.lat) - latMargin,
      north: math.max(a.lat, b.lat) + latMargin,
      west: math.min(a.lng, bLng) - lngMargin,
      east: math.max(a.lng, bLng) + lngMargin,
    ));
  }
  return segments;
}

/// Whether [p] lies within the tolerance of any of [segments].
bool _isNear(LatLng p, List<_Segment> segments, DistanceCalculator distance) {
  for (final s in segments) {
    if (p.lat < s.south || p.lat > s.north) continue;
    final lng = unwrapLongitude(p.lng, (s.west + s.east) / 2);
    if (lng < s.west || lng > s.east) continue;
    if (segmentDistanceM(p, s.a, s.b, distance) <= RouteMatch.toleranceM) {
      return true;
    }
  }
  return false;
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
        (distance.distanceBetween(a.lat, a.lng, b.lat, b.lng) / _stepM).ceil();
    for (var k = 1; k < steps; k++) {
      final t = k / steps;
      final bLng = unwrapLongitude(b.lng, a.lng);
      out.add((
        lat: a.lat + (b.lat - a.lat) * t,
        lng: normaliseLongitude(a.lng + (bLng - a.lng) * t),
      ));
    }
    out.add(b);
  }
  return out;
}
