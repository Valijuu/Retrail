import 'dart:math' as math;

import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/follow_tracker.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/domain/route_group.dart';
import 'package:retrail/domain/route_progress.dart';

import 'sim_noise.dart';
import 'sim_route.dart';

// The cue simulation (#166): a simulated best ride and a simulated follow run
// through the real FollowTracker, @bestSplitsFor and @NavigationCuePlanner,
// and every spoken cue is checked against where the rider truly is and the
// true time gap to the best ride. Silence is never a failure here; how often
// the time comparison speaks at all is counted separately.

/// A distance mark may be spoken this far from the true remaining distance
/// (the follow tracker's own allowance for "to go").
const cueMarkSlackM = 40.0;

/// On a route whose road runs both ways, the follow tracker's own "to go" is
/// up to this far off, and so is the mark (#175).
const cueMarkSlackSameRoadM = 70.0;

/// A spoken gap may be this far from the true gap (the spec's 15 s): the
/// rounding to 5 s plus the GPS noise, whose 95 % bound is asserted separately.
const cueGapSlackS = 15.0;

/// The rider presses flip this long after a turnaround.
const cueFlipDelayMs = 3000;

/// After a turnaround the follow tracker needs a moment to notice; a time cue
/// in this window is still fair.
const cueTurnGraceMs = 10000;

/// The finish may be spoken this far beyond its radius: the tracker's own
/// inaccuracy, as for the distance marks.
const cueFinishSlackM = cueMarkSlackM;

/// What a spoken cue can get wrong.
enum CueFailure {
  /// A distance mark ("x m left", "x km left") far from the true remaining.
  wrongMark,

  /// The same mark twice.
  repeatedMark,

  /// "Finish" before the rider really is there.
  earlyFinish,

  /// A spoken time gap far from the true gap, or on the wrong side.
  wrongGap,

  /// A time gap after a shortcut, a turnaround or on a loop.
  unfairGap,

  /// "Time comparison ended" twice, or without a best ride, on a loop, or
  /// when nothing ended it.
  badTimeOff,

  /// A shortcut or turnaround that never said the comparison ended.
  missingTimeOff,

  /// A ride that really reached the end without "finish reached".
  missingFinish,
}

/// One true fix of a ride: local position, unwrapped route metres, and the
/// time in milliseconds since the ride started. [missing] fixes never reach
/// the app (a tunnel).
typedef CueFix = ({Xy pos, double s, int atMs, bool missing});

/// The true fixes of [plan] at [speed] m/s, one per second.
List<CueFix> cueFixesOf(
  SimRoute route,
  Plan plan,
  double speed,
  math.Random r,
) {
  final (:fixes, flipAt: _) = generate(route, plan, speed, r);
  return [
    for (var i = 0; i < fixes.length; i++)
      (pos: fixes[i].pos, s: fixes[i].s, atMs: i * 1000, missing: false),
  ];
}

/// A rider who leaves the route at [fromS], rides straight to [toS] (a
/// shortcut across a bend) and follows the route on to [endS].
List<CueFix> shortcutFixes(
  SimRoute route, {
  required double startS,
  required double fromS,
  required double toS,
  required double endS,
  required double speed,
  required math.Random r,
}) {
  final out = <CueFix>[];
  var t = 0;
  void add(Xy pos, double s) =>
      out.add((pos: pos, s: s, atMs: (t++) * 1000, missing: false));
  double step() => speed * (0.9 + 0.2 * r.nextDouble());
  var s = startS;
  add(route.pointAt(s), s);
  while (s < fromS) {
    s = math.min(s + step(), fromS);
    add(route.pointAt(s), s);
  }
  final a = route.pointAt(fromS), b = route.pointAt(toS);
  final chordM = dist(a, b);
  var c = 0.0;
  while (c < chordM) {
    c = math.min(c + step(), chordM);
    final f = c / chordM;
    // The true route metres of a point on the chord: where it lies along
    // the bend it cuts, in proportion.
    add((
      n: a.n + (b.n - a.n) * f,
      e: a.e + (b.e - a.e) * f,
    ), fromS + (toS - fromS) * f);
  }
  s = toS;
  while (s < endS) {
    s = math.min(s + step(), endS);
    add(route.pointAt(s), s);
  }
  return out;
}

/// [fixes] with the fixes between [fromMs] and [toMs] missing.
List<CueFix> withTunnel(List<CueFix> fixes, int fromMs, int toMs) => [
  for (final f in fixes)
    (
      pos: f.pos,
      s: f.s,
      atMs: f.atMs,
      missing: f.atMs > fromMs && f.atMs < toMs,
    ),
];

