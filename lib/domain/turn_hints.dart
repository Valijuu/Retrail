import 'dart:math' as math;

import 'distance_calculator.dart';
import 'heading.dart' show LatLng, bearingDegrees;
import 'ride_outline.dart' show normaliseLongitude, unwrapLongitude;

/// How a turn is announced (#193). Left and right are those of the direction of
/// travel; a U-turn has no side.
enum TurnKind {
  slightLeft,
  left,
  sharpLeft,
  slightRight,
  right,
  sharpRight,
  uTurn,
}

/// A turn of a route: where it is, how it is called and the heading change.
class Turn {
  const Turn({
    required this.alongM,
    required this.kind,
    required this.angleDeg,
  });

  /// Metres along the route: the sharpest point of a corner, the start of a
  /// long soft bend.
  final double alongM;
  final TurnKind kind;

  /// The heading change in degrees, positive to the right: of the whole
  /// stretch, or of the corner alone when a long stretch was split.
  final double angleDeg;
}

/// Two consecutive points further apart than this make the route too coarse
/// to tell a turn from a straight.
const double turnMaxGapM = 50;

/// The route is laid out again with a sample every this many metres.
const double _sampleM = 10;

/// The heading is read over this many samples before and after a sample.
const int _window = 2;

/// A sample belongs to a turn while its heading change is at least this.
const double _entryDeg = 5;

/// A turn needs at least this many such samples in a row.
const int _minRun = 3;

/// Angles are compared with this much give, so a turn built from exactly
/// 35 or 60 degrees is not lost to rounding.
const double _epsilonDeg = 0.05;

/// Rounding on the gap limit, metres.
const double _gapEpsilonM = 0.5;

/// A heading change this large has no safe sign (it flips between 180 and
/// -180 on a U-turn), so it continues a stretch of either side.
const double _ambiguousDeg = 150;

/// Samples (10 m each) of the stretch of route before and after a turn that
/// confirm it, and the share of the angle they must show.
const int _confirmSamples = 4;
const double _confirmShare = 0.6;

/// A turn has at least this heading change at its sharpest sample.
const double _slightDeg = 35;
const double _normalDeg = 45;

/// A long soft bend counts from this total heading change on.
const double _softBendMinDeg = 60;
const double _sharpDeg = 120;
const double _uTurnDeg = 160;

/// A turn of a stretch longer than this counts only from [_softBendMinDeg] on.
const double _softBendM = 60;

/// A corner is measured from this many samples before its sharpest sample.
const int _cornerLeadSamples = 2 * _window;

/// The rest of a bend after a corner is announced no earlier than this after it.
const double _afterCornerM = 40;

/// Turns this close to the start or the end of the route are silent.
const double _edgeM = 40;

/// A total heading change above this within one stretch is a roundabout.
const double _roundaboutDeg = 270;

/// Turns closer than this together form a cluster for the roundabout rule.
const double _clusterM = 60;

const double _halfTurnDeg = 180;
const double _fullTurnDeg = 360;

/// The turns of [route], ridden in the order of its points, or `null` when two
/// consecutive points lie more than [turnMaxGapM] apart (too coarse). The
/// route is laid out again every 10 m and the heading change read over `20` m
/// before and after each sample, so a dense recording and a sparse planned
/// route read alike. Silent unless sure: a straight line, however noisy, has no
/// turns.
List<Turn>? turnsOf(
  List<LatLng> route, {
  DistanceCalculator distance = const HaversineDistanceCalculator(),
}) {
  if (route.length < 2) return const [];
  final cumulative = <double>[0];
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1], b = route[i];
    final d = distance.distanceBetween(a.lat, a.lng, b.lat, b.lng);
    if (d > turnMaxGapM + _gapEpsilonM) return null;
    cumulative.add(cumulative.last + d);
  }
  final lengthM = cumulative.last;
  final samples = _resample(route, cumulative);
  if (samples.length < 2 * _window + 2) return const [];

  final headings = [
    for (var k = 0; k + _window < samples.length; k++)
      bearingDegrees(samples[k], samples[k + _window]),
  ];
  final changes = List<double>.filled(samples.length, 0);
  for (var i = _window; i + _window < samples.length; i++) {
    changes[i] = _signedDiff(headings[i], headings[i - _window]);
  }

  final turns = <Turn>[];
  var i = _window;
  while (i + _window < samples.length) {
    if (changes[i].abs() < _entryDeg) {
      i++;
      continue;
    }
    var j = i;
    while (j + 1 + _window < samples.length &&
        changes[j + 1].abs() >= _entryDeg &&
        _sameSide(changes[j], changes[j + 1])) {
      j++;
    }
    turns.addAll(_turnOf(i, j, changes, headings, samples));
    i = j + 1;
  }
  final uTurns = _uTurnsOf(samples, distance);
  final merged = [
    for (final t in turns)
      if (!uTurns.any((u) => (u - t.alongM).abs() <= _uTurnClearM)) t,
    for (final u in uTurns)
      Turn(alongM: u, kind: TurnKind.uTurn, angleDeg: _halfTurnDeg),
  ]..sort((a, b) => a.alongM.compareTo(b.alongM));
  return _silenced(merged, lengthM);
}

