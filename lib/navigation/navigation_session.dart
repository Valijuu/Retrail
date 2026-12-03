import 'dart:async';

import '../domain/best_splits.dart';
import '../domain/follow_direction.dart';
import '../domain/navigation_cues.dart';
import '../domain/route_progress.dart';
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
    this.onChanged,
    this.trace,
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

  /// How far from the route's start the rider joined (the first fix on it).
  double? _joinFromStartM;
  final NavigationAnnouncer announcer;

  /// Called when the time comparison's state became known or changed.
  final void Function()? onChanged;

  /// Route metres and times only, never positions; for evaluating a ride.
  final void Function(String message)? trace;

  late final Future<List<BestCandidate>> _candidates;
  List<BestCandidate>? _loaded;
  NavigationCuePlanner? _planner;

  /// Completes when the candidates are read.
  Future<List<BestCandidate>> get loaded => _candidates;

  /// The time comparison's state; null until the first fix with a decided
  /// direction.
  TimeComparison? get timeComparison => _planner?.timeComparison;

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
      planner = _planner = NavigationCuePlanner(
        routeLengthM: routeLengthM,
        isLoop: isLoop && !fromStart,
        lapFromStart: fromStart,
        best: bestSplitsFor(
          direction: direction,
          routeLengthM: routeLengthM,
          candidates: candidates,
          isLoop: isLoop && !fromStart,
          fromStart: fromStart,
        ),
      );
      trace?.call(
        'planner: direction ${direction.name}, best ride '
        '${planner.best == null ? 'none' : '#${planner.best!.rideId}'}, '
        '${planner.timeComparison.name}',
      );
      onChanged?.call();
    }
    final before = (planner.timeComparison, planner.timeOffReason);
    trace?.call(
      'fix t=${atMs ~/ 1000}s along=${progress.alongM.round()}m '
      'left=${progress.remainingM.round()}m '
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
    if (before != (planner.timeComparison, planner.timeOffReason)) {
      trace?.call(
        'time comparison ${planner.timeComparison.name} '
        '${planner.timeOffReason?.name ?? ''}',
      );
      onChanged?.call();
    }
  }

  /// The ride paused: what is queued was computed before it and is dropped.
  void paused() => announcer.clear();

  /// The ride resumed after a pause.
  void resumed() => _planner?.resumed();

  /// The follow ended: nothing more is spoken.
  Future<void> stop() => announcer.stop();
}