/// What one ride with cues produced.
class CueRun {
  final failures = <CueFailure>{};
  final log = <String>[];

  /// Time marks the rider truly passed while a comparison was fair, and the
  /// time cues spoken.
  int timeMarksDue = 0;
  int timeCuesSpoken = 0;

  /// Measured gap minus true gap, seconds, for every time cue checked.
  final gapErrorsS = <double>[];

  /// Spoken mark minus true remaining distance, metres, per route kind.
  final markErrorsM = <String, List<double>>{};

  void fail(CueFailure f, String why) {
    failures.add(f);
    log.add('${f.name}: $why');
  }
}

/// A follow of [route] by [rider] with a best ride [best] (or none), both as
/// true fixes; [noise] is added to every measured position of both rides.
///
/// [expected] is the rider's way along the route; [fair] says whether a time
/// comparison is fair for this ride at all (no shortcut, no turnaround).
CueRun runCues({
  required SimRoute route,
  required List<CueFix> rider,
  required List<CueFix>? best,
  required FollowDirection expected,
  required NoiseModel noise,
  required math.Random r,
  bool fair = true,
  int? shortcutAtMs,
  int? turnAtMs,
  bool smallShortcut = false,
  bool finishExpected = false,
}) {
  final run = CueRun();
  final lengthM = route.lengthM;
  final error = noise.start(r);
  Xy measured(Xy p) {
    final e = error();
    return (n: p.n + e.n, e: p.e + e.e);
  }

  // As NavigationSession: a loop joined within the finish radius of its start
  // is compared like a line, one lap from the start, so its metres do not
  // wrap at the start.
  var loopCompared = false;

  double doneOf(double s, FollowDirection d) {
    final w = loopCompared ? s.clamp(-lengthM, 2 * lengthM) : route.wrap(s);
    return d == FollowDirection.forward ? w : lengthM - w;
  }

  // The best ride as the app stores it: measured trackpoints with times.
  final bestSamples = best == null
      ? const <AlongSample>[]
      : samplesAlong(route.track, [
          for (final f in best)
            (position: _latLng(measured(f.pos)), atMs: f.atMs),
        ]);
  final candidates = best == null
      ? const <BestCandidate>[]
      : [
          BestCandidate(
            ride: RouteGroupRide(
              rideId: 1,
              timestampMs: 0,
              durationMs: best.last.atMs,
            ),
            isOriginal: true,
            samples: bestSamples,
          ),
        ];

  /// When the best ride truly reached [doneM] in [d]'s metres, in seconds,
  /// with its gaps counted at its moving pace as the spec counts them (#211).
  final bestMoving = best == null ? null : _gapsAtMovingPace(best);
  double? bestTimeAt(double doneM, FollowDirection d) => bestMoving == null
      ? null
      : _timeAt(bestMoving, doneM, (s) => doneOf(s, d));

  var tracker = FollowTracker.start(route.track);
  NavigationCuePlanner? planner;
  int? joinAt;
  final spoken = <String>{};
  var timeOffSpoken = 0;
  var finishSpoken = false;
  var routeLeftSpoken = false;
  var flipped = false;
  var timeFair = fair && !route.isLoop;
  double? joinFromStartM;
  for (var i = 0; i < rider.length; i++) {
    final f = rider[i];
    if (f.missing) continue;
    final m = measured(f.pos);
    tracker = tracker.next(_latLng(m));
    // The rider flips the follow after a turnaround, as the follow suite
    // scripts it, once the direction shown is wrong.
    if (turnAtMs != null &&
        !flipped &&
        f.atMs >= turnAtMs + cueFlipDelayMs &&
        tracker.direction != expected) {
      tracker = tracker.flip();
      flipped = true;
    }
    final p = tracker.progress;
    if (p == null) continue;
    if (p.hasJoined && !p.isOffRoute && joinAt == null) {
      joinAt = i;
      joinFromStartM = dist(m, route.pointAt(0));
    }
    final direction = tracker.direction;
    if (planner == null && direction != FollowDirection.undecided) {
      loopCompared =
          route.isLoop &&
          joinFromStartM != null &&
          joinFromStartM <= followFinishRadiusM;
      if (loopCompared) timeFair = fair;
      planner = NavigationCuePlanner(
        routeLengthM: lengthM,
        isLoop: route.isLoop && !loopCompared,
        lapFromStart: loopCompared,
        best: bestSplitsFor(
          activity: null,
          direction: direction,
          routeLengthM: lengthM,
          candidates: candidates,
          isLoop: route.isLoop && !loopCompared,
          fromStart: loopCompared,
        ),
      );
    }
    final plan = planner;
    if (plan == null) continue;
    final cues = plan.update(
      NavigationFrame(
        progress: p,
        direction: direction,
        atMs: f.atMs,
        routeTimeMs: f.atMs,
        fixAgeMs: 0,
        accuracyM: 5,
      ),
    );
    if (shortcutAtMs != null &&
        f.atMs >= shortcutAtMs + cueTurnGraceMs &&
        !smallShortcut) {
      timeFair = false;
    }
    final turned = turnAtMs != null && f.atMs >= turnAtMs;
    if (turnAtMs != null && f.atMs >= turnAtMs + cueTurnGraceMs) {
      timeFair = false;
    }
    final way = turnAtMs == null || turned ? expected : _opposite(expected);

    // A loop compared from its start counts its lap from the start.
    final trueDone = route.isLoop && loopCompared
        ? doneOf(f.s, way).clamp(0.0, lengthM).toDouble()
        : route.isLoop
        ? (f.s - rider[joinAt!].s).abs()
        : doneOf(f.s, way);
    final trueRemaining = (lengthM - trueDone).clamp(0.0, lengthM);
    if (timeFair && best != null) {
      run.timeMarksDue += _timeMarksPassed(rider, i, way, lengthM, doneOf);
    }
    for (final cue in cues) {
      for (final clip in cue.clips) {
        final where =
            'fix $i (${f.atMs ~/ 1000} s): "$clip", true remaining '
            '${trueRemaining.toStringAsFixed(0)} m, shown '
            '${p.remainingM.toStringAsFixed(0)} m';
        final markM = _markOf(clip);
        if (markM != null) {
          if (!spoken.add(clip)) run.fail(CueFailure.repeatedMark, where);
          (run.markErrorsM[route.isSameRoad
                      ? 'out-and-back'
                      : route.isLoop
                      ? 'loop'
                      : 'open'] ??=
                  [])
              .add(markM - trueRemaining);
          final slackM = route.isSameRoad
              ? cueMarkSlackSameRoadM
              : cueMarkSlackM;
          if ((trueRemaining - markM).abs() > slackM) {
            run.fail(CueFailure.wrongMark, where);
          }
        } else if (clip == finishClip) {
          finishSpoken = true;
          // As the follow suite allows: along the route, or as the crow flies
          // once nearly all of the route lies behind.
          final reachM =
              navigationFinishRadiusM +
              (route.isSameRoad ? cueMarkSlackSameRoadM : cueFinishSlackM);
          final end = route.isLoop
              ? route.pointAt(rider[joinAt!].s)
              : route.pointAt(way == FollowDirection.forward ? lengthM : 0);
          final near =
              dist(f.pos, end) <= reachM &&
              trueDone >= followFinishMinShare * lengthM - cueFinishSlackM;
          if (trueRemaining > reachM && !near) {
            run.fail(CueFailure.earlyFinish, where);
          }
        } else if (clip == routeLeftClip) {
          routeLeftSpoken = true;
        } else if (clip == timeOffClip && cue.clips.first == finishClip) {
          // The finish ends a comparison that still runs: once, with a best ride.
          // Not counted as the comparison ending on the way (mustEnd below).
          if (best == null ||
              (route.isLoop && !loopCompared) ||
              timeOffSpoken > 0) {
            run.fail(CueFailure.badTimeOff, '$where, at the finish');
          }
        } else if (clip == timeOffClip) {
          timeOffSpoken++;
          final allowed =
              best != null &&
              (!route.isLoop || loopCompared) &&
              (shortcutAtMs != null || turnAtMs != null || routeLeftSpoken);
          if (timeOffSpoken > 1 || !allowed) {
            run.fail(
              CueFailure.badTimeOff,
              '$where, reason ${plan.timeOffReason}',
            );
          }
        } else if (clip != routeBackClip) {
          if (cue.kind == NavigationCueKind.time) run.timeCuesSpoken++;
          if (!timeFair || best == null) {
            run.fail(CueFailure.unfairGap, where);
            continue;
          }
          final originM = plan.comparedFromM!;
          final riderFrom = _timeAt(
            rider.sublist(0, i + 1),
            originM,
            (s) => doneOf(s, way),
          );
          final bestFrom = bestTimeAt(originM, way);
          final bestTo = bestTimeAt(trueDone, way);
          if (riderFrom == null || bestFrom == null || bestTo == null) {
            run.fail(CueFailure.wrongGap, '$where — no truth for the stretch');
            continue;
          }
          final trueGapS = (f.atMs / 1000 - riderFrom) - (bestTo - bestFrom);
          run.gapErrorsS.add(cue.gapMs! / 1000 - trueGapS);
          if (!_gapFits(clip, trueGapS)) {
            run.fail(
              CueFailure.wrongGap,
              '$where, true gap ${trueGapS.toStringAsFixed(1)} s '
              'from ${originM.toStringAsFixed(0)} m',
            );
          }
        }
      }
    }
  }
  if (finishExpected && !finishSpoken) {
    run.fail(CueFailure.missingFinish, 'the ride reached the end, no finish');
  }
  final mustEnd =
      ((shortcutAtMs != null && !smallShortcut) || turnAtMs != null) &&
      best != null;
  if (mustEnd && timeOffSpoken == 0 && (!route.isLoop || loopCompared)) {
    run.fail(CueFailure.missingTimeOff, 'the comparison never ended');
  }
  return run;
}