/// The route comes back to within [_uTurnChordM] of where it was [_uTurnArm]
/// samples ago, having been at least [_uTurnReachM] away at the sample
/// between: a turn around, however tight, also when the way back lies on the
/// way out (heading is undefined there).
const int _uTurnArm = 3;
const double _uTurnChordM = 10;
const double _uTurnReachM = 25;
const double _uTurnClearM = 50;

List<double> _uTurnsOf(List<LatLng> samples, DistanceCalculator distance) {
  double between(LatLng a, LatLng b) =>
      distance.distanceBetween(a.lat, a.lng, b.lat, b.lng);
  final found = <double>[];
  int? best;
  double? bestChord;
  void close() {
    if (best != null) found.add(best! * _sampleM);
    best = null;
    bestChord = null;
  }

  for (var i = _uTurnArm; i + _uTurnArm < samples.length; i++) {
    final before = samples[i - _uTurnArm], after = samples[i + _uTurnArm];
    final chord = between(before, after);
    final isTurn =
        chord < _uTurnChordM &&
        between(samples[i], before) >= _uTurnReachM &&
        between(samples[i], after) >= _uTurnReachM;
    if (isTurn) {
      if (bestChord == null || chord < bestChord!) {
        best = i;
        bestChord = chord;
      }
    } else {
      close();
    }
  }
  close();
  return found;
}

bool _sameSide(double a, double b) =>
    a.sign == b.sign || a.abs() >= _ambiguousDeg || b.abs() >= _ambiguousDeg;

List<Turn> _turnOf(
  int i,
  int j,
  List<double> changes,
  List<double> headings,
  List<LatLng> samples,
) {
  if (j - i + 1 < _minRun) return const [];
  var peak = i;
  for (var k = i; k <= j; k++) {
    if (changes[k].abs() > changes[peak].abs()) peak = k;
  }
  final angle = _headingSum(headings, i - _window, j);
  final soft = (j - i) * _sampleM > _softBendM;
  final cornerPoint = _reaches(changes[peak], _slightDeg);
  if (!soft && !cornerPoint) return const [];
  if (soft && cornerPoint && angle.abs() <= _roundaboutDeg) {
    return _splitAtCorner(i, j, peak, headings);
  }
  if (!_reaches(angle, soft ? _softBendMinDeg : _slightDeg)) return const [];
  if (!soft && !_confirmed(angle, i, j, samples)) return const [];
  if (soft && !cornerPoint) return [_softBend(i * _sampleM, angle)];
  return [
    Turn(
      alongM: (soft ? i : peak) * _sampleM,
      kind: _kindOf(angle),
      angleDeg: angle,
    ),
  ];
}

/// A long stretch with a corner point becomes the corner alone, plus the soft
/// bend before it and the one after it when each is long and bent enough.
List<Turn> _splitAtCorner(int i, int j, int peak, List<double> headings) {
  final stretchStart = i - _window;
  final from = math.max(peak - _cornerLeadSamples, stretchStart);
  final to = math.min(peak + _window, j);
  final corner = _headingSum(headings, from, to);
  final head = _headingSum(headings, stretchStart, from);
  final tail = _headingSum(headings, to, j);
  return [
    if (_isSoftBend((from - stretchStart) * _sampleM, head))
      _softBend(i * _sampleM, head),
    if (_reaches(corner, _slightDeg))
      Turn(alongM: peak * _sampleM, kind: _kindOf(corner), angleDeg: corner),
    if (_isSoftBend((j - to) * _sampleM, tail))
      _softBend(math.max(to * _sampleM, peak * _sampleM + _afterCornerM), tail),
  ];
}

/// A long, clearly bent stretch of route.
bool _isSoftBend(double lengthM, double angle) =>
    lengthM > _softBendM && _reaches(angle, _softBendMinDeg);

