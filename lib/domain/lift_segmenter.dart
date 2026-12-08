import '../data/db/app_database.dart' show Trackpoint;
import 'elevation.dart';

/// One saved point of a ride as the lift clean-up sees it.
typedef LiftPoint = ({int timeMs, double? altitude, bool isLift});

/// The cleaned lift flags of a ride, one per point, with its lift time and
/// number of lifts.
typedef LiftSegments = ({List<bool> flags, int liftMs, int liftCount});

/// Cleans up the live lift flags of a whole ski or snowboard ride after it
/// ended (#196, `lift_segmenter.sdd`, ADR 0004): closes short gaps, trims each
/// stretch to its top, drops stretches too short or too flat to be a lift.
abstract final class LiftSegmenter {
  /// Longest gap between two stretches that still makes them one lift.
  static const maxGapMs = 60000;

  /// Shortest lift, first to last point.
  static const minDurationMs = 90000;

  /// Smallest net climb of a lift.
  static const minClimbM = 30.0;

  /// Points in the centred median that smooths the altitude.
  static const medianSize = ElevationAccumulator.windowSize;

  // Floating-point slack, so a climb of `30` m built from fractions counts.
  static const _epsilon = 1e-9;

  // Points on each side of a point in its centred median.
  static const _medianReach = medianSize ~/ 2;

  /// The points of a saved ride with their lift flags cleaned up, in their
  /// order, and the ride's lift time and count, none of both when no lift is
  /// left (#196).
  static ({List<Trackpoint> trackpoints, int? liftMs, int? liftCount})
  cleanRide(List<Trackpoint> points) {
    final result = clean([
      for (final p in points)
        (timeMs: p.timestamp, altitude: p.altitude, isLift: p.isLift),
    ]);
    final lifts = result.liftCount > 0;
    return (
      trackpoints: [
        for (var i = 0; i < points.length; i++)
          points[i].copyWith(isLift: result.flags[i]),
      ],
      liftMs: lifts ? result.liftMs : null,
      liftCount: lifts ? result.liftCount : null,
    );
  }

  /// The cleaned flags of [points], given in time order.
  static LiftSegments clean(List<LiftPoint> points) {
    final flags = [for (final p in points) p.isLift];
    final smoothed = _smoothedAltitudes(points);

    var stretches = _closeGaps(points, flags, _stretches(points, flags));
    stretches = [
      for (final s in stretches) _trimmed(s, points, smoothed, flags),
    ];

    var liftMs = 0;
    var liftCount = 0;
    for (final s in stretches) {
      final durationMs = points[s.last].timeMs - points[s.first].timeMs;
      if (_isTooShortOrFlat(durationMs, _climb(s, smoothed))) {
        _setFlags(flags, s.first, s.last, false);
        continue;
      }
      liftMs += durationMs;
      liftCount++;
    }
    return (flags: flags, liftMs: liftMs, liftCount: liftCount);
  }

  // Runs of consecutive lift flags, first and last index inclusive. Two lift
  // points more than [maxGapMs] apart in time belong to different runs.
  static List<_Stretch> _stretches(List<LiftPoint> points, List<bool> flags) {
    final result = <_Stretch>[];
    int? start;
    for (var i = 0; i <= flags.length; i++) {
      final lift = i < flags.length && flags[i];
      final split =
          lift &&
          start != null &&
          points[i].timeMs - points[i - 1].timeMs > maxGapMs;
      if (start != null && (!lift || split)) {
        result.add((first: start, last: i - 1));
        start = null;
      }
      if (lift && start == null) start = i;
    }
    return result;
  }

  // Joins stretches at most [maxGapMs] apart and marks the points between.
  static List<_Stretch> _closeGaps(
    List<LiftPoint> points,
    List<bool> flags,
    List<_Stretch> stretches,
  ) {
    final result = <_Stretch>[];
    for (final s in stretches) {
      final previous = result.isEmpty ? null : result.last;
      if (previous != null &&
          points[s.first].timeMs - points[previous.last].timeMs <= maxGapMs) {
        _setFlags(flags, previous.last + 1, s.first - 1, true);
        result.last = (first: previous.first, last: s.last);
      } else {
        result.add(s);
      }
    }
    return result;
  }

  // Ends [s] at its top: the highest smoothed altitude and, among the points the
  // median flattens to the same value, the highest recorded one (the last on a
  // tie). The points after the top are no lift.
  static _Stretch _trimmed(
    _Stretch s,
    List<LiftPoint> points,
    List<double?> smoothed,
    List<bool> flags,
  ) {
    int? top;
    for (var i = s.first; i <= s.last; i++) {
      final altitude = smoothed[i];
      if (altitude == null) continue;
      final best = top == null ? null : smoothed[top]!;
      if (best == null ||
          altitude > best ||
          (altitude == best && points[i].altitude! >= points[top!].altitude!)) {
        top = i;
      }
    }
    if (top == null) return s;
    _setFlags(flags, top + 1, s.last, false);
    return (first: s.first, last: top);
  }

  // Sets the flags from index [first] to [last], both inclusive, to [value].
  static void _setFlags(List<bool> flags, int first, int last, bool value) {
    for (var i = first; i <= last; i++) {
      flags[i] = value;
    }
  }

  // A lift needs [minDurationMs] and, when its altitude is known (a non-null
  // [climb]), [minClimbM] of net climb.
  static bool _isTooShortOrFlat(int durationMs, double? climb) =>
      durationMs < minDurationMs ||
      (climb != null && climb < minClimbM - _epsilon);

  // Smoothed altitude of the last minus the first point of [s], or null when
  // the stretch has no altitude at all.
  static double? _climb(_Stretch s, List<double?> smoothed) {
    double? first;
    double? last;
    for (var i = s.first; i <= s.last; i++) {
      final altitude = smoothed[i];
      if (altitude == null) continue;
      first ??= altitude;
      last = altitude;
    }
    return first == null ? null : last! - first;
  }

  // A median of [medianSize] altitudes centred on each point; null for a point
  // without altitude.
  static List<double?> _smoothedAltitudes(List<LiftPoint> points) {
    return [
      for (var i = 0; i < points.length; i++)
        if (points[i].altitude == null)
          null
        else
          upperMedian([
            for (
              var j = (i - _medianReach).clamp(0, points.length - 1);
              j <= (i + _medianReach).clamp(0, points.length - 1);
              j++
            )
              ?points[j].altitude,
          ]),
    ];
  }
}

typedef _Stretch = ({int first, int last});
