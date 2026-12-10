import 'package:meta/meta.dart';

import 'best_splits.dart';
import 'follow_direction.dart';
import 'route_progress.dart';

/// What a cue is about; the announcer plays them in this order: a turn first
/// (it is time-critical), then distance, time and route cues.
enum NavigationCueKind { turn, distance, time, route }

/// One spoken cue: the clips to play one after the other.
class NavigationCue {
  const NavigationCue(this.kind, this.clips, {this.gapMs});

  final NavigationCueKind kind;
  final List<String> clips;

  /// The measured gap a time cue (or the finish) speaks, for logs and checks.
  final int? gapMs;
}

/// What the planner learns from one fix.
class NavigationFrame {
  const NavigationFrame({
    required this.progress,
    required this.direction,
    required this.atMs,
    required this.routeTimeMs,
    required this.fixAgeMs,
    required this.accuracyM,
  });

  final RouteProgress progress;
  final FollowDirection direction;

  /// Ride clock in milliseconds, pauses excluded.
  final int atMs;

  /// Time on the route so far, pauses excluded.
  final int routeTimeMs;
  final int fixAgeMs;
  final double accuracyM;
}

/// Older than this, a fix is not used.
const int cueFixMaxAgeMs = 10000;

/// Less accurate than this, a fix is not used.
const double cueFixMaxAccuracyM = 30;

/// Off or on the route for longer than this, "route left" / "route back" is due.
const int cueRouteChangeMs = 10000;

/// Further on than this at a rejoin after an off-route stretch is a shortcut:
/// twice the off-route threshold, so a parallel drift beside the route is not.
const double rejoinMaxAdvanceM = 2 * followOffRouteThresholdM;

/// A rejoin may be further on than [rejoinMaxAdvanceM] by this many times the
/// rider's own average pace over the time since the last on-route fix.
const double rejoinPaceFactor = 1.5;

/// After a gap in the fixes the follow tracker's progress catches up in steps;
/// a fast step within this is not taken for a shortcut.
const int cueCatchUpMs = 180000;

/// "Finish reached" is spoken within this of the route's end, not at the
/// finish radius of the screen: at walking pace that radius is 20 s early.
const double navigationFinishRadiusM = 5;

/// At the finish, the gap is left out when the best ride took longer than
/// this for the last metres.
const int navigationFinishDwellMs = 5000;

/// Or within the finish radius once the rider stood still this long.
const int navigationSettleMs = 10000;

/// Less progress than this over [navigationSettleMs] is standing still (GPS
/// noise creeps along the route; a walker adds only about a metre per fix).
const double settleProgressM = 2;

/// Longer than this between two usable fixes is a gap, and a jump.
const int cueFixGapMs = 10000;

/// Remaining distances announced on every route that is long enough: every
/// kilometre from 9 km left, then 500, 100 and 50 m.
const List<int> distanceMarksM = [
  9000,
  8000,
  7000,
  6000,
  5000,
  4000,
  3000,
  2000,
  1000,
  500,
  100,
  50,
];

/// "Kilometres left" marks of a route over 10 km: from 50 km left down to
/// 10 km left in steps of 5 km.
const List<int> kmLeftMarksM = [
  50000,
  45000,
  40000,
  35000,
  30000,
  25000,
  20000,
  15000,
  10000,
];

/// A route this long or shorter gets no "kilometres left" cues.
const double kmLeftMinRouteM = 10000;

/// The time comparison runs at every kilometre left (right after that
/// distance), every half on a short route.
const double timeMarkM = 1000;
const double shortTimeMarkM = 500;
const double shortRouteM = 3000;

/// A route shorter than this compares once, at half its length: every 500 m
/// would fall on the finish.
const double halfwayRouteM = 1000;

/// A gap under this is "level"; up to [gapMaxMs] it is spoken in steps of
/// [gapStepMs]; above it, "more than a minute".
const int levelBelowMs = 2500;
const int gapStepMs = 5000;
const int gapMaxMs = 60000;

/// Milliseconds in a second, metres in a kilometre.
const int msPerSecond = 1000;
const int mPerKm = 1000;

