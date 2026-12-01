import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/distance_calculator.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/ride_outline.dart' show segmentDistanceM;
import 'package:retrail/domain/shared_route.dart';

// Tests for /lib/domain/shared_route.sdd (#169).

const _calc = HaversineDistanceCalculator();

/// A straight line of [n] points, each about 1.1 m after the one before.
List<LatLng> _line(int n) => [
  for (var i = 0; i < n; i++) (lat: i * 1e-5, lng: 0.0),
];

/// A curving road of [n] points, about 1.1 m apart.
List<LatLng> _road(int n) => [
  for (var i = 0; i < n; i++) (lat: i * 1e-5, lng: 0.002 * math.sin(i / 3000)),
];

/// A zig-zag of [n] points: every other point 5 m to the side. Douglas-Peucker
/// peels it one point at a time, the worst case.
List<LatLng> _zigzag(int n) => [
  for (var i = 0; i < n; i++) (lat: i * 1e-5, lng: i.isEven ? 0.0 : 5e-5),
];

SharedRouteFailure? _failure(List<LatLng> points) {
  final check = SharedRoute.validate(points);
  return check is RouteRejected ? check.failure : null;
}

List<LatLng> _accepted(List<LatLng> points) {
  final check = SharedRoute.validate(points);
  expect(check, isA<RouteAccepted>());
  return (check as RouteAccepted).points;
}

SharedRoute _route({
  String title = 'Loop',
  ActivityType? type,
  List<LatLng>? points,
}) => SharedRoute(title: title, activityType: type, points: points ?? _line(5));

/// The farthest any of [original] lies from the line through [kept].
double _maxDeviationM(List<LatLng> original, List<LatLng> kept) {
  var worst = 0.0;
  var k = 0;
  for (final p in original) {
    while (k < kept.length - 2 && p.lat > kept[k + 1].lat) {
      k++;
    }
    worst = math.max(worst, segmentDistanceM(p, kept[k], kept[k + 1], _calc));
  }
  return worst;
}

