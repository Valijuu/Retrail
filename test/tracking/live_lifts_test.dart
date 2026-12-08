import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/elevation.dart';
import 'package:retrail/domain/lift_classifier.dart';
import 'package:retrail/tracking/live_lifts.dart';

// LiveLifts (#196): the live values of a ski or snowboard ride without its
// lifts. Synthetic points every 5 s, 10 m apart.
void main() {
  late LiveLifts lifts;
  var t = 0;
  var alt = 1000.0;
  final marked = <int>[];

  void add(int count, {double rise = 0, double kmh = 30}) {
    for (var i = 0; i < count; i++) {
      t += 5000;
      alt += rise;
      marked.addAll(
        lifts.add(
          timeMs: t,
          altitude: alt,
          speedMs: kmh / 3.6,
          segmentMetres: 10,
        ),
      );
    }
  }

  setUp(() {
    lifts = LiveLifts();
    t = 0;
    alt = 1000;
    marked.clear();
  });

  test('a ride without a lift counts every segment, speed and climb', () {
    add(10, rise: -3);
    expect(lifts.onLift, isFalse);
    expect(
      lifts.distanceMetres,
      90,
    ); // the first point has no segment before it
    expect(lifts.maxSpeedKmh, closeTo(30, 1e-9));
    expect(lifts.elevation!.descent, greaterThan(0));
    expect(marked, isEmpty);
  });

  test(
    'on a confirmed lift the ride is on a lift and the lift counts for nothing',
    () {
      add(12, rise: -6, kmh: 35); // a run down
      final distanceBefore = lifts.distanceMetres;
      final ascentBefore = lifts.elevation!.ascent;
      add(24, rise: 3, kmh: 12); // a chair lift
      expect(lifts.onLift, isTrue);
      // Only the segment into the first lift point may still have counted.
      expect(lifts.distanceMetres, distanceBefore);
      expect(lifts.elevation!.ascent, ascentBefore);
      expect(lifts.maxSpeedKmh, closeTo(35, 1e-9));
    },
  );

  test('confirming a lift reports the earlier points it marked, once each', () {
    add(12, rise: -6, kmh: 35);
    add(24, rise: 3, kmh: 12);
    expect(marked, isNotEmpty);
    expect(marked.toSet(), hasLength(marked.length));
    // The newest point's flag is read from onLift, not reported.
    expect(marked, isNot(contains(t)));
  });

  test('the runs after a lift count again', () {
    add(24, rise: 3, kmh: 12);
    add(24, rise: -6, kmh: 35);
    expect(lifts.onLift, isFalse);
    expect(lifts.distanceMetres, greaterThan(150));
  });

  test('without a provider speed the speed comes from distance and time', () {
    // 16.7 m every 5 s is 12 km/h, up a chair lift; no point has a speed.
    for (var i = 0; i < 24; i++) {
      t += 5000;
      alt += 3;
      marked.addAll(
        lifts.add(
          timeMs: t,
          altitude: alt,
          speedMs: null,
          segmentMetres: 12 / 3.6 * 5,
        ),
      );
    }
    expect(lifts.onLift, isTrue);
  });

  test('the fallback speed counts as top speed on a run', () {
    for (var i = 0; i < 10; i++) {
      t += 5000;
      lifts.add(
        timeMs: t,
        altitude: alt - i * 6,
        speedMs: null,
        segmentMetres: 30 / 3.6 * 5,
      );
    }
    expect(lifts.maxSpeedKmh, closeTo(30, 1e-6));
  });

  test('no fallback speed right after a pause (segment of 0 m)', () {
    lifts.add(timeMs: 5000, altitude: 0, speedMs: null, segmentMetres: 0);
    lifts.add(timeMs: 10000, altitude: 0, speedMs: null, segmentMetres: 0);
    expect(lifts.maxSpeedKmh, 0);
  });

  test(
    'settling old points gives the totals of counting the whole ride (#201)',
    () {
      // Runs and lifts over 40 minutes, so many points settle on the way.
      final reference = LiftClassifier();
      final altitudes = <double?>[];
      final segments = <double>[];
      final speeds = <double>[];
      for (var cycle = 0; cycle < 4; cycle++) {
        add(30, rise: -6, kmh: 35);
        add(60, rise: 3, kmh: 12);
      }
      t = 0;
      alt = 1000;
      for (var cycle = 0; cycle < 4; cycle++) {
        for (final (n, rise, kmh) in [(30, -6.0, 35.0), (60, 3.0, 12.0)]) {
          for (var i = 0; i < n; i++) {
            t += 5000;
            alt += rise;
            reference.add((timeMs: t, altitude: alt, speedMs: kmh / 3.6));
            altitudes.add(alt);
            segments.add(10);
            speeds.add(kmh);
          }
        }
      }
      final flags = reference.flags;
      var distance = 0.0;
      var top = 0.0;
      for (var i = 0; i < flags.length; i++) {
        if (flags[i]) continue;
        if (i > 0 && !flags[i - 1]) distance += segments[i];
        if (speeds[i] > top) top = speeds[i];
      }
      final gain = ElevationGain.outsideLifts(altitudes, flags)!;
      expect(flags.where((f) => f), isNotEmpty);
      expect(lifts.distanceMetres, closeTo(distance, 1e-9));
      expect(lifts.maxSpeedKmh, closeTo(top, 1e-9));
      expect(lifts.elevation!.ascent, closeTo(gain.ascent, 1e-9));
      expect(lifts.elevation!.descent, closeTo(gain.descent, 1e-9));
    },
  );
}
