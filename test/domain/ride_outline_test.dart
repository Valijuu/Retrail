import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/distance_calculator.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/ride_outline.dart';

const _calc = HaversineDistanceCalculator();

/// One degree of latitude in metres, close enough for offsets of a few metres.
const _metresPerDegree = 111320.0;

/// A point [north] / [east] metres from the origin (0, 0).
LatLng _at(double north, double east) =>
    (lat: north / _metresPerDegree, lng: east / _metresPerDegree);

/// Points on a straight line from the origin eastwards, [count] of them,
/// [stepM] metres apart.
List<LatLng> _lineEast(int count, double stepM) => [
  for (var i = 0; i < count; i++) _at(0, i * stepM),
];

/// Reports every distance as far beyond the tolerance.
class _FarCalculator implements DistanceCalculator {
  const _FarCalculator();

  @override
  double distanceBetween(double lat1, double lon1, double lat2, double lon2) =>
      1000;
}

/// The Douglas-Peucker pass before #99, as the oracle: recursive, at one
/// [tolerance].
List<LatLng> _referenceKept(List<LatLng> points, double tolerance) {
  final keep = List<bool>.filled(points.length, false)
    ..[0] = true
    ..[points.length - 1] = true;
  void split(int first, int last) {
    var farthest = -1;
    var farthestM = tolerance;
    for (var i = first + 1; i < last; i++) {
      final d = segmentDistanceM(points[i], points[first], points[last], _calc);
      if (d > farthestM) {
        farthest = i;
        farthestM = d;
      }
    }
    if (farthest < 0) return;
    keep[farthest] = true;
    split(first, farthest);
    split(farthest, last);
  }

  split(0, points.length - 1);
  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}

/// [RideOutline.simplify] before #99: a new pass per doubled tolerance.
List<LatLng> _referenceSimplify(List<LatLng> points) {
  var tolerance = RideOutline.toleranceM;
  while (true) {
    final kept = _referenceKept(points, tolerance);
    if (kept.length <= RideOutline.maxPoints) return kept;
    tolerance *= 2;
  }
}

/// Reports every distance as infinitely far, so no tolerance drops a point.
class _InfiniteCalculator implements DistanceCalculator {
  const _InfiniteCalculator();

  @override
  double distanceBetween(double lat1, double lon1, double lat2, double lon2) =>
      double.infinity;
}

/// Like [_FarCalculator], and counts how often it is asked.
class _CountingCalculator implements DistanceCalculator {
  int calls = 0;

  @override
  double distanceBetween(double lat1, double lon1, double lat2, double lon2) {
    calls++;
    return 1000;
  }
}

