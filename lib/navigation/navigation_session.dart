import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;

import '../domain/activity_type.dart';
import '../domain/best_splits.dart';
import '../domain/follow_direction.dart';
import '../domain/navigation_cues.dart';
import '../domain/route_progress.dart';
import '../domain/turn_cues.dart';
import '../domain/turn_hints.dart';
import 'navigation_announcer.dart';

/// The announcements of one recorded follow (#166): feeds each fix to the
/// planner and the cues it gives to the announcer. The best ride's splits are
/// computed once, when the first fix with a decided direction arrives.
class NavigationSession {
  NavigationSession({
    required this.routeLengthM,
    required this.isLoop,
    required this.announcer,
    required Future<List<BestCandidate>> candidates,
    this.activity,
    this.turnsFor,
    this.onChanged,
    this.trace,
    this.detailedTrace = kDebugMode,
  }) {
    _candidates = candidates.then(
      (loaded) => _loaded = loaded,
      onError: (Object _) => _loaded = const [],
    );
    // The first cue may come within minutes; its clip must not wait for the
    // player's set-up (#191).
    unawaited(announcer.prepare());
  }

  final double routeLengthM;
  final bool isLoop;

  /// The activity the follow is recorded as: only rides of it compete for the
  /// best ride (#212); null keeps every candidate.
  final ActivityType? activity;

  /// Finds the turns of the route in a direction (off the UI isolate), or null
  /// when the route is too coarse; null here means turn hints are off (#193).
  final Future<List<Turn>?> Function(FollowDirection direction)? turnsFor;
  final TurnCuePlanner _turnPlanner = TurnCuePlanner(const []);
  FollowDirection? _turnsDirection;

  /// Bumped by every request for turns: only the latest result counts.
  int _turnsRequest = 0;

  /// The route has more than `50` m between points: no turn hints (#193).
  bool turnsTooCoarse = false;

  /// How far from the route's start the rider joined (the first fix on it).
  double? _joinFromStartM;
  final NavigationAnnouncer announcer;

  /// Called when the time comparison's state became known or changed.
  final void Function()? onChanged;

  /// Route metres and times only, never positions; for evaluating a ride.
  final void Function(String message)? trace;

  /// Whether each fix is traced to the metre (debug builds). Otherwise its
  /// route metres are rounded to `100` m: metres along a known route every
  /// second would trace the rider's way (#213).
  final bool detailedTrace;

  late final Future<List<BestCandidate>> _candidates;
  List<BestCandidate>? _loaded;
  NavigationCuePlanner? _planner;

  /// Completes when the candidates are read.
  Future<List<BestCandidate>> get loaded => _candidates;

  /// The time comparison's state; null until the first fix with a decided
  /// direction.
  TimeComparison? get timeComparison => _planner?.timeComparison;

  /// There is no time comparison only because the rides that would have been
  /// the best one were done with another activity (#212).
  bool otherActivityOnly = false;

  /// Why the time comparison ended, if it did.
  TimeOffReason? get timeOffReason => _planner?.timeOffReason;

