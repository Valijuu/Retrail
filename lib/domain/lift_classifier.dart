import 'dart:collection';

import 'elevation.dart';

/// One recorded fix as the lift detection sees it: when it was taken, its
/// altitude in metres and its speed in m/s, each of the two possibly missing.
typedef LiftSample = ({int timeMs, double? altitude, double? speedMs});

/// Tells live, sample by sample, whether a ski or snowboard ride is on a lift
/// (#196, `lift_classifier.sdd`, ADR 0004).
///
/// A trailing window of the good samples (altitude and speed both known) is
/// judged on every good sample: a lift starts on a net rise of
/// [startRiseM] at an even speed in range, and continues while the window
/// still rises. Confirming a lift marks every sample from the window's oldest
/// good sample on.
class LiftClassifier {
  /// Length of the trailing window.
  static const windowMs = 60000;

  /// Shortest span a window needs before it is judged.
  static const minWindowSpanMs = 55000;

  /// Fewest good samples a window needs before it is judged.
  static const minWindowSamples = 4;

  /// Altitudes in the smoothing median.
  static const medianSize = ElevationAccumulator.windowSize;

  /// Net rise of a window that starts a lift.
  static const startRiseM = 25.0;

  /// Slowest median speed of a lift.
  static const minSpeedKmh = 3.0;

  /// Fastest median speed of a lift.
  static const maxSpeedKmh = 45.0;

  /// Largest spread (90th minus 10th percentile) of the speeds of a lift.
  static const maxSpreadKmh = 5.0;

  /// Longest gap after the last good sample that a lift holds over.
  static const maxGapMs = 30000;

  /// Lower percentile of the robust speed spread.
  static const spreadLowPercentile = 0.1;

  /// Upper percentile of the robust speed spread.
  static const spreadHighPercentile = 0.9;

  // Speed in km/h per m/s.
  static const _kmhPerMs = 3.6;

  // Floating-point slack, so `15 / 3.6 * 3.6` still counts as `15`.
  static const _epsilon = 1e-9;

  final List<bool> _flags = [];
  final List<double> _altitudes = [];
  final List<_Good> _window = [];
  int? _lastTimeMs;
  int? _lastGoodMs;
  bool _inLift = false;

  /// One flag per sample given so far, true when that sample is on a lift: a
  /// live view, which later samples extend and a confirmed lift changes.
  List<bool> get flags => UnmodifiableListView(_flags);

  /// Adds the next sample and updates the flags.
  void add(LiftSample sample) {
    final last = _lastTimeMs;
    if (last != null && sample.timeMs <= last) {
      _flags.add(_flags.last);
      return;
    }
    _lastTimeMs = sample.timeMs;

    final altitude = sample.altitude;
    double? smoothed;
    if (altitude != null) {
      _altitudes.add(altitude);
      if (_altitudes.length > medianSize) _altitudes.removeAt(0);
      smoothed = upperMedian(_altitudes);
    }

    final speedMs = sample.speedMs;
    final index = _flags.length;
    _flags.add(false);

    if (_inLift && sample.timeMs - _lastGoodMs! > maxGapMs) {
      _inLift = false;
      _window.clear();
    }
    if (smoothed == null || speedMs == null) {
      _flags[index] = _inLift;
      return;
    }

    _lastGoodMs = sample.timeMs;
    _window
      ..add((
        index: index,
        timeMs: sample.timeMs,
        altitude: smoothed,
        speedKmh: speedMs * _kmhPerMs,
      ))
      ..removeWhere((g) => g.timeMs < sample.timeMs - windowMs);

    _inLift = _qualifies();
    if (_inLift) {
      for (var i = _liftStartIndex(); i <= index; i++) {
        _flags[i] = true;
      }
    }
  }

  // The oldest good sample of the window whose speed lies within the window's
  // 10th to 90th percentile: the outlier a robust spread lets through (the last
  // step in the queue, the last one on foot) is not marked.
  int _liftStartIndex() {
    final (:low, :high) = _robustBand(_sortedSpeeds());
    return _window
        .firstWhere(
          (g) => g.speedKmh >= low - _epsilon && g.speedKmh <= high + _epsilon,
        )
        .index;
  }

  List<double> _sortedSpeeds() => [for (final g in _window) g.speedKmh]..sort();

  // The 10th and 90th percentile of the sorted [speeds].
  static ({double low, double high}) _robustBand(List<double> speeds) => (
    low: _percentile(speeds, spreadLowPercentile),
    high: _percentile(speeds, spreadHighPercentile),
  );

  bool _qualifies() {
    final oldest = _window.first;
    final newest = _window.last;
    if (newest.timeMs - oldest.timeMs < minWindowSpanMs ||
        _window.length < minWindowSamples) {
      return false;
    }
    final rise = newest.altitude - oldest.altitude;
    final enoughRise = _inLift ? rise > 0 : rise >= startRiseM - _epsilon;
    if (!enoughRise) return false;

    final speeds = _sortedSpeeds();
    final median = upperMedian(speeds);
    final (:low, :high) = _robustBand(speeds);
    final spread = high - low;
    return median >= minSpeedKmh - _epsilon &&
        median <= maxSpeedKmh + _epsilon &&
        spread <= maxSpreadKmh + _epsilon;
  }

  // Nearest-rank percentile of the sorted [values].
  static double _percentile(List<double> values, double p) {
    final rank = (p * values.length).ceil().clamp(1, values.length);
    return values[rank - 1];
  }
}

typedef _Good = ({int index, int timeMs, double altitude, double speedKmh});
