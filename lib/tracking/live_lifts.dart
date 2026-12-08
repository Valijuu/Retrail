import '../domain/elevation.dart';
import '../domain/lift_classifier.dart';

/// The live values of a ski or snowboard ride without its lifts (#196): runs
/// every recorded point through a [LiftClassifier] and keeps distance, top
/// speed and ascent and descent of the points that are not lift. A collaborator
/// of `RideTracker`, so neither it nor `RouteRecorder` takes on the detection.
class LiveLifts {
  final LiftClassifier _classifier = LiftClassifier();
  final List<int> _timesMs = [];
  final List<double?> _altitudes = [];
  final List<double?> _speedsKmh = [];
  final List<double> _segmentsMetres = [];
  List<bool> _flags = const [];

  double _distanceMetres = 0;
  double _maxSpeedKmh = 0;
  ElevationGain? _elevation;

  /// Whether the newest recorded point is on a lift.
  bool get onLift => _flags.isNotEmpty && _flags.last;

  /// The lift flag of every point so far, in recording order.
  List<bool> get flags => _flags;

  /// Distance of the runs: no segment that touches a lift point.
  double get distanceMetres => _distanceMetres;

  /// Top speed of the points that are not lift.
  double get maxSpeedKmh => _maxSpeedKmh;

  /// Ascent and descent of the runs, each run on its own.
  ElevationGain? get elevation => _elevation;

  /// Adds the next recorded point: taken at [timeMs], [segmentMetres] from the
  /// point before (`0` after a pause). Returns the times of earlier points the
  /// lift confirmation just marked, so the caller can mark them where they are
  /// stored; the new point's own flag is [onLift].
  List<int> add({
    required int timeMs,
    required double? altitude,
    required double? speedMs,
    required double segmentMetres,
  }) {
    final speed = speedMs ?? _speedFromSegment(timeMs, segmentMetres);
    _classifier.add((timeMs: timeMs, altitude: altitude, speedMs: speed));
    _timesMs.add(timeMs);
    _altitudes.add(altitude);
    _speedsKmh.add(speed == null ? null : speed * 3.6);
    _segmentsMetres.add(segmentMetres);

    final before = _flags;
    _flags = _classifier.flags;
    final newlyMarked = [
      for (var i = 0; i < before.length; i++)
        if (!before[i] && _flags[i]) _timesMs[i],
    ];
    _recompute();
    return newlyMarked;
  }

  // The speed over the last segment, for a fix whose provider gave none (the
  // norm on iOS); null for the first point and right after a pause (`0` m).
  double? _speedFromSegment(int timeMs, double segmentMetres) {
    if (_timesMs.isEmpty || segmentMetres <= 0) return null;
    final seconds = (timeMs - _timesMs.last) / 1000;
    return seconds > 0 ? segmentMetres / seconds : null;
  }

  // Every value from scratch: flags change backwards when a lift is confirmed.
  // Linear in the points, which is cheap at one point a second.
  void _recompute() {
    var distance = 0.0;
    var maxSpeed = 0.0;
    for (var i = 0; i < _flags.length; i++) {
      if (_flags[i]) continue;
      if (i > 0 && !_flags[i - 1]) distance += _segmentsMetres[i];
      final speed = _speedsKmh[i];
      if (speed != null && speed > maxSpeed) maxSpeed = speed;
    }
    _distanceMetres = distance;
    _maxSpeedKmh = maxSpeed;
    _elevation = ElevationGain.outsideLifts(_altitudes, _flags);
  }
}