  /// Feeds one fix. Silent until the candidates are read.
  void onFix({
    required RouteProgress progress,
    required FollowDirection direction,
    required int atMs,
    required int fixAgeMs,
    required double accuracyM,
    double? fromStartM,
    double speedMps = 0,
  }) {
    if (_joinFromStartM == null &&
        fromStartM != null &&
        progress.hasJoined &&
        !progress.isOffRoute) {
      _joinFromStartM = fromStartM;
    }
    final candidates = _loaded;
    if (candidates == null) return;
    var planner = _planner;
    if (planner == null) {
      if (direction == FollowDirection.undecided) return;
      // A loop joined at its start compares like a line (one lap from the
      // start); joined anywhere else it gets distance cues only.
      final joinM = _joinFromStartM;
      final fromStart = isLoop && joinM != null && joinM <= followFinishRadiusM;
      BestSplits? bestOf(ActivityType? activity) => bestSplitsFor(
        direction: direction,
        routeLengthM: routeLengthM,
        candidates: candidates,
        isLoop: isLoop && !fromStart,
        fromStart: fromStart,
        activity: activity,
      );
      final best = bestOf(activity);
      // Without the activity filter there would be one: the screen says so.
      otherActivityOnly =
          best == null && activity != null && bestOf(null) != null;
      planner = _planner = NavigationCuePlanner(
        routeLengthM: routeLengthM,
        isLoop: isLoop && !fromStart,
        lapFromStart: fromStart,
        best: best,
      );
      trace?.call(
        'planner: direction ${direction.name}, best ride '
        '${planner.best == null ? 'none' : '#${planner.best!.rideId} '
                  '(${planner.best!.gapCount} gaps)'}, '
        '${planner.timeComparison.name}, ${_activityFilter(candidates)}',
      );
      onChanged?.call();
    }
    final before = (planner.timeComparison, planner.timeOffReason);
    trace?.call(
      'fix t=${atMs ~/ 1000}s ${_metres('along', progress.alongM)} '
      '${_metres('left', progress.remainingM)} '
      '${progress.isOffRoute ? 'OFF ' : ''}${direction.name} '
      'acc=${accuracyM.round()}m age=${fixAgeMs ~/ 1000}s',
    );
    final cues = planner.update(
      NavigationFrame(
        progress: progress,
        direction: direction,
        atMs: atMs,
        routeTimeMs: atMs,
        fixAgeMs: fixAgeMs,
        accuracyM: accuracyM,
      ),
    );
    if (planner.lastUpdateJumped) announcer.clear();
    cues.forEach(announcer.enqueue);
    _traceGaps(planner, cues);
    _turnHints(planner, direction, speedMps);
    if (before != (planner.timeComparison, planner.timeOffReason)) {
      trace?.call(
        'time comparison ${planner.timeComparison.name} '
        '${planner.timeOffReason?.name ?? ''}',
      );
      onChanged?.call();
    }
  }

  /// How many candidates the activity filter left out, for the trace (#212).
  String _activityFilter(List<BestCandidate> candidates) {
    if (activity == null) return 'activity unknown: every candidate counts';
    final left = candidates
        .where((c) => !countsForActivity(c, activity))
        .length;
    return '$left of ${candidates.length} rides of another activity left out';
  }

  /// What each spoken gap was computed from (#212): the stretch from the
  /// comparison's origin and both times over it, in route metres and seconds.
  void _traceGaps(NavigationCuePlanner planner, List<NavigationCue> cues) {
    final trace = this.trace, last = planner.lastComparison;
    if (trace == null || last == null) return;
    for (final cue in cues) {
      final gapMs = cue.gapMs;
      if (gapMs == null) continue;
      trace(
        'gap ${gapMs >= 0 ? '+' : ''}${_seconds(gapMs)} s: '
        '${_metres('from', last.fromM)} ${_metres('to', last.toM)}, '
        'rider ${_seconds(last.riderMs)} s, best ${_seconds(last.bestMs)} s',
      );
    }
  }

  String _metres(String name, double m) => detailedTrace
      ? '$name=${m.round()}m'
      : '$name~${(m / _roundTraceM).round() * _roundTraceM}m';

  static const int _roundTraceM = 100;

  static String _seconds(int ms) => (ms / 1000).toStringAsFixed(1);

  /// Finds the turns when the direction is first decided and again when it
  /// flips, then speaks them as the rider comes to them (#193).
  void _turnHints(
    NavigationCuePlanner planner,
    FollowDirection direction,
    double speedMps,
  ) {
    final turnsFor = this.turnsFor;
    if (turnsFor == null || direction == FollowDirection.undecided) return;
    // A loop is one lap only when joined at its start, as for the time comparison.
    if (isLoop && !planner.lapFromStart) return;
    if (direction != _turnsDirection) {
      _turnsDirection = direction;
      _turnPlanner.setTurns(const []);
      announcer.dropWaiting(NavigationCueKind.turn);
      final request = ++_turnsRequest;
      turnsFor(direction).then((turns) {
        if (request != _turnsRequest) return;
        final coarse = turns == null;
        _turnPlanner.setTurns(turns ?? const [], keepPosition: true);
        if (coarse != turnsTooCoarse) {
          turnsTooCoarse = coarse;
          onChanged?.call();
        }
        trace?.call('turns: ${turns?.length ?? 'too coarse'}');
      }, onError: (Object error) => trace?.call('turns failed: $error'));
    }
    final doneM = planner.lastDoneM;
    if (doneM == null) {
      _turnPlanner.skip();
      return;
    }
    _turnPlanner
        .update(
          doneM: doneM,
          speedMps: speedMps,
          usable: true,
          jumped: planner.lastUpdateJumped,
        )
        .forEach(announcer.enqueue);
  }

  /// The ride paused: what is queued was computed before it and is dropped.
  void paused() => announcer.clear();

  /// The ride resumed after a pause.
  void resumed() => _planner?.resumed();

  /// The recording stopped: a rider who stops inside the finish radius still
  /// hears "finish reached", which [stop] then lets finish (#193).
  void finishOnStop() {
    final cue = _planner?.finishOnStop();
    if (cue == null) return;
    trace?.call('finish on stop');
    announcer.enqueue(cue);
    final planner = _planner;
    if (planner != null) _traceGaps(planner, [cue]);
  }

  /// The follow ended: nothing more is spoken.
  Future<void> stop() => announcer.stop();
}