/// Clip ids; each one is a file of the announcer's clip set.
const String levelClip = 'level';
const String aheadSide = 'ahead';
const String behindSide = 'behind';
const String moreThanMinuteSuffix = 'more';
const String remainingClipPrefix = 'remaining_';
const String kmLeftClipPrefix = 'km_left_';
const String finishClip = 'finish';
const String routeLeftClip = 'route_left';
const String routeBackClip = 'route_back';
const String timeOffClip = 'time_off';

/// Why the time comparison ended in the middle of a ride.
enum TimeOffReason { leftRoute, shortcut, turnaround }

/// Whether the time comparison runs: [running]; [off] after [TimeOffReason]
/// until the finish; [unavailable] from the start (a loop, or no best ride).
enum TimeComparison { running, off, unavailable }

/// The clip for the gap of [gapMs] (route time minus the best ride's time).
String gapClip(int gapMs) {
  final size = gapMs.abs();
  if (size < levelBelowMs) return levelClip;
  final side = gapMs < 0 ? aheadSide : behindSide;
  if (size > gapMaxMs) return '${side}_$moreThanMinuteSuffix';
  final roundedMs = (size / gapStepMs).round() * gapStepMs;
  return '${side}_${roundedMs ~/ msPerSecond}';
}

/// Tracks how long the rider has been off or on the route and says when
/// "route left" or "route back" is due; each is announced once per change.
class _RouteChangeTracker {
  int? _offSinceMs;
  int? _onSinceMs;
  int? _lastFixAtMs;
  bool _leftAnnounced = false;

  /// A usable fix at [atMs]. After a gap the unconfirmed off- or on-route time
  /// starts again: what happened in the gap is unknown. An announced "route
  /// left" stays, so a later confirmed return is still told.
  void fixAt(int atMs) {
    final last = _lastFixAtMs;
    if (last != null && atMs - last > cueFixGapMs) {
      _offSinceMs = null;
      _onSinceMs = null;
    }
    _lastFixAtMs = atMs;
  }

  /// True once, when the rider has been off the route for long enough.
  bool leftDue(int atMs) {
    _onSinceMs = null;
    final since = _offSinceMs ??= atMs;
    if (_leftAnnounced || atMs - since <= cueRouteChangeMs) return false;
    _leftAnnounced = true;
    return true;
  }

  /// True once, when the rider has been back on the route for long enough
  /// after "route left" was announced.
  bool backDue(int atMs) {
    _offSinceMs = null;
    if (!_leftAnnounced) return false;
    final since = _onSinceMs ??= atMs;
    if (atMs - since <= cueRouteChangeMs) return false;
    _leftAnnounced = false;
    _onSinceMs = null;
    return true;
  }
}

/// Decides which cue is due after each fix of a follow (Spec #166).
///
/// Distances are measured as the follow sees them: done = route length minus
/// the remaining distance, so a loop joined mid-way counts from its join. The
/// time comparison is relative to the first usable fix: the rider's time since
/// then against the best ride's time over the same stretch.
class NavigationCuePlanner {
  NavigationCuePlanner({
    required this.routeLengthM,
    required this.isLoop,
    this.best,
    this.lapFromStart = false,
  });

  final double routeLengthM;

  /// A loop joined at its start, compared like a line: one lap measured from
  /// the start along the route. The follow tracker ends the lap at its finish
  /// radius and then shows nothing left, so the metres come from the position
  /// along the route instead (#166).
  final bool lapFromStart;
  final BestSplits? best;

  final _routeChange = _RouteChangeTracker();

  /// Furthest point reached; a mark counts only when this passes it.
  double? _furthestM;
  int? _furthestRouteTimeMs;
  double? _lastOnM;
  int? _lastOnAtMs;
  double? _firstM;
  int? _firstAtMs;
  ({double doneM, int routeTimeMs})? _origin;
  int? _lastGapAtMs;
  double? _anchorM;
  int? _anchorAtMs;
  bool _wasOff = false;
  bool _resumed = false;
  final bool isLoop;
  TimeOffReason? _offReason;
  bool _endedNow = false;
  bool _finished = false;

  /// The last fix inside the finish radius that did not count as arrived yet:
  /// what [finishOnStop] speaks from when the ride ends there.
  ({NavigationFrame frame, double doneM, bool jumped})? _nearFinish;
  FollowDirection? _direction;

