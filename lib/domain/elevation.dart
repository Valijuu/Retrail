/// Ascent and descent of a ride from its recorded altitudes (#97, ADR 0002).
///
/// Two steps remove GPS noise: a trailing running median over the last
/// [ElevationAccumulator.windowSize] altitudes drops spikes, then a change only
/// counts once the smoothed altitude is [ElevationAccumulator.hysteresisMetres]
/// away from the last counted level. Pure Dart, units are metres.
library;

/// Total climb and drop of a ride in metres, both never negative.
class ElevationGain {
  const ElevationGain({required this.ascent, required this.descent});

  /// The gain of [altitudes] in one pass, or null when fewer than two of them
  /// are usable (non-null): a ride without altitude data has no elevation.
  /// Gives exactly the totals of feeding the list to an [ElevationAccumulator].
  static ElevationGain? of(Iterable<double?> altitudes) {
    final accumulator = ElevationAccumulator();
    altitudes.forEach(accumulator.add);
    return accumulator.gain;
  }

  /// The summed gain of every run of points that are not lift points, each
  /// run on its own (#196): the climb of a lift never counts, and a run's start
  /// is not compared with the end of the run before it. [isLift] has one flag
  /// per altitude. Null when no run has two usable altitudes.
  static ElevationGain? outsideLifts(
    List<double?> altitudes,
    List<bool> isLift,
  ) {
    ElevationGain? total;
    var run = <double?>[];
    void close() {
      final gain = ElevationGain.of(run);
      if (gain != null) {
        total = ElevationGain(
          ascent: (total?.ascent ?? 0) + gain.ascent,
          descent: (total?.descent ?? 0) + gain.descent,
        );
      }
      run = [];
    }

    for (var i = 0; i < altitudes.length; i++) {
      if (isLift[i]) {
        close();
      } else {
        run.add(altitudes[i]);
      }
    }
    close();
    return total;
  }

  final double ascent;
  final double descent;
}

/// Feeds altitudes one at a time and exposes the running [ElevationGain].
class ElevationAccumulator {
  /// Samples in the trailing median.
  static const windowSize = 5;

  /// Smallest smoothed change, in metres, that counts.
  static const hysteresisMetres = 3.0;

  final List<double> _window = [];
  double? _level;
  double _ascent = 0;
  double _descent = 0;
  int _usable = 0;

  /// An independent accumulator in the same state, to try out more altitudes
  /// without touching this one.
  ElevationAccumulator copy() => ElevationAccumulator()
    .._window.addAll(_window)
    .._level = _level
    .._ascent = _ascent
    .._descent = _descent
    .._usable = _usable;

  /// The running totals, or null until two usable altitudes were added.
  ElevationGain? get gain =>
      _usable < 2 ? null : ElevationGain(ascent: _ascent, descent: _descent);

  /// Adds the next altitude; a null one is skipped.
  void add(double? altitude) {
    if (altitude == null) return;
    _usable++;
    _window.add(altitude);
    if (_window.length > windowSize) _window.removeAt(0);

    final smoothed = upperMedian(_window);
    final level = _level;
    if (level == null) {
      _level = smoothed;
      return;
    }
    final change = smoothed - level;
    if (change.abs() < hysteresisMetres) return;
    if (change > 0) {
      _ascent += change;
    } else {
      _descent -= change;
    }
    _level = smoothed;
  }
}

/// The median of [samples], the upper one for an even count, so a 2-sample
/// window follows a real step instead of averaging it away. Shared by
/// [ElevationAccumulator] and the lift detection (#196). [samples] is not empty.
double upperMedian(List<double> samples) {
  final sorted = [...samples]..sort();
  return sorted[sorted.length ~/ 2];
}
