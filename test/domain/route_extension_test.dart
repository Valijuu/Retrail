import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/route_extension.dart';

const _mPerDeg = 111194.9;

/// Metres north (n) and east (e) of a fixed origin at the equator.
LatLng _p(double n, double e) => (lat: n / _mPerDeg, lng: e / _mPerDeg);

List<LatLng> _line(
  double fromN,
  double toN, {
  double e = 0,
  double step = 50,
}) => [for (var n = fromN; n <= toN; n += step) _p(n, e)];

void main() {
  final route = _line(0, 1000);

  test('ridden past the end: the route part and the 300 m beyond, sharing the '
      'meeting point', () {
    final follow = _line(0, 1300);

    final split = splitOnRoute(follow, route);

    expect(split.onRoute, hasLength(1));
    expect(split.beyond, hasLength(1));
    expect(split.onRoute.single.first, follow.first);
    // The route's end plus the 30 m tolerance is still on the route.
    final border = split.onRoute.single.last;
    expect(border.lat * _mPerDeg, inInclusiveRange(1000, 1031));
    expect(split.beyond.single.first, border);
    expect(split.beyond.single.last, follow.last);
  });

  test('left early: the first half on the route, the rest beyond', () {
    final follow = [..._line(0, 500), ..._line(500, 800, e: 100).skip(1)];
    // 500 m north, then a jump 100 m east and on: beyond from there.
    final split = splitOnRoute(follow, route);

    // The follow leaves the route 30 m from the bend (the 30 m tolerance).
    expect(split.onRoute, hasLength(1));
    expect(split.beyond, hasLength(1));
    expect(split.onRoute.single.last, split.beyond.single.first);
    expect(split.beyond.single.last, follow.last);
    expect(split.onRoute.single.last.lng * _mPerDeg, lessThan(30.5));
  });

  test('a path 20 m beside the route is all on the route', () {
    final split = splitOnRoute(_line(0, 1000, e: 20), route);

    expect(split.beyond, isEmpty);
    expect(split.onRoute.single.first, _p(0, 20));
    expect(split.onRoute.single.last, _p(1000, 20));
  });

  test('a path 31 m beside the route is all beyond', () {
    final split = splitOnRoute(_line(0, 1000, e: 31), route);

    expect(split.onRoute, isEmpty);
    expect(split.beyond.single.first, _p(0, 31));
    expect(split.beyond.single.last, _p(1000, 31));
  });

  test('on, beyond, on again: three runs, borders shared', () {
    final follow = [
      ..._line(0, 300),
      _p(350, 80),
      _p(400, 80),
      ..._line(450, 1000),
    ];

    final split = splitOnRoute(follow, route);

    expect(split.onRoute, hasLength(2));
    expect(split.beyond, hasLength(1));
    expect(split.beyond.single.first, split.onRoute.first.last);
    expect(split.beyond.single.last, split.onRoute.last.first);
  });

  test('the runs together keep every original point in order', () {
    final follow = _line(0, 1300);
    final split = splitOnRoute(follow, route);

    final seen = <LatLng>[
      ...split.onRoute.single,
      ...split.beyond.single.skip(1),
    ];

    expect(seen.where(follow.contains).toList(), follow);
  });

  test(
    'a simplified follow of two points splits where it leaves the route',
    () {
      final split = splitOnRoute([_p(0, 0), _p(1300, 0)], route);

      expect(split.onRoute.single.last.lat * _mPerDeg, closeTo(1030, 12));
      expect(split.beyond.single.first, split.onRoute.single.last);
      expect(split.beyond.single.last, _p(1300, 0));
    },
  );

  test('a route with fewer than two points: nothing is guessed', () {
    final follow = _line(0, 300);

    final split = splitOnRoute(follow, [_p(0, 0)]);

    expect(split.beyond, isEmpty);
    expect(split.onRoute.single, follow);
  });

  test('a follow with one point keeps it on the route', () {
    final split = splitOnRoute([_p(0, 0)], route);

    expect(split.beyond, isEmpty);
    expect(split.onRoute.single, [_p(0, 0)]);
  });

  test('an empty follow has no runs', () {
    final split = splitOnRoute(const [], route);

    expect(split.beyond, isEmpty);
    expect(split.onRoute, isEmpty);
  });

  test('a 19 m segment gets a middle point (ceil, not floor)', () {
    // A U-shaped route with legs 76 m apart; the follow's ends are 28.5 m
    // from a leg, its middle 38 m from both.
    final u = [_p(0, 0), _p(100, 0), _p(100, 76), _p(0, 76)];
    final follow = [_p(50, 28.5), _p(50, 47.5)];

    final split = splitOnRoute(follow, u);

    expect(split.beyond, isNotEmpty);
  });

  test('a follow across the antimeridian stays on a route that crosses it', () {
    const across = [(lat: 0.0, lng: 179.999), (lat: 0.0, lng: -179.999)];

    final split = splitOnRoute(across, across);

    expect(split.beyond, isEmpty);
    expect(split.onRoute.single.every((p) => p.lng.abs() > 179), isTrue);
  });
}
