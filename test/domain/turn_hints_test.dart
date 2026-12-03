import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/turn_hints.dart';

const _mPerDeg = 111194.9;

/// Metres north (n) and east (e) of the origin at the equator.
LatLng _p(double n, double e) => (lat: n / _mPerDeg, lng: e / _mPerDeg);

/// A route as a walker's heading changes: [legs] are (heading degrees,
/// metres), points every [step] metres, starting at the origin.
List<LatLng> _route(List<(double, double)> legs, {double step = 3}) {
  var n = 0.0, e = 0.0;
  final out = [_p(0, 0)];
  for (final (heading, length) in legs) {
    final rad = heading * math.pi / 180;
    final steps = (length / step).round();
    for (var i = 0; i < steps; i++) {
      n += step * math.cos(rad);
      e += step * math.sin(rad);
      out.add(_p(n, e));
    }
  }
  return out;
}

/// GPS noise that drifts: each error is [correlation] of the one before plus
/// new noise, standard deviation [metres] (0 correlation: independent).
List<LatLng> _drifting(
  List<LatLng> route,
  double metres,
  int seed, {
  double correlation = 0.9,
}) {
  final random = math.Random(seed);
  double gauss() =>
      math.sqrt(-2 * math.log(1 - random.nextDouble())) *
      math.cos(2 * math.pi * random.nextDouble());
  final fresh = math.sqrt(1 - correlation * correlation);
  var n = 0.0, e = 0.0;
  return [
    for (final p in route)
      () {
        n = correlation * n + fresh * metres * gauss();
        e = correlation * e + fresh * metres * gauss();
        return (lat: p.lat + n / _mPerDeg, lng: p.lng + e / _mPerDeg);
      }(),
  ];
}

List<LatLng> _jittered(List<LatLng> route, double metres, int seed) {
  final random = math.Random(seed);
  double j() => (random.nextDouble() * 2 - 1) * metres / _mPerDeg;
  return [for (final p in route) (lat: p.lat + j(), lng: p.lng + j())];
}

