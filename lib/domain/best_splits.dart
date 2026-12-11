import 'dart:math' as math;

import 'activity_type.dart';
import 'follow_direction.dart';
import 'route_group.dart';
import 'heading.dart' show LatLng;
import 'route_progress.dart';

/// A trackpoint of an earlier ride, already projected onto the route: how far
/// along it was and when (milliseconds).
typedef AlongSample = ({double alongM, int atMs});

/// A trackpoint of an earlier ride as stored: where and when (milliseconds).
typedef TimedPoint = ({LatLng position, int atMs});

/// [points] projected onto [track]: each point within the off-route threshold
/// goes to the pass of the route nearest the previous sample (the first one to
/// its closest pass); points off the route are left out.
List<AlongSample> samplesAlong(RouteTrack track, List<TimedPoint> points) {
  final out = <AlongSample>[];
  for (final point in points) {
    final passes = track.passesOf(point.position);
    if (passes.isEmpty) continue;
    final previousM = out.isEmpty ? null : out.last.alongM;
    final pick = passes.reduce((a, b) => _closer(a, b, previousM) ? a : b);
    out.add((alongM: pick.alongM, atMs: point.atMs));
  }
  return out;
}

bool _closer(RouteHit a, RouteHit b, double? previousM) => previousM == null
    ? a.offsetM <= b.offsetM
    : (a.alongM - previousM).abs() <= (b.alongM - previousM).abs();

/// Two samples farther apart in time than this leave no split between them:
/// the best ride paused or lost GPS there.
const int splitGapMaxMs = 60000;

/// Progress faster than this between two fixes cannot be real riding.
const double plausibleSpeedMaxMps = 50;

/// A kept sample further than this ahead of the next one is a spike, not
/// GPS jitter.
const double spikeMinM = followFinishRadiusM;

/// Fewest samples from which a direction and a distance-to-time mapping exist.
const int minSamplesForSplits = 2;

const int _msPerSecond = 1000;

/// An earlier ride that may serve as the best ride (Spec #166).
class BestCandidate {
  const BestCandidate({
    required this.ride,
    required this.isOriginal,
    required this.samples,
    this.activity,
  });

  final RouteGroupRide ride;
  final bool isOriginal;
  final List<AlongSample> samples;

  /// The activity the ride was recorded as; null when none is stored.
  final ActivityType? activity;
}

/// The elapsed time of the best ride at every distance along the route, in the
/// direction of the follow and counted from the ride's join of the route.
class BestSplits {
  BestSplits._(this.rideId, this._samples, this._routeLengthM);

  /// The ride the splits come from.
  final int rideId;

  /// Strictly rising distance, plausible speed, time since the first sample.
  final List<AlongSample> _samples;
  final double _routeLengthM;

  /// Time of the best ride at [alongM] metres, or null where it has none: before
  /// its join, past its last sample, or inside a gap in its samples. At the
  /// route end it is the last sample's time when that sample reached the finish.
  int? timeAtM(double alongM) {
    if (alongM >= _routeLengthM) {
      final last = _samples.last;
      final reachedFinish = last.alongM >= _routeLengthM - followFinishRadiusM;
      return reachedFinish ? last.atMs : null;
    }
    for (var i = 0; i < _samples.length; i++) {
      final sample = _samples[i];
      if (sample.alongM == alongM) return sample.atMs;
      if (sample.alongM < alongM) continue;
      if (i == 0) return null;
      return _between(_samples[i - 1], sample, alongM);
    }
    return null;
  }

  /// Time the best ride took from [fromM] to [toM], or null when either has no
  /// split (also when it lies inside a gap). A gap in its samples between them
  /// (a pause or lost GPS) counts at the ride's own moving pace, not with the
  /// time it took, so one pause does not end the comparison (#211).
  int? elapsedMs(double fromM, double toM) {
    final from = timeAtM(fromM), to = timeAtM(toM);
    if (from == null || to == null) return null;
    var elapsed = to - from;
    for (var i = 1; i < _samples.length; i++) {
      final a = _samples[i - 1], b = _samples[i];
      final inside = a.atMs >= from && b.atMs <= to;
      if (!inside || b.atMs - a.atMs <= splitGapMaxMs) continue;
      final pace = _movingMetresPerMs;
      if (pace == null) return null;
      final bridgedMs = math.max(0, ((b.alongM - a.alongM) / pace).round());
      elapsed += bridgedMs - (b.atMs - a.atMs);
    }
    return elapsed;
  }

  /// How many gaps of more than [splitGapMaxMs] the samples have, for the
  /// navigation trace (#212).
  int get gapCount => [
    for (var i = 1; i < _samples.length; i++)
      if (_samples[i].atMs - _samples[i - 1].atMs > splitGapMaxMs) i,
  ].length;

  /// Metres per millisecond over the stretches without a gap; null when there
  /// are none.
  late final double? _movingMetresPerMs = () {
    var metres = 0.0, ms = 0;
    for (var i = 1; i < _samples.length; i++) {
      final a = _samples[i - 1], b = _samples[i];
      if (b.atMs - a.atMs > splitGapMaxMs) continue;
      metres += b.alongM - a.alongM;
      ms += b.atMs - a.atMs;
    }
    return ms > 0 && metres > 0 ? metres / ms : null;
  }();

