import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/lift_segmenter.dart';

// EXACT tests for lib/domain/lift_segmenter.sdd (#196). Synthetic tracks only.

/// Builds a ride point by point, [every] seconds apart unless told otherwise.
class _Ride {
  final points = <LiftPoint>[];
  int _t = 0;
  double _alt = 1000;

  int get length => points.length;

  void add({
    required int seconds,
    required bool lift,
    int every = 5,
    double rise = 0,
    bool noAltitude = false,
  }) {
    for (var i = 0; i < seconds ~/ every; i++) {
      _t += every * 1000;
      _alt += rise;
      points.add((
        timeMs: _t,
        altitude: noAltitude ? null : _alt,
        isLift: lift,
      ));
    }
  }

  /// One point [secondsLater] after the last.
  void point(int secondsLater, {required bool lift, double rise = 0}) {
    _t += secondsLater * 1000;
    _alt += rise;
    points.add((timeMs: _t, altitude: _alt, isLift: lift));
  }
}

/// Two minutes up a chair lift: `3` m every `5` s, `72` m in all.
void _lift(_Ride r, {int seconds = 120}) =>
    r.add(seconds: seconds, lift: true, rise: 3);

void main() {
  group('LiftSegmenter', () {
    test('no points: no flags, lift time 0, 0 lifts', () {
      final result = LiftSegmenter.clean(const []);
      expect(result.flags, isEmpty);
      expect(result.liftMs, 0);
      expect(result.liftCount, 0);
    });

    test('a ride without any lift flag keeps its flags, 0 ms and 0 lifts', () {
      final r = _Ride()..add(seconds: 300, lift: false, rise: -2);
      final result = LiftSegmenter.clean(r.points);
      expect(result.flags, everyElement(isFalse));
      expect(result.flags, hasLength(r.length));
      expect(result.liftMs, 0);
      expect(result.liftCount, 0);
    });

    test(
      'one lift of 2 minutes is 1 lift timed from its first to its last point',
      () {
        final r = _Ride()..add(seconds: 60, lift: false);
        _lift(r);
        r.add(seconds: 60, lift: false, rise: -6);
        final result = LiftSegmenter.clean(r.points);
        expect(result.liftCount, 1);
        expect(result.liftMs, 115000);
        expect(result.flags.where((f) => f), hasLength(24));
      },
    );

    test(
      'all points are lift: one stretch, from the first to the last point',
      () {
        final r = _Ride();
        _lift(r);
        final result = LiftSegmenter.clean(r.points);
        expect(result.flags, everyElement(isTrue));
        expect(result.liftCount, 1);
        expect(result.liftMs, 115000);
      },
    );

    test('two parts of one lift 40 s apart are closed into 1 lift', () {
      final r = _Ride();
      _lift(r);
      r.add(seconds: 40, lift: false, rise: 0.5);
      _lift(r);
      final result = LiftSegmenter.clean(r.points);
      expect(result.flags, everyElement(isTrue));
      expect(result.liftCount, 1);
    });

    test('a gap of exactly 60 s is closed', () {
      final r = _Ride();
      _lift(r);
      r.point(60, lift: true, rise: 3);
      _lift(r);
      expect(LiftSegmenter.clean(r.points).liftCount, 1);
    });

    test(
      'stretches with not-lift points between them close at exactly 60 s, not at 65 s',
      () {
        _Ride ride(int gapSeconds) {
          final r = _Ride();
          _lift(r);
          // Points every 5 s in the gap; the next lift starts gapSeconds after.
          r.add(seconds: gapSeconds - 5, lift: false, rise: 0.5);
          _lift(r);
          return r;
        }

        expect(LiftSegmenter.clean(ride(60).points).liftCount, 1);
        expect(LiftSegmenter.clean(ride(65).points).liftCount, 2);
      },
    );

    test('two stretches 61 s apart are 2 lifts', () {
      final r = _Ride();
      _lift(r);
      r.point(61, lift: true, rise: 3);
      _lift(r);
      expect(LiftSegmenter.clean(r.points).liftCount, 2);
    });

    test('a stretch of 60 s rising 40 m is dropped', () {
      final r = _Ride()..add(seconds: 60, lift: false);
      r.add(seconds: 65, lift: true, rise: 40 / 12);
      r.add(seconds: 60, lift: false, rise: -6);
      final result = LiftSegmenter.clean(r.points);
      expect(result.flags, everyElement(isFalse));
      expect(result.liftCount, 0);
      expect(result.liftMs, 0);
    });

    test('a stretch of 2 minutes rising only 25 m is dropped', () {
      final r = _Ride()..add(seconds: 125, lift: true, rise: 25 / 24);
      expect(LiftSegmenter.clean(r.points).liftCount, 0);
    });

    test('a stretch of exactly 90 s rising 30 m is kept', () {
      // Flat ground before and after, so the median at its ends is exact.
      final r = _Ride()..add(seconds: 30, lift: false);
      r.add(seconds: 95, lift: true, rise: 30 / 18);
      r.add(seconds: 30, lift: false);
      final result = LiftSegmenter.clean(r.points);
      expect(result.liftCount, 1);
      expect(result.liftMs, 90000);
    });

    test(
      'the last 3 points of a stretch that already go downhill are no lift',
      () {
        final r = _Ride();
        _lift(r);
        final top = r.length;
        r.add(seconds: 15, lift: true, rise: -6);
        r.add(seconds: 60, lift: false, rise: -6);
        final flags = LiftSegmenter.clean(r.points).flags;
        expect(flags.sublist(0, top), everyElement(isTrue));
        expect(flags.sublist(top), everyElement(isFalse));
      },
    );

    test('one altitude spike inside a stretch does not move its end', () {
      final r = _Ride();
      _lift(r, seconds: 60);
      r.point(5, lift: true, rise: 60);
      r.point(5, lift: true, rise: -57);
      _lift(r, seconds: 60);
      final flags = LiftSegmenter.clean(r.points).flags;
      expect(flags, everyElement(isTrue));
    });

    test(
      'a stretch without any altitude is neither trimmed nor dropped for its climb',
      () {
        final r = _Ride()..add(seconds: 120, lift: true, noAltitude: true);
        final result = LiftSegmenter.clean(r.points);
        expect(result.flags, everyElement(isTrue));
        expect(result.liftCount, 1);
      },
    );

    test('points outside lifts and closed gaps keep their flag', () {
      final r = _Ride()..add(seconds: 60, lift: false);
      final before = r.length;
      _lift(r);
      final after = r.length;
      r.add(seconds: 120, lift: false, rise: -6);
      final flags = LiftSegmenter.clean(r.points).flags;
      expect(flags.sublist(0, before), everyElement(isFalse));
      expect(flags.sublist(after), everyElement(isFalse));
    });

    test('cleaning its own output again gives the same flags', () {
      final r = _Ride()..add(seconds: 60, lift: false);
      _lift(r);
      r.add(seconds: 15, lift: true, rise: -6);
      r.add(seconds: 40, lift: false);
      r.add(seconds: 60, lift: true, rise: 2);
      r.add(seconds: 60, lift: false, rise: -6);
      final once = LiftSegmenter.clean(r.points);
      final again = LiftSegmenter.clean([
        for (var i = 0; i < r.length; i++)
          (
            timeMs: r.points[i].timeMs,
            altitude: r.points[i].altitude,
            isLift: once.flags[i],
          ),
      ]);
      expect(again.flags, once.flags);
      expect(again.liftCount, once.liftCount);
      expect(again.liftMs, once.liftMs);
    });
  });
}