void main() {
  group('the kind from the angle', () {
    // A turn of [angle] degrees to the right after 300 m, then 300 m on.
    TurnKind? kindOf(double angle, {double corner = 300}) {
      final turns = turnsOf(_route([(0, corner), (angle, 300)]));
      expect(turns, isNotNull);
      if (turns!.isEmpty) return null;
      expect(turns, hasLength(1));
      return turns.single.kind;
    }

    test('34 degrees is no turn', () => expect(kindOf(34), isNull));
    test('35 is slight', () => expect(kindOf(35), TurnKind.slightRight));
    test('59 is slight', () => expect(kindOf(59), TurnKind.slightRight));
    test('60 is a normal turn', () => expect(kindOf(60), TurnKind.right));
    test('119 is normal', () => expect(kindOf(119), TurnKind.right));
    test('120 is sharp', () => expect(kindOf(120), TurnKind.sharpRight));
    test('159 is sharp', () => expect(kindOf(159), TurnKind.sharpRight));
    test('160 is a U-turn', () => expect(kindOf(160), TurnKind.uTurn));
    test('175 is a U-turn', () => expect(kindOf(175), TurnKind.uTurn));
    test('-90 is a left turn', () => expect(kindOf(-90), TurnKind.left));
    test('-45 is slight left', () => expect(kindOf(-45), TurnKind.slightLeft));
    test('-130 is sharp left', () {
      expect(kindOf(-130), TurnKind.sharpLeft);
    });
  });

  group('where the turn is', () {
    test('an L: a right turn of about 90 degrees at 500 m', () {
      final turns = turnsOf(_route([(0, 500), (90, 500)]))!;

      expect(turns, hasLength(1));
      expect(turns.single.alongM, closeTo(500, 10));
      expect(turns.single.angleDeg, closeTo(90, 8));
      expect(turns.single.kind, TurnKind.right);
    });

    test('ridden backwards the same L is a left turn at 500 m', () {
      final backwards = _route([(0, 500), (90, 500)]).reversed.toList();

      final turns = turnsOf(backwards)!;

      expect(turns.single.kind, TurnKind.left);
      expect(turns.single.alongM, closeTo(500, 10));
      expect(turns.single.angleDeg, closeTo(-90, 8));
    });

    test('the corner can lie anywhere between two samples', () {
      for (final corner in [300.0, 302.0, 304.0, 305.0, 306.0, 308.0]) {
        final turns = turnsOf(_route([(0, corner), (90, 300)]))!;

        expect(turns, hasLength(1), reason: 'corner at $corner');
        expect(turns.single.alongM, closeTo(corner, 11));
      }
    });

    test('two turns in a row come in order', () {
      final turns = turnsOf(
        _route([(0, 300), (90, 300), (0, 300), (-90, 300)]),
      )!;

      expect(turns.map((t) => t.kind), [
        TurnKind.right,
        TurnKind.left,
        TurnKind.left,
      ]);
      expect(turns[0].alongM, lessThan(turns[1].alongM));
    });

    test('a U-turn round a cone (8 m radius)', () {
      final legs = <(double, double)>[(0, 400)];
      for (var k = 1; k <= 12; k++) {
        legs.add((180.0 * k / 12, math.pi * 8 / 12));
      }
      legs.add((180, 400));

      final turns = turnsOf(_route(legs, step: 1))!;

      expect(turns.single.kind, TurnKind.uTurn);
      expect(turns.single.alongM, closeTo(400 + 12, 15));
    });

    test('an out-and-back that retraces itself exactly turns round once', () {
      final turns = turnsOf(_route([(0, 400), (180, 400)]))!;

      expect(turns.single.kind, TurnKind.uTurn);
      expect(turns.single.alongM, closeTo(400, 12));
    });
  });

  group('a long soft bend', () {
    // 90 degrees over a quarter circle of radius 150 m (about 235 m long).
    List<LatLng> bend({double radius = 150}) {
      final legs = <(double, double)>[(0, 300)];
      const parts = 30;
      for (var i = 1; i <= parts; i++) {
        legs.add((90.0 * i / parts, radius * math.pi / 2 / parts));
      }
      legs.add((90, 300));
      return _route(legs);
    }

    test('is announced once, at its start', () {
      final turns = turnsOf(bend())!;

      expect(turns, hasLength(1));
      expect(turns.single.kind, TurnKind.right);
      expect(turns.single.alongM, inInclusiveRange(290, 360));
      expect(turns.single.angleDeg, closeTo(90, 12));
    });

    test('of 45 degrees over 235 m is not announced (under 60)', () {
      final legs = <(double, double)>[(0, 300)];
      for (var i = 1; i <= 30; i++) {
        legs.add((45.0 * i / 30, 150 * math.pi / 2 / 30));
      }
      legs.add((45, 300));

      expect(turnsOf(_route(legs)), isEmpty);
    });
  });

  group('silence', () {
    test('a straight line has no turns', () {
      expect(turnsOf(_route([(30, 2000)])), isEmpty);
    });

    test('a straight line with 3 m of jitter between points has none', () {
      for (var seed = 1; seed <= 20; seed++) {
        final line = _jittered(_route([(0, 2000)]), 3, seed);

        expect(turnsOf(line), isEmpty, reason: 'seed $seed');
      }
    });

    test('a straight line with drifting 3 m noise has none', () {
      for (var seed = 1; seed <= 20; seed++) {
        final line = _drifting(_route([(0, 2000)]), 3, seed);

        expect(turnsOf(line), isEmpty, reason: 'seed $seed');
      }
    });

    test(
      'a real corner is found in 90 % of drifting 3 m noise, never wrong',
      () {
        var found = 0;
        for (var seed = 1; seed <= 40; seed++) {
          final line = _drifting(_route([(0, 400), (90, 400)]), 3, seed);

          final turns = turnsOf(line)!;

          // Silent is allowed (the miss rate is checked below); a wrong side,
          // another kind or a second turn is not.
          expect(turns.length, lessThanOrEqualTo(1), reason: 'seed $seed');
          for (final t in turns) {
            expect(t.kind, TurnKind.right, reason: 'seed $seed');
          }
          found += turns.length;
        }

        expect(found, greaterThanOrEqualTo(36));
      },
    );

    test('a turn within 40 m of the start is silent', () {
      expect(turnsOf(_route([(0, 30), (90, 300)])), isEmpty);
    });

    test('a turn within 40 m of the end is silent', () {
      expect(turnsOf(_route([(0, 300), (90, 30)])), isEmpty);
    });

    test('a roundabout is silent', () {
      final legs = <(double, double)>[(0, 300)];
      const parts = 24;
      for (var i = 1; i <= parts; i++) {
        legs.add((360.0 * i / parts, 2 * math.pi * 20 / parts));
      }
      legs.add((0, 300));

      expect(turnsOf(_route(legs)), isEmpty);
    });
  });

  group('too coarse', () {
    test('80 m between points: null', () {
      expect(turnsOf(_route([(0, 800), (90, 800)], step: 80)), isNull);
    });

    test('exactly 50 m between points still works', () {
      expect(turnsOf(_route([(0, 500), (90, 500)], step: 50)), isNotNull);
    });

    test('51 m between two points anywhere: null', () {
      final route = _route([(0, 300), (90, 300)]);
      route.insert(40, _p(300, 20)); // a 20 m side step, then a long gap
      final coarse = [...route.take(20), route[60], ...route.skip(61)];

      expect(turnsOf(coarse), isNull);
    });
  });

  group('edges', () {
    test('no points, one point, two points: no turns', () {
      expect(turnsOf(const []), isEmpty);
      expect(turnsOf([_p(0, 0)]), isEmpty);
      expect(turnsOf([_p(0, 0), _p(10, 0)]), isEmpty);
    });

    test('a route shorter than 100 m: no turns', () {
      expect(turnsOf(_route([(0, 40), (90, 40)])), isEmpty);
    });
  });
}