/// A soft bend is at most a normal left or right, never slight or sharp.
Turn _softBend(double alongM, double angle) => Turn(
  alongM: alongM,
  kind: angle > 0 ? TurnKind.right : TurnKind.left,
  angleDeg: angle,
);

/// Whether [angle] is at least [minDeg] in size, with [_epsilonDeg] give.
bool _reaches(double angle, double minDeg) =>
    angle.abs() >= minDeg - _epsilonDeg;

/// The signed heading changes from index [from] up to index [to].
double _headingSum(List<double> headings, int from, int to) {
  var sum = 0.0;
  for (var k = from; k < to; k++) {
    sum += _signedDiff(headings[k + 1], headings[k]);
  }
  return sum;
}

/// A real turn keeps its new heading: the `40` m after the stretch point
/// another way than the `40` m before it, by at least [_confirmShare] of the
/// angle. A wobble of the GPS comes back and is dropped.
bool _confirmed(double angle, int i, int j, List<LatLng> samples) {
  final last = samples.length - 1;
  final beforeEnd = math.max(i - _window, 1);
  final beforeStart = math.max(beforeEnd - _confirmSamples, 0);
  final afterStart = math.min(j + _window, last - 1);
  final afterEnd = math.min(afterStart + _confirmSamples, last);
  if (beforeEnd <= beforeStart || afterEnd <= afterStart) return false;
  final before = bearingDegrees(samples[beforeStart], samples[beforeEnd]);
  final after = bearingDegrees(samples[afterStart], samples[afterEnd]);
  final change = _signedDiff(after, before);
  if (angle.abs() >= _uTurnDeg) {
    return change.abs() >= _uTurnDeg * _confirmShare;
  }
  return change.sign == angle.sign &&
      change.abs() >= angle.abs() * _confirmShare;
}

TurnKind _kindOf(double angle) {
  final size = angle.abs() + _epsilonDeg;
  if (size >= _uTurnDeg && size <= _roundaboutDeg) return TurnKind.uTurn;
  final right = angle > 0;
  if (size >= _sharpDeg) {
    return right ? TurnKind.sharpRight : TurnKind.sharpLeft;
  }
  if (size >= _normalDeg) return right ? TurnKind.right : TurnKind.left;
  return right ? TurnKind.slightRight : TurnKind.slightLeft;
}

/// Drops the turns near the ends of the route and the roundabouts.
List<Turn> _silenced(List<Turn> turns, double lengthM) {
  final inside = [
    for (final t in turns)
      if (t.angleDeg.abs() <= _roundaboutDeg &&
          t.alongM >= _edgeM &&
          t.alongM <= lengthM - _edgeM)
        t,
  ];
  final result = <Turn>[];
  var cluster = <Turn>[];
  void flush() {
    final total = cluster.fold(0.0, (sum, t) => sum + t.angleDeg);
    if (cluster.length < 2 || total.abs() <= _roundaboutDeg) {
      result.addAll(cluster);
    }
    cluster = [];
  }

  for (final turn in inside) {
    if (cluster.isNotEmpty && turn.alongM - cluster.last.alongM > _clusterM) {
      flush();
    }
    cluster.add(turn);
  }
  flush();
  return result;
}

/// [route] as points every [_sampleM] metres along its line.
List<LatLng> _resample(List<LatLng> route, List<double> cumulative) {
  final out = <LatLng>[route.first];
  final lengthM = cumulative.last;
  var segment = 1;
  for (var s = _sampleM; s <= lengthM; s += _sampleM) {
    while (segment < route.length - 1 && cumulative[segment] < s) {
      segment++;
    }
    final a = route[segment - 1], b = route[segment];
    final span = cumulative[segment] - cumulative[segment - 1];
    final t = span == 0 ? 0.0 : (s - cumulative[segment - 1]) / span;
    final bLng = unwrapLongitude(b.lng, a.lng);
    out.add((
      lat: a.lat + (b.lat - a.lat) * t,
      lng: normaliseLongitude(a.lng + (bLng - a.lng) * t),
    ));
  }
  return out;
}

/// [a] minus [b] in degrees, wrapped to (-180, 180].
double _signedDiff(double a, double b) {
  var d = (a - b) % _fullTurnDeg;
  if (d > _halfTurnDeg) d -= _fullTurnDeg;
  if (d <= -_halfTurnDeg) d += _fullTurnDeg;
  return d;
}