void main() {
  group('RideOutline.simplify', () {
    test('no points: empty outline', () {
      final outline = RideOutline.simplify(const [], distance: _calc);
      expect(outline.points, isEmpty);
    });

    // #136: a ride that recorded one point (it never moved) was counted but
    // could not be drawn or found on the map.
    test('one point: that point twice, so the ride can be drawn', () {
      final outline = RideOutline.simplify([_at(3, 4)], distance: _calc);
      expect(outline.points, [_at(3, 4), _at(3, 4)]);
    });

    test('two points stay as they are', () {
      final points = [_at(0, 0), _at(0, 100)];
      final outline = RideOutline.simplify(points, distance: _calc);
      expect(outline.points, points);
    });

    test('three identical points give two points', () {
      final p = _at(10, 10);
      final outline = RideOutline.simplify([p, p, p], distance: _calc);
      expect(outline.points, [p, p]);
    });

    test(
      'straight line with a dense middle: only the first and last point remain',
      () {
        final points = _lineEast(200, 2);
        final outline = RideOutline.simplify(points, distance: _calc);
        expect(outline.points, [points.first, points.last]);
      },
    );

    test('a corner of 30 m stays', () {
      final corner = _at(30, 100);
      // The points before and after the corner lie on its two legs.
      final points = [
        _at(0, 0),
        _at(15, 50),
        corner,
        _at(15, 150),
        _at(0, 200),
      ];
      final outline = RideOutline.simplify(points, distance: _calc);
      expect(outline.points, [points.first, corner, points.last]);
    });

    test('a bump of 4 m is dropped, a bump of 6 m stays (tolerance 5 m)', () {
      final small = [_at(0, 0), _at(4, 50), _at(0, 100)];
      final large = [_at(0, 0), _at(6, 50), _at(0, 100)];
      expect(RideOutline.simplify(small, distance: _calc).points, [
        small.first,
        small.last,
      ]);
      expect(RideOutline.simplify(large, distance: _calc).points, large);
    });

    test('the result never has more points than the input', () {
      final random = math.Random(7);
      final points = [
        for (var i = 0; i < 300; i++)
          _at(random.nextDouble() * 400, random.nextDouble() * 400),
      ];
      final outline = RideOutline.simplify(points, distance: _calc);
      expect(outline.points.length, lessThanOrEqualTo(points.length));
      expect(outline.points.first, points.first);
      expect(outline.points.last, points.last);
    });

    test(
      'a zigzag with 1200 corners of 8 m is capped at 500 points by doubling '
      'the tolerance',
      () {
        // Every corner is 8 m off the straight line: at 5 m all 1200 stay,
        // at 10 m they all go — so the cap leaves the two endpoints.
        final points = [
          for (var i = 0; i < 1200; i++) _at(i.isEven ? 0 : 8, i * 20.0),
        ];
        final outline = RideOutline.simplify(points, distance: _calc);
        expect(outline.points.length, lessThanOrEqualTo(RideOutline.maxPoints));
        expect(outline.points.first, points.first);
        expect(outline.points.last, points.last);
      },
    );

    test(
      'a random walk of 5000 points keeps exactly the points of a Douglas-Peucker '
      'rerun at each doubled tolerance (#99)',
      () {
        final random = math.Random(99);
        var north = 0.0, east = 0.0;
        final points = [
          for (var i = 0; i < 5000; i++)
            () {
              final heading = random.nextDouble() * 2 * math.pi;
              north += 10 * math.cos(heading);
              east += 10 * math.sin(heading);
              return _at(north, east);
            }(),
        ];
        final outline = RideOutline.simplify(points, distance: _calc);
        expect(outline.points, _referenceSimplify(points));
        // The walk needs the tolerance doubled at least once.
        expect(
          _referenceKept(points, RideOutline.toleranceM).length,
          greaterThan(RideOutline.maxPoints),
        );
      },
    );

    test('the splits are worked out once: a 1000-point track that needs eight '
        'doublings costs about one pass, not one pass per tolerance (#99)', () {
      // Every point is equally far off every chord (1000 m), so each split
      // takes the point next to the start and the tolerance has to double
      // from 5 m to 1280 m before two points remain. One pass over n points
      // costs about n²/2 distances: 1000 points cost four times 500.
      final fits = _CountingCalculator();
      RideOutline.simplify(_lineEast(RideOutline.maxPoints, 1), distance: fits);
      final doubled = _CountingCalculator();
      final points = _lineEast(2 * RideOutline.maxPoints, 1);
      final outline = RideOutline.simplify(points, distance: doubled);
      expect(outline.points, [points.first, points.last]);
      expect(doubled.calls, lessThan(6 * fits.calls));
    });

    test(
      'endpoints stay even when the tolerance grows past every distance',
      () {
        final points = _lineEast(RideOutline.maxPoints + 1, 1);
        final outline = RideOutline.simplify(
          points,
          distance: const _InfiniteCalculator(),
        );
        expect(outline.points, [points.first, points.last]);
      },
    );

    test('distances come from the injected DistanceCalculator', () {
      // A calculator that calls everything far apart keeps every point.
      final points = _lineEast(10, 1);
      final outline = RideOutline.simplify(
        points,
        distance: const _FarCalculator(),
      );
      expect(outline.points, points);
    });
  });

  group('RideOutline.simplifyWithin', () {
    test('drops points within the tolerance and keeps the ends', () {
      final points = [_at(0, 0), _at(0.5, 10), _at(0, 20), _at(0, 30)];
      final kept = RideOutline.simplifyWithin(
        points,
        toleranceM: 1,
        maxWork: 1000,
      );
      expect(kept, [points.first, points.last]);
    });

    test('keeps a point beyond the tolerance', () {
      final points = [_at(0, 0), _at(3, 10), _at(0, 20)];
      final kept = RideOutline.simplifyWithin(
        points,
        toleranceM: 1,
        maxWork: 1000,
      );
      expect(kept, points);
    });

    test('a point 3 m off is kept at 1 m and dropped at 5 m', () {
      final points = [_at(0, 0), _at(3, 10), _at(0, 20)];
      expect(RideOutline.simplifyWithin(points, toleranceM: 5, maxWork: 1000), [
        points.first,
        points.last,
      ]);
    });

    test('returns null when the work exceeds the limit', () {
      final points = [
        for (var i = 0; i < 1000; i++) _at(i.isEven ? 0 : 5, i * 1.0),
      ];
      expect(
        RideOutline.simplifyWithin(points, toleranceM: 1, maxWork: 100),
        isNull,
      );
    });

    test('fewer than 3 points come back unchanged', () {
      final points = [_at(0, 0), _at(0, 5)];
      expect(
        RideOutline.simplifyWithin(points, toleranceM: 1, maxWork: 0),
        points,
      );
    });
  });

  group('RideOutline encode and decode', () {
    test('encode then decode: each point within 1 m', () {
      const points = <LatLng>[
        (lat: 48.137154, lng: 11.576124),
        (lat: 48.1385, lng: 11.5733),
        (lat: -33.868820, lng: 151.209290),
        (lat: 0.000004, lng: -0.000004),
      ];
      final decoded = RideOutline.decode(const RideOutline(points).encode());
      expect(decoded.points.length, points.length);
      for (var i = 0; i < points.length; i++) {
        final d = _calc.distanceBetween(
          points[i].lat,
          points[i].lng,
          decoded.points[i].lat,
          decoded.points[i].lng,
        );
        expect(d, lessThan(1), reason: 'point $i');
      }
    });

    test(
      'the encoded polyline uses the standard format with 5 decimal places',
      () {
        // The reference example of the polyline algorithm format.
        const points = <LatLng>[
          (lat: 38.5, lng: -120.2),
          (lat: 40.7, lng: -120.95),
          (lat: 43.252, lng: -126.453),
        ];
        expect(
          const RideOutline(points).encode(),
          r'_p~iF~ps|U_ulLnnqC_mqNvxq`@',
        );
      },
    );

    test(
      'an empty outline encodes to an empty string and decodes to empty',
      () {
        expect(const RideOutline([]).encode(), '');
        expect(RideOutline.decode('').points, isEmpty);
      },
    );
  });

  group('RideOutline.bounds', () {
    test(
      'bounds is the box around all points as south, west, north and east',
      () {
        const outline = RideOutline([
          (lat: 48.1, lng: 11.6),
          (lat: 48.3, lng: 11.4),
          (lat: 48.2, lng: 11.9),
        ]);
        expect(outline.bounds, (
          south: 48.1,
          west: 11.4,
          north: 48.3,
          east: 11.9,
        ));
      },
    );

    test('an empty outline has no bounds', () {
      expect(const RideOutline([]).bounds, isNull);
    });
  });

  group('segmentDistanceM', () {
    test('a point beside a normal segment: the perpendicular distance', () {
      final d = segmentDistanceM(_at(100, 50), _at(0, 0), _at(0, 100), _calc);
      expect(d, closeTo(100, 0.5));
    });

    test('a segment across the antimeridian takes the short arc (#100)', () {
      const east = (lat: 0.0, lng: 179.999);
      const west = (lat: 0.0, lng: -179.999);
      expect(
        segmentDistanceM((lat: 0, lng: 180), east, west, _calc),
        lessThan(1),
      );
      expect(
        segmentDistanceM((lat: 0, lng: -180), west, east, _calc),
        lessThan(1),
      );
    });

    test(
      'a point near Greenwich never projects onto an antimeridian segment (#100)',
      () {
        const east = (lat: 0.0, lng: 179.0);
        const west = (lat: 0.0, lng: -179.0);
        expect(
          segmentDistanceM((lat: 0, lng: 0), east, west, _calc),
          greaterThan(19000000),
        );
      },
    );

    test(
      'a straight ride across the antimeridian simplifies to its ends (#100)',
      () {
        // 11 m steps east from 179.9995 E, wrapping to the west after 180.
        final points = [
          for (var i = 0; i <= 10; i++)
            (lat: 0.0, lng: (179.9995 + i * 0.0001 + 180) % 360 - 180),
        ];
        final outline = RideOutline.simplify(points, distance: _calc);
        expect(outline.points, [points.first, points.last]);
      },
    );
  });

  group('longitude helpers', () {
    test('unwrapLongitude takes the short arc from the reference (#100)', () {
      expect(unwrapLongitude(-179, 179), 181);
      expect(unwrapLongitude(179, -179), -181);
      expect(unwrapLongitude(12, 11), 12);
    });

    test('normaliseLongitude keeps -180 to 180 and wraps the rest', () {
      expect(normaliseLongitude(181), -179);
      expect(normaliseLongitude(-181), 179);
      expect(normaliseLongitude(11.5), 11.5);
    });

    test('withinLongitudes also accepts the same longitude across ±180', () {
      expect(withinLongitudes(-179.9, 179.8, 180.2), isTrue);
      expect(withinLongitudes(179.9, -180.2, -179.8), isTrue);
      expect(withinLongitudes(11, 10, 12), isTrue);
      expect(withinLongitudes(13, 10, 12), isFalse);
    });
  });
}