  /// Where the time comparison counts from; null until there is one. For the
  /// cue simulation, which checks each spoken gap against the truth.
  @visibleForTesting
  double? get comparedFromM => _origin?.doneM;

  /// The stretch and both times of the last gap computed, for the ride's trace
  /// (#212, #213): the rider's route time and the best ride's elapsed time from
  /// the origin [fromM] to [toM]. Null until a gap was computed, and again
  /// after a jump or a turnaround.
  ({double fromM, double toM, int riderMs, int bestMs})? lastComparison;

  /// The state of the time comparison, for the chip on the follow screen.
  TimeComparison get timeComparison => best == null || isLoop
      ? TimeComparison.unavailable
      : _offReason == null
      ? TimeComparison.running
      : TimeComparison.off;

  /// Why the time comparison ended; null while it runs or was never there.
  TimeOffReason? get timeOffReason => _offReason;

  /// Whether the last [update] was a jump (a gap, a rejoin, a pause or too
  /// fast): cues computed before it are no longer true.
  bool lastUpdateJumped = false;

  /// The metres done in the direction of travel at the last [update], or null
  /// when that fix was not used (off the route, poor, old, finished): what the
  /// turn hints (#193) need to follow the same progress.
  double? lastDoneM;

  /// The ride ended inside the finish radius before "finish reached" was
  /// spoken (the rider stopped the recording within the 5 m or the standstill
  /// window): the finish cue now, once; null when not near the finish.
  NavigationCue? finishOnStop() {
    final near = _nearFinish;
    if (_finished || near == null) return null;
    _finished = true;
    return _finish(near.frame, near.doneM, jumped: near.jumped);
  }

  /// The ride resumed after a pause: the next fix is a jump without the speed
  /// check, so a mark reached during the pause is not announced.
  void resumed() => _resumed = true;

  /// The cues due after [frame]; empty when nothing is sure or due.
  List<NavigationCue> update(NavigationFrame frame) {
    lastUpdateJumped = false;
    lastDoneM = null;
    if (_finished || !_usable(frame)) return const [];
    final progress = frame.progress;
    _routeChange.fixAt(frame.atMs);
    _endedNow = false;
    if (progress.isOffRoute) return _whileOff(frame);
    final cues = <NavigationCue>[
      if (_routeChange.backDue(frame.atMs)) _routeBackCue,
    ];
    final doneM = lapFromStart
        ? _lapDoneM(progress.alongM)
        : routeLengthM - progress.remainingM;
    lastDoneM = doneM;
    if (_direction != null && frame.direction != _direction) _flipped();
    _direction = frame.direction;
    final furthestM = _furthestM;
    if (furthestM != null) {
      final jumped = _jumped(frame, doneM);
      lastUpdateJumped = jumped;
      // A gap computed before a jump no longer explains what comes next.
      if (jumped) lastComparison = null;
      if (!jumped) _origin ??= _originAt(furthestM, _furthestRouteTimeMs);
      _nearFinish = progress.isFinished
          ? (frame: frame, doneM: doneM, jumped: jumped)
          : null;
      if (progress.isFinished && _arrived(frame, doneM)) {
        _finished = true;
        cues.add(_finish(frame, doneM, jumped: jumped));
      } else if (!jumped && doneM > furthestM) {
        cues.addAll([
          ?_distanceMark(furthestM, doneM),
          ?_timeMark(furthestM, doneM, frame),
        ]);
      }
    }
    if (furthestM == null || doneM > furthestM) {
      _furthestM = doneM;
      _furthestRouteTimeMs = frame.routeTimeMs;
    }
    final anchorM = _anchorM;
    if (anchorM == null || doneM > anchorM + settleProgressM) {
      _anchorM = doneM;
      _anchorAtMs = frame.atMs;
    }
    _lastOnM = doneM;
    _lastOnAtMs = frame.atMs;
    _firstM ??= doneM;
    _firstAtMs ??= frame.atMs;
    _wasOff = false;
    _resumed = false;
    if (_endedNow) cues.add(_timeOffCue);
    return cues;
  }