FollowDirection _opposite(FollowDirection d) => d == FollowDirection.forward
    ? FollowDirection.reverse
    : FollowDirection.forward;

/// The time marks the rider truly passed between fix i − 1 and fix [i].
int _timeMarksPassed(
  List<CueFix> rider,
  int i,
  FollowDirection d,
  double lengthM,
  double Function(double, FollowDirection) doneOf,
) {
  if (i == 0) return 0;
  final every = lengthM < shortRouteM ? shortTimeMarkM : timeMarkM;
  final a = doneOf(rider[i - 1].s, d), b = doneOf(rider[i].s, d);
  final from = (a / every).floor(), to = (b / every).floor();
  final last = ((lengthM - 1) / every).floor();
  return math.max(0, math.min(to, last) - from);
}

/// Seconds at which [fixes] truly first reached [doneM], interpolated.
/// [fixes] with every stretch of more than [splitGapMaxMs] between two fixes
/// re-timed at the ride's pace over the other stretches: a pause in the best
/// ride does not count (#211).
List<CueFix> _gapsAtMovingPace(List<CueFix> fixes) {
  var metres = 0.0, ms = 0;
  for (var i = 1; i < fixes.length; i++) {
    final dt = fixes[i].atMs - fixes[i - 1].atMs;
    if (dt > splitGapMaxMs) continue;
    metres += (fixes[i].s - fixes[i - 1].s).abs();
    ms += dt;
  }
  if (ms == 0 || metres == 0) return fixes;
  final out = <CueFix>[if (fixes.isNotEmpty) fixes.first];
  for (var i = 1; i < fixes.length; i++) {
    final f = fixes[i], dt = f.atMs - fixes[i - 1].atMs;
    final step = dt > splitGapMaxMs
        ? ((f.s - fixes[i - 1].s).abs() * ms / metres).round()
        : dt;
    out.add((
      pos: f.pos,
      s: f.s,
      atMs: out.last.atMs + step,
      missing: f.missing,
    ));
  }
  return out;
}

