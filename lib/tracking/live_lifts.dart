import '../domain/elevation.dart';
import '../domain/lift_classifier.dart';

/// The live values of a ski or snowboard ride without its lifts (#196): runs
/// every recorded point through a [LiftClassifier] and keeps distance, top
/// speed and ascent and descent of the points that are not lift. A collaborator
/// of `RideTracker`, so neither it nor `RouteRecorder` takes on the detection.
///
/// A confirmed lift marks points back by at most [LiftClassifier.windowMs], so
/// older points are settled: they go into running totals once, and each new
/// point only recomputes the short unsettled tail (#201).
class LiveLifts {
  final LiftClassifier _classifier = LiftClassifier();
  final List<int> _timesMs = [];
  final List<double?> _altitudes = [];
  final List<double?> _speedsKmh = [];
  final List<double> _segmentsMetres = [];
  final List<bool> _flags = [];

  // The points before this index are settled and counted in [_settledTotals].
  int _settled = 0;
  int _latestMs = 0;
  final _Totals _settledTotals = _Totals();
  _Totals _totals = _Totals();

  /// Whether the newest recorded point is on a lift.
  bool get onLift => _flags.isNotEmpty && _flags.last;

  /// Distance of the runs: no segment that touches a lift point.
  double get distanceMetres => _totals.distance;

  /// Top speed of the points that are not lift.
  double get maxSpeedKmh => _totals.maxSpeed;

  /// Ascent and descent of the runs, each run on its own.
  ElevationGain? get elevation => _totals.elevation;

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
    final flags = _classifier.flags;

    final newlyMarked = <int>[];
    for (var i = _settled; i < _flags.length; i++) {
      if (!_flags[i] && flags[i]) {
        _flags[i] = true;
        newlyMarked.add(_timesMs[i]);
      }
    }
    _flags.add(flags[_flags.length]);
    _timesMs.add(timeMs);
    _altitudes.add(altitude);
    _speedsKmh.add(speed == null ? null : speed * 3.6);
    _segmentsMetres.add(segmentMetres);

    if (timeMs > _latestMs) _latestMs = timeMs;
    while (_settled < _flags.length &&
        _timesMs[_settled] < _latestMs - LiftClassifier.windowMs) {
      _addTo(_settledTotals, _settled++);
    }
    _totals = _settledTotals.copy();
    for (var i = _settled; i < _flags.length; i++) {
      _addTo(_totals, i);
    }
    return newlyMarked;
  }

  void _addTo(_Totals totals, int i) => totals.add(
    isLift: _flags[i],
    altitude: _altitudes[i],
    speedKmh: _speedsKmh[i],
    segmentMetres: _segmentsMetres[i],
  );

  // The speed over the last segment, for a fix whose provider gave none (the
  // norm on iOS); null for the first point and right after a pause (`0` m).
  double? _speedFromSegment(int timeMs, double segmentMetres) {
    if (_timesMs.isEmpty || segmentMetres <= 0) return null;
    final seconds = (timeMs - _timesMs.last) / 1000;
    return seconds > 0 ? segmentMetres / seconds : null;
  }
}

/// Running values over points added in order: what counts outside lifts.
class _Totals {
  double distance = 0;
  double maxSpeed = 0;
  double _ascent = 0;
  double _descent = 0;
  bool _hasGain = false;
  ElevationAccumulator _run = ElevationAccumulator();
  bool? _lastLift;

  _Totals copy() => _Totals()
    ..distance = distance
    ..maxSpeed = maxSpeed
    .._ascent = _ascent
    .._descent = _descent
    .._hasGain = _hasGain
    .._run = _run.copy()
    .._lastLift = _lastLift;

  void add({
    required bool isLift,
    required double? altitude,
    required double? speedKmh,
    required double segmentMetres,
  }) {
    if (isLift) {
      _closeRun();
    } else {
      if (_lastLift == false) distance += segmentMetres;
      if (speedKmh != null && speedKmh > maxSpeed) maxSpeed = speedKmh;
      _run.add(altitude);
    }
    _lastLift = isLift;
  }

  // The runs so far plus the open one; null when no run has two altitudes.
  ElevationGain? get elevation {
    final open = _run.gain;
    if (!_hasGain && open == null) return null;
    return ElevationGain(
      ascent: _ascent + (open?.ascent ?? 0),
      descent: _descent + (open?.descent ?? 0),
    );
  }

  void _closeRun() {
    final gain = _run.gain;
    if (gain != null) {
      _ascent += gain.ascent;
      _descent += gain.descent;
      _hasGain = true;
    }
    _run = ElevationAccumulator();
  }
}