  static const _routeLeftCue = NavigationCue(NavigationCueKind.route, [
    routeLeftClip,
  ]);
  static const _timeOffCue = NavigationCue(NavigationCueKind.route, [
    timeOffClip,
  ]);
  static const _routeLeftTimeOffCue = NavigationCue(NavigationCueKind.route, [
    routeLeftClip,
    timeOffClip,
  ]);
  static const _routeBackCue = NavigationCue(NavigationCueKind.route, [
    routeBackClip,
  ]);

  bool _usable(NavigationFrame frame) =>
      frame.direction != FollowDirection.undecided &&
      frame.progress.hasJoined &&
      frame.fixAgeMs <= cueFixMaxAgeMs &&
      frame.accuracyM <= cueFixMaxAccuracyM;

  /// The origin of the time comparison: the furthest point at which the best
  /// ride has a split, so a rider who joined before the best ride's first
  /// sample is still compared from there on.
  ({double doneM, int routeTimeMs})? _originAt(double doneM, int? routeTimeMs) {
    if (routeTimeMs == null || best?.timeAtM(doneM) == null) return null;
    return (doneM: doneM, routeTimeMs: routeTimeMs);
  }

  /// The rider turned around: the best ride of the old direction no longer
  /// applies, and the new direction starts from a fresh baseline.
  void _flipped() {
    _endTime(TimeOffReason.turnaround);
    lastComparison = null;
    _furthestM = null;
    _lastOnM = null;
    _lastOnAtMs = null;
    // Metres of the old direction: the standstill anchor and the pace start.
    _anchorM = null;
    _anchorAtMs = null;
    _firstM = null;
    _firstAtMs = null;
  }

  List<NavigationCue> _whileOff(NavigationFrame frame) {
    _wasOff = true;
    if (!_routeChange.leftDue(frame.atMs)) return const [];
    return [
      _endTime(TimeOffReason.leftRoute) ? _routeLeftTimeOffCue : _routeLeftCue,
    ];
  }

  /// The rider's average pace so far, metres per second; zero at the start.
  double get _paceMps {
    final fromM = _firstM, fromMs = _firstAtMs;
    final toM = _lastOnM, toMs = _lastOnAtMs;
    if (fromM == null || fromMs == null || toM == null || toMs == null) {
      return 0;
    }
    final seconds = (toMs - fromMs) / msPerSecond;
    return seconds <= 0 ? 0 : (toM - fromM) / seconds;
  }

  /// Whether the step since the last on-route fix is a jump. Progress faster
  /// than anyone rides also turns the time comparison off.
  bool _jumped(NavigationFrame frame, double doneM) {
    if (_resumed) return true;
    final fromM = _lastOnM!, fromMs = _lastOnAtMs!;
    final seconds = (frame.atMs - fromMs) / msPerSecond;
    if (seconds <= 0) return true;
    final advanceM = doneM - fromM;
    if (frame.atMs - fromMs > cueFixGapMs) _lastGapAtMs = frame.atMs;
    final inCatchUp =
        _lastGapAtMs != null && frame.atMs - _lastGapAtMs! <= cueCatchUpMs;
    final tooFast = advanceM > plausibleSpeedMaxMps * seconds;
    final cutShort =
        _wasOff &&
        advanceM > rejoinMaxAdvanceM + rejoinPaceFactor * _paceMps * seconds;
    // Too fast is always a jump; while the tracker catches up after a gap it
    // keeps the time comparison.
    if ((tooFast && !inCatchUp) || cutShort) {
      _endTime(TimeOffReason.shortcut);
      return true;
    }
    if (tooFast) return true;
    return _wasOff || frame.atMs - fromMs > cueFixGapMs;
  }

  /// On a loop compared from its start: metres since the start. The tracker
  /// lays a loop out twice, and which lap the join falls in depends on the
  /// direction (riding it in reverse starts on the second), so the lap the
  /// first fix is nearest to the start of counts as zero.
  double _lapDoneM(double alongM) {
    final base = _lapBaseM ??= (alongM / routeLengthM).round() * routeLengthM;
    return (alongM - base).clamp(0.0, routeLengthM);
  }

  double? _lapBaseM;