void main() {
  group('SharedRoute.sanitizeTitle', () {
    test('a plain title stays as it is', () {
      expect(SharedRoute.sanitizeTitle('Evening loop'), 'Evening loop');
    });

    test('a blank title is empty', () {
      expect(SharedRoute.sanitizeTitle('   \t\n '), '');
      expect(SharedRoute.sanitizeTitle(''), '');
    });

    test('control characters are removed', () {
      expect(SharedRoute.sanitizeTitle('Ni\u0000ght\u007f\u0085'), 'Night');
    });

    test('bidirectional override characters are removed', () {
      expect(
        SharedRoute.sanitizeTitle(
          'a\u202Eb\u202Ac\u2066d\u2069e\u200Ef\u061Cg',
        ),
        'abcdefg',
      );
    });

    test('every run of whitespace becomes one space', () {
      expect(SharedRoute.sanitizeTitle('a \t\n  b\u00A0\u00A0c'), 'a b c');
    });

    test('a next-line character inside the title becomes a space', () {
      expect(
        SharedRoute.sanitizeTitle('a${String.fromCharCode(0x85)}b'),
        'a b',
      );
    });

    test('the result is trimmed', () {
      expect(SharedRoute.sanitizeTitle('  Loop  '), 'Loop');
    });

    test('150 characters are cut to 100', () {
      expect(SharedRoute.sanitizeTitle('a' * 150), 'a' * 100);
    });

    test('the cut never splits a surrogate pair', () {
      final title = '${'a' * 99}\u{1F6F9}\u{1F6F9}';
      final result = SharedRoute.sanitizeTitle(title);
      expect(result, '${'a' * 99}\u{1F6F9}');
      expect(result.runes.length, 100);
    });

    test('a title that is 100 characters long stays whole', () {
      expect(SharedRoute.sanitizeTitle('b' * 100), 'b' * 100);
    });

    test('the cut result is trimmed again', () {
      expect(SharedRoute.sanitizeTitle('${'a' * 99} ${'b' * 10}'), 'a' * 99);
    });

    test(
      '"  Night\\u0000 \\u202Eride\\n\\n loop " becomes "Night ride loop"',
      () {
        expect(
          SharedRoute.sanitizeTitle('  Night\u0000 \u202Eride\n\n loop '),
          'Night ride loop',
        );
      },
    );

    test('markup stays as text', () {
      expect(SharedRoute.sanitizeTitle('<b>Hi</b> & co'), '<b>Hi</b> & co');
    });
  });

  group('SharedRoute.validate', () {
    test('a valid line of 3 points is accepted unchanged', () {
      final line = _line(3);
      expect(_accepted(line), line);
    });

    test('0 points: rejected as too few points', () {
      expect(_failure(const []), SharedRouteFailure.tooFewPoints);
    });

    test('1 point: rejected as too few points', () {
      expect(_failure(_line(1)), SharedRouteFailure.tooFewPoints);
    });

    test('2 identical points: rejected as no length', () {
      const p = (lat: 10.0, lng: 10.0);
      expect(_failure(const [p, p]), SharedRouteFailure.noLength);
    });

    test('200001 points: rejected as too many points', () {
      expect(_failure(_line(200001)), SharedRouteFailure.tooManyPoints);
    });

    test('200000 points are accepted', () {
      expect(_failure(_line(200000)), isNull);
    });

    test('latitude 90.0001: rejected as invalid coordinate', () {
      expect(
        _failure(const [(lat: 0.0, lng: 0.0), (lat: 90.0001, lng: 0.0)]),
        SharedRouteFailure.invalidCoordinate,
      );
    });

    test('latitude -90.0001: rejected as invalid coordinate', () {
      expect(
        _failure(const [(lat: 0.0, lng: 0.0), (lat: -90.0001, lng: 0.0)]),
        SharedRouteFailure.invalidCoordinate,
      );
    });

    test('longitude -180.5: rejected as invalid coordinate', () {
      expect(
        _failure(const [(lat: 0.0, lng: 0.0), (lat: 1.0, lng: -180.5)]),
        SharedRouteFailure.invalidCoordinate,
      );
    });

    test('latitude 90 and longitude 180 are accepted', () {
      expect(
        _failure(const [(lat: 0.0, lng: 0.0), (lat: 90.0, lng: 180.0)]),
        isNull,
      );
    });

    test('a NaN latitude: rejected as invalid coordinate', () {
      expect(
        _failure([
          ...const [(lat: 0.0, lng: 0.0)],
          (lat: double.nan, lng: 1.0),
        ]),
        SharedRouteFailure.invalidCoordinate,
      );
    });

    test('an infinite longitude: rejected as invalid coordinate', () {
      expect(
        _failure([
          ...const [(lat: 0.0, lng: 0.0)],
          (lat: 1.0, lng: double.infinity),
        ]),
        SharedRouteFailure.invalidCoordinate,
      );
    });

    test('one bad point among 1000 rejects the whole line', () {
      final line = _line(1000);
      line[500] = (lat: double.nan, lng: 0.0);
      expect(_failure(line), SharedRouteFailure.invalidCoordinate);
    });

    test('too few points is reported before an invalid coordinate', () {
      expect(
        _failure([(lat: double.nan, lng: 0.0)]),
        SharedRouteFailure.tooFewPoints,
      );
    });

    test('a line of exactly 20000 points is never changed', () {
      final line = _road(20000);
      expect(_accepted(line), line);
    });

    test(
      '30000 points along one road are simplified: fewer points, same first and last, within 1 m',
      () {
        final line = _road(30000);
        final kept = _accepted(line);
        expect(kept.length, lessThan(line.length));
        expect(kept.first, line.first);
        expect(kept.last, line.last);
        expect(_maxDeviationM(line, kept), lessThanOrEqualTo(1.0));
      },
    );

    test('a line that needs more work than the limit is thinned evenly', () {
      final line = _zigzag(200000);
      final watch = Stopwatch()..start();
      final kept = _accepted(line);
      watch.stop();
      expect(kept.length, lessThanOrEqualTo(20000));
      expect(kept.length, greaterThan(1000));
      expect(kept.first, line.first);
      expect(kept.last, line.last);
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    });
  });

  group('SharedRoute distance', () {
    test('is derived from the points with the distance calculator', () {
      final route = _route(points: _line(3));
      final expected =
          _calc.distanceBetween(0, 0, 1e-5, 0) +
          _calc.distanceBetween(1e-5, 0, 2e-5, 0);
      expect(route.distanceM, closeTo(expected, 1e-9));
    });

    test('is never stored: a changed point list gives a changed distance', () {
      final short = _route(points: _line(3)).distanceM;
      final long = _route(points: _line(30)).distanceM;
      expect(long, greaterThan(short));
    });
  });

  group('SharedRoute.fingerprint', () {
    test('the same route gives the same text on every call', () {
      expect(_route().fingerprint, _route().fingerprint);
    });

    test('the text is hexadecimal', () {
      expect(_route().fingerprint, matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('a different title gives another text', () {
      expect(
        _route(title: 'A').fingerprint,
        isNot(_route(title: 'B').fingerprint),
      );
    });

    test('a point moved by more than 1e-6 degrees gives another text', () {
      final moved = _line(5)..[2] = (lat: 2e-5 + 2e-6, lng: 0.0);
      expect(_route(points: moved).fingerprint, isNot(_route().fingerprint));
    });

    test('points that round to the same 6 decimals keep the text', () {
      final nudged = _line(5)..[2] = (lat: 2e-5 + 1e-8, lng: 0.0);
      expect(_route(points: nudged).fingerprint, _route().fingerprint);
    });

    test('the activity type does not change the text', () {
      expect(
        _route(type: ActivityType.ski).fingerprint,
        _route(type: ActivityType.longboard).fingerprint,
      );
    });
  });
}