  static int? _between(AlongSample from, AlongSample to, double alongM) {
    if (to.atMs - from.atMs > splitGapMaxMs) return null;
    final share = (alongM - from.alongM) / (to.alongM - from.alongM);
    return from.atMs + (share * (to.atMs - from.atMs)).round();
  }
}

/// The splits of the best ride for a follow in [direction], or null.
///
/// The candidates are the original and the follows that count as complete,
/// ranked by [fastestFirst]. The first one ridden in the follow's own direction
/// whose splits can be computed wins. A follow recorded as [activity] only
/// competes against rides of that activity (see [countsForActivity]).
BestSplits? bestSplitsFor({
  required FollowDirection direction,
  required double routeLengthM,
  required List<BestCandidate> candidates,
  required bool isLoop,
  bool fromStart = false,
  // Required, so no caller forgets the follow's activity (#212); null only
  // when it is unknown.
  required ActivityType? activity,
}) {
  if (isLoop || direction == FollowDirection.undecided) return null;
  final ranked =
      candidates
          .where((c) => _competes(c) && countsForActivity(c, activity))
          .toList()
        ..sort((a, b) => fastestFirst(a.ride, b.ride));
  for (final candidate in ranked) {
    final splits = _splitsOf(
      candidate,
      direction,
      routeLengthM,
      fromStart: fromStart,
    );
    if (splits != null) return splits;
  }
  return null;
}

/// Whether [candidate] counts for a follow recorded as [activity] (#212).
///
/// Everything counts when the follow has no activity. Otherwise the candidate
/// must have the same activity, or be the original that stores none.
bool countsForActivity(BestCandidate candidate, ActivityType? activity) =>
    activity == null ||
    candidate.activity == activity ||
    _isOriginalWithoutActivity(candidate);

bool _isOriginalWithoutActivity(BestCandidate candidate) =>
    candidate.isOriginal && candidate.activity == null;

bool _competes(BestCandidate candidate) {
  final coverage = candidate.ride.coverage;
  return candidate.isOriginal ||
      (coverage != null && coverage >= fullCoverageThreshold);
}

BestSplits? _splitsOf(
  BestCandidate candidate,
  FollowDirection direction,
  double routeLengthM, {
  bool fromStart = false,
}) {
  final raw = candidate.samples;
  if (raw.length < minSamplesForSplits) return null;
  final forward = _chain(raw, reverse: false, routeLengthM: routeLengthM);
  final reverse = _chain(raw, reverse: true, routeLengthM: routeLengthM);
  final forwardM = _coveredM(forward), reverseM = _coveredM(reverse);
  if (forwardM == reverseM) return null;
  final ridden = forwardM > reverseM
      ? FollowDirection.forward
      : FollowDirection.reverse;
  if (ridden != direction) return null;
  final samples = ridden == FollowDirection.forward ? forward : reverse;
  // A lap compared from the start needs a best ride that began there too.
  if (fromStart && samples.first.alongM > followFinishRadiusM) return null;
  return BestSplits._(candidate.ride.rideId, samples, routeLengthM);
}

double _coveredM(List<AlongSample> chain) => chain.length < minSamplesForSplits
    ? 0
    : chain.last.alongM - chain.first.alongM;

/// True when [next] lies between the last two kept samples at a plausible
/// speed: the last one was a spike ahead of the ride.
bool _afterSpike(List<AlongSample> out, AlongSample next) {
  final before = out[out.length - 2];
  if (out.last.alongM - next.alongM <= spikeMinM) return false;
  if (next.alongM <= before.alongM) return false;
  final seconds = (next.atMs - before.atMs) / _msPerSecond;
  return next.alongM - before.alongM <= plausibleSpeedMaxMps * seconds;
}

/// [raw] in one direction as a chain of strictly rising distance at a
/// plausible speed, time counted from its first sample. A sample that does not
/// get ahead, or gets ahead too fast, is dropped; a first sample that the next
/// one lies behind is replaced by it (an outlier at the start), and so is a
/// kept sample that the next one lies behind while still ahead of the one
/// before it (a spike).
List<AlongSample> _chain(
  List<AlongSample> raw, {
  required bool reverse,
  required double routeLengthM,
}) {
  final out = <AlongSample>[];
  for (final sample in raw) {
    final alongM = reverse ? routeLengthM - sample.alongM : sample.alongM;
    final next = (alongM: alongM, atMs: sample.atMs);
    if (out.isEmpty) {
      out.add(next);
      continue;
    }
    final last = out.last;
    if (alongM <= last.alongM) {
      if (out.length == 1) {
        out[0] = next;
      } else if (_afterSpike(out, next)) {
        out[out.length - 1] = next;
      }
      continue;
    }
    final seconds = (sample.atMs - last.atMs) / _msPerSecond;
    if (alongM - last.alongM > plausibleSpeedMaxMps * seconds) continue;
    out.add(next);
  }
  if (out.isEmpty) return out;
  final startMs = out.first.atMs;
  return [for (final s in out) (alongM: s.alongM, atMs: s.atMs - startMs)];
}