  /// The rider is at the end for the voice: within [navigationFinishRadiusM] of
  /// it, or within the finish radius and standing still for [navigationSettleMs]
  /// (stopped a little short of the end).
  bool _arrived(NavigationFrame frame, double doneM) {
    final remainingM = routeLengthM - doneM;
    if (remainingM <= navigationFinishRadiusM) return true;
    final anchorAt = _anchorAtMs;
    return remainingM <= followFinishRadiusM &&
        anchorAt != null &&
        frame.atMs - anchorAt >= navigationSettleMs;
  }

  /// Ends the time comparison; true when it had been running, so the rider is
  /// told once.
  bool _endTime(TimeOffReason reason) {
    if (timeComparison != TimeComparison.running) return false;
    _offReason = reason;
    _endedNow = true;
    return true;
  }

  NavigationCue? _distanceMark(double fromM, double toM) {
    final before = routeLengthM - fromM, after = routeLengthM - toM;
    final marks = [
      for (final m in distanceMarksM)
        if (m < routeLengthM) (m, '$remainingClipPrefix$m'),
      if (routeLengthM > kmLeftMinRouteM)
        for (final m in kmLeftMarksM)
          if (m < routeLengthM) (m, '$kmLeftClipPrefix${m ~/ mPerKm}'),
    ];
    String? clip;
    var clipMarkM = double.infinity;
    for (final (markM, id) in marks) {
      if (before > markM && after <= markM && markM < clipMarkM) {
        clip = id;
        clipMarkM = markM.toDouble();
      }
    }
    return clip == null
        ? null
        : NavigationCue(NavigationCueKind.distance, [clip]);
  }

  NavigationCue? _timeMark(double fromM, double toM, NavigationFrame frame) {
    final double markM;
    if (routeLengthM >= shortRouteM) {
      // At each kilometre left: the distance cue comes first, then the gap.
      final leftBefore = routeLengthM - fromM, leftAfter = routeLengthM - toM;
      final kmLeft = (leftBefore / timeMarkM).ceil() - 1;
      if (kmLeft < 1 || kmLeft * timeMarkM < leftAfter) return null;
      markM = routeLengthM - kmLeft * timeMarkM;
    } else {
      final every = routeLengthM < halfwayRouteM
          ? routeLengthM / 2
          : shortTimeMarkM;
      markM = (toM / every).floor() * every;
    }
    if (markM <= fromM || markM <= 0 || markM >= routeLengthM) return null;
    final gap = _gapAt(toM, frame);
    return gap == null
        ? null
        : NavigationCue(NavigationCueKind.time, [gapClip(gap)], gapMs: gap);
  }

  NavigationCue _finish(
    NavigationFrame frame,
    double doneM, {
    required bool jumped,
  }) {
    // The best ride may dwell in the last metres (it stood at the end before it
    // stopped recording); the spot we compare at is then not the finish time.
    final dwellMs = best?.elapsedMs(doneM, routeLengthM);
    // A finish reached in a jump (a gap, a rejoin, too fast) has no sure time.
    final gap = jumped || (dwellMs != null && dwellMs > navigationFinishDwellMs)
        ? null
        : _gapAt(doneM, frame);
    // The finish also ends a running comparison, and says so (#166).
    final comparing = timeComparison == TimeComparison.running;
    return NavigationCue(NavigationCueKind.distance, [
      finishClip,
      if (gap != null) gapClip(gap),
      if (comparing) timeOffClip,
    ], gapMs: gap);
  }

  /// The rider's time since the origin minus the best ride's over the same
  /// stretch, or null when there is nothing fair to compare.
  int? _gapAt(double doneM, NavigationFrame frame) {
    if (timeComparison != TimeComparison.running) return null;
    final reference = best, origin = _origin;
    if (reference == null || origin == null) return null;
    final bestMs = reference.elapsedMs(origin.doneM, doneM);
    if (bestMs == null) return null;
    final riderMs = frame.routeTimeMs - origin.routeTimeMs;
    lastComparison = (
      fromM: origin.doneM,
      toM: doneM,
      riderMs: riderMs,
      bestMs: bestMs,
    );
    return riderMs - bestMs;
  }
}