double? _timeAt(
  List<CueFix> fixes,
  double doneM,
  double Function(double s) done,
) {
  for (var i = 0; i < fixes.length; i++) {
    final d = done(fixes[i].s);
    if (d < doneM) continue;
    if (i == 0) return fixes[0].atMs / 1000;
    final before = done(fixes[i - 1].s);
    final share = d == before ? 0 : (doneM - before) / (d - before);
    final t0 = fixes[i - 1].atMs / 1000, t1 = fixes[i].atMs / 1000;
    return t0 + share.clamp(0, 1) * (t1 - t0);
  }
  return null;
}

/// The remaining distance a mark clip names, or null for other clips.
double? _markOf(String clip) {
  if (clip.startsWith(remainingClipPrefix)) {
    return double.parse(clip.substring(remainingClipPrefix.length));
  }
  if (clip.startsWith(kmLeftClipPrefix)) {
    return double.parse(clip.substring(kmLeftClipPrefix.length)) * mPerKm;
  }
  return null;
}

/// Whether the gap [clip] says fits the true gap (route time minus the best
/// ride's, seconds) within [cueGapSlackS].
bool _gapFits(String clip, double trueGapS) {
  if (clip == levelClip) return trueGapS.abs() <= cueGapSlackS;
  final behind = clip.startsWith(behindSide);
  final rest = clip.substring((behind ? behindSide : aheadSide).length + 1);
  final sign = behind ? 1 : -1;
  if (rest == moreThanMinuteSuffix) {
    return sign * trueGapS >= gapMaxMs / 1000 - cueGapSlackS;
  }
  final saidS = sign * double.parse(rest);
  return (saidS - trueGapS).abs() <= cueGapSlackS;
}

LatLng _latLng(Xy p) => at(p.n, p.e);
