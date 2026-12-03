import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/follow_direction.dart';

import 'support/real_rides.dart' show realRidesPath;
import 'support/sim_cues.dart';
import 'support/sim_metrics.dart' show seedOf;
import 'support/sim_noise.dart';
import 'support/sim_route.dart';

// The cue simulation (#166): seeded best rides and follows over open routes
// and loops under the follow suite's GPS noise models, plus a local-only
// replay of real rides. Every spoken cue is checked against the truth (see
// support/sim_cues.dart). A run fails when one cue is wrong; each noise model
// allows a share of failing runs like the follow suite. On clean open routes
// the time comparison must also speak.
//
//   --dart-define=CUE_SCENARIOS_PRINT=true   print every pair's counts
//   --dart-define=CUE_SCENARIOS_REPLAY='<scenario id>|<noise>|<seed>'

const _print = bool.fromEnvironment('CUE_SCENARIOS_PRINT');
const _replay = String.fromEnvironment('CUE_SCENARIOS_REPLAY');

/// Seeded runs per scenario and noise model.
const _runs = 40;

/// Share of failing runs allowed: gate models and the stress model.
const _gateShare = 0.05, _stressShare = 0.15;

/// Under the gate noise models, 95 % of the spoken gaps are within this of
/// the true gap, seconds.
const _gapP95MaxS = 8.0;

/// On clean open routes without noise, at least this share of the time marks
/// passed must be spoken.
const _minSpokenShare = 0.8;

Xy _p(double n, double e) => (n: n, e: e);

final _lShape = SimRoute('L-shape', [_p(0, 0), _p(800, 0), _p(800, 800)]);

/// A 6 km open zigzag: 1.5 km legs.
final _long = SimRoute('6 km zigzag', [
  _p(0, 0),
  _p(1500, 0),
  _p(1500, 1500),
  _p(3000, 1500),
  _p(3000, 3000),
]);

final _square = SimRoute('square', [
  _p(0, 0),
  _p(100, 0),
  _p(100, 100),
  _p(0, 100),
  _p(0, 0),
]);

final _loop2k = SimRoute('2 km loop', [
  _p(0, 0),
  _p(600, 0),
  _p(600, 500),
  _p(200, 500),
  _p(0, 300),
  _p(0, 0),
]);

final _outAndBack1k = SimRoute('out-and-back 1 km', [
  _p(0, 0),
  _p(300, 0),
  _p(300, 200),
  _p(303, 200),
  _p(303, 3),
  _p(0, 3),
]);

const _fwd = FollowDirection.forward, _rev = FollowDirection.reverse;

double _u(math.Random r, double lo, double hi) =>
    lo + (hi - lo) * r.nextDouble();

/// A best ride and a follow, built from one seeded random source.
typedef CueSetup = ({
  List<CueFix> rider,
  List<CueFix>? best,
  int? shortcutAtMs,
  int? turnAtMs,
  bool smallShortcut,
  bool finishExpected,
});

class CueScenario {
  CueScenario(
    this.id, {
    required this.route,
    required this.direction,
    required this.build,
    this.fair = true,
    this.clean = false,
  });

  final String id;
  final SimRoute route;
  final FollowDirection direction;
  final CueSetup Function(math.Random r) build;

  /// A time comparison is fair for this ride (no turnaround).
  final bool fair;

  /// A clean open ride: the time comparison must speak.
  final bool clean;
}

/// The best ride: the whole route in [d] at cruise speed.
List<CueFix> _bestRide(
  SimRoute route,
  FollowDirection d,
  double v,
  math.Random r,
) {
  final from = d == _fwd ? 0.0 : route.lengthM;
  return cueFixesOf(route, Plan(from)..ride(route.lengthM - from), v, r);
}

/// Rider speed against the best ride's: 0.8 (slower) to 1.25 (faster).
double _riderFactor(math.Random r) => _u(r, 0.8, 1.25);

CueScenario _whole(SimRoute route, FollowDirection d, {bool withBest = true}) {
  final way = d == _fwd ? 'forward from the start' : 'reverse from the finish';
  return CueScenario(
    '${route.name} · $way${withBest ? '' : ' · no best ride'}',
    route: route,
    direction: d,
    clean: withBest && !route.isLoop,
    build: (r) {
      final v = _u(r, 3, 5);
      final best = withBest ? _bestRide(route, d, v, r) : null;
      final s0 = d == _fwd ? _u(r, 2, 20) : route.lengthM - _u(r, 2, 20);
      final to = route.isLoop
          ? s0 + (d == _fwd ? 1 : -1) * route.lengthM
          : d == _fwd
          ? route.lengthM
          : 0.0;
      final rider = cueFixesOf(
        route,
        Plan(s0)
          ..ride(to)
          ..stand(12),
        v * _riderFactor(r),
        r,
      );
      return (
        rider: rider,
        best: best,
        shortcutAtMs: null,
        turnAtMs: null,
        smallShortcut: false,
        finishExpected: true,
      );
    },
  );
}

CueScenario _mid(SimRoute route, FollowDirection d) => CueScenario(
  '${route.name} · mid-route ${d == _fwd ? 'forward' : 'backward'}',
  route: route,
  direction: d,
  build: (r) {
    final v = _u(r, 3, 5);
    final best = _bestRide(route, d, v, r);
    final s0 = _u(r, 0.3, 0.6) * route.lengthM;
    final to = route.isLoop
        ? s0 + (d == _fwd ? 1 : -1) * route.lengthM
        : d == _fwd
        ? route.lengthM
        : 0.0;
    final rider = cueFixesOf(
      route,
      Plan(s0)
        ..ride(to)
        ..stand(3),
      v * _riderFactor(r),
      r,
    );
    return (
      rider: rider,
      best: best,
      shortcutAtMs: null,
      turnAtMs: null,
      smallShortcut: false,
      finishExpected: false,
    );
  },
);

final _scenarios = <CueScenario>[
  for (final route in [_lShape, _long])
    for (final d in [_fwd, _rev]) ...[_whole(route, d), _mid(route, d)],
  _whole(_long, _fwd, withBest: false),
  CueScenario(
    '6 km zigzag · 50 m off-route excursion',
    route: _long,
    direction: _fwd,
    build: (r) {
      final v = _u(r, 3, 5);
      final best = _bestRide(_long, _fwd, v, r);
      final s1 = _u(r, 2000, 2500);
      final rider = cueFixesOf(
        _long,
        Plan(_u(r, 2, 20))
          ..ride(s1)
          ..excursion(50)
          ..ride(_long.lengthM)
          ..stand(3),
        v * _riderFactor(r),
        r,
      );
      return (
        rider: rider,
        best: best,
        shortcutAtMs: null,
        turnAtMs: null,
        smallShortcut: false,
        finishExpected: false,
      );
    },
  ),
  CueScenario(
    '6 km zigzag · stand 60 s mid-route',
    route: _long,
    direction: _fwd,
    build: (r) {
      final v = _u(r, 3, 5);
      final best = _bestRide(_long, _fwd, v, r);
      final s1 = _u(r, 2000, 2500);
      final rider = cueFixesOf(
        _long,
        Plan(_u(r, 2, 20))
          ..ride(s1)
          ..stand(60)
          ..ride(_long.lengthM)
          ..stand(3),
        v * _riderFactor(r),
        r,
      );
      return (
        rider: rider,
        best: best,
        shortcutAtMs: null,
        turnAtMs: null,
        smallShortcut: false,
        finishExpected: false,
      );
    },
  ),
  for (final lostS in [10, 40, 120, 600])
    CueScenario(
      '6 km zigzag · $lostS s without GPS',
      route: _long,
      direction: _fwd,
      build: (r) {
        final v = _u(r, 3, 5);
        final best = _bestRide(_long, _fwd, v, r);
        final rider = cueFixesOf(
          _long,
          Plan(_u(r, 2, 20))
            ..ride(_long.lengthM)
            ..stand(3),
          v * _riderFactor(r),
          r,
        );
        final fromMs = (_u(r, 0.2, 0.6) * rider.last.atMs).round();
        return (
          rider: withTunnel(rider, fromMs, fromMs + lostS * 1000),
          best: best,
          shortcutAtMs: null,
          turnAtMs: null,
          smallShortcut: false,
          finishExpected: false,
        );
      },
    ),
  // A cut that saves 60 m is not worth a hint, and the gap stays true by
  // position; the larger ones must end the comparison.
  for (final cut in [200.0, 600.0, 1000.0])
    CueScenario(
      '6 km zigzag · shortcut across the corner at 1.5 km '
      '(${cut.round()} m of route)',
      route: _long,
      direction: _fwd,
      build: (r) {
        final v = _u(r, 3, 5);
        final best = _bestRide(_long, _fwd, v, r);
        final rider = shortcutFixes(
          _long,
          startS: _u(r, 2, 20),
          fromS: 1500 - cut / 2,
          toS: 1500 + cut / 2,
          endS: _long.lengthM,
          speed: v * _riderFactor(r),
          r: r,
        );
        final at = rider.firstWhere((f) => f.s >= 1500 - cut / 2).atMs;
        return (
          rider: rider,
          best: best,
          shortcutAtMs: at,
          turnAtMs: null,
          smallShortcut: cut < 500,
          finishExpected: false,
        );
      },
    ),
  CueScenario(
    'L-shape · turn around mid-ride',
    route: _lShape,
    direction: _rev,
    build: (r) {
      final v = _u(r, 3, 5);
      final best = _bestRide(_lShape, _fwd, v, r);
      final s0 = _u(r, 2, 20), s1 = _u(r, 700, 1000);
      final rider = cueFixesOf(
        _lShape,
        Plan(s0)
          ..ride(s1)
          ..ride(0)
          ..stand(3),
        v * _riderFactor(r),
        r,
      );
      final turn = rider.firstWhere((f) => f.s >= s1).atMs;
      return (
        rider: rider,
        best: best,
        shortcutAtMs: null,
        turnAtMs: turn,
        smallShortcut: false,
        finishExpected: false,
      );
    },
  ),
  for (final loop in [_square, _loop2k, _outAndBack1k]) ...[
    _whole(loop, _fwd),
    _whole(loop, _rev),
    _mid(loop, _fwd),
    _mid(loop, _rev),
  ],
];

CueRun _runOnce(CueScenario sc, NoiseModel noise, int seed) {
  final r = math.Random(seed);
  final setup = sc.build(r);
  return runCues(
    route: sc.route,
    rider: setup.rider,
    best: setup.best,
    expected: sc.direction,
    noise: noise,
    r: r,
    fair: sc.fair,
    shortcutAtMs: setup.shortcutAtMs,
    turnAtMs: setup.turnAtMs,
    smallShortcut: setup.smallShortcut,
    finishExpected: setup.finishExpected,
  );
}

int _seed(CueScenario sc, NoiseModel noise, int k) =>
    seedOf('cues|${sc.id}|${noise.name}|$k');

void main() {
  if (_replay.isNotEmpty) {
    test('replay $_replay', () {
      final [id, noiseName, seed] = _replay.split('|');
      final sc = _scenarios.firstWhere((s) => s.id == id);
      final noise = noiseModels.firstWhere((n) => n.name == noiseName);
      final run = _runOnce(sc, noise, int.parse(seed));
      // ignore: avoid_print
      run.log.forEach(print);
    });
    return;
  }

  group('cue simulation', () {
    var due = 0, spoken = 0;
    final errors = <String, List<double>>{};
    final markErrors = <String, List<double>>{};
    final wrongByModel = <String, Map<CueFailure, int>>{};
    for (final sc in _scenarios) {
      for (final noise in noiseModels) {
        test('${sc.id} · ${noise.name}', () {
          var failedRuns = 0;
          final byFailure = <CueFailure, int>{};
          String? first;
          for (var k = 0; k < _runs; k++) {
            final seed = _seed(sc, noise, k);
            final run = _runOnce(sc, noise, seed);
            if (sc.clean && noise == noiseless) {
              due += run.timeMarksDue;
              spoken += run.timeCuesSpoken;
            }
            (errors[noise.name] ??= []).addAll(run.gapErrorsS);
            for (final e in run.markErrorsM.entries) {
              (markErrors['${e.key} · ${noise.name}'] ??= []).addAll(e.value);
            }
            final byModel = wrongByModel[noise.name] ??= {};
            for (final f in run.failures) {
              byModel[f] = (byModel[f] ?? 0) + 1;
            }
            if (_print && run.failures.contains(CueFailure.unfairGap)) {
              // ignore: avoid_print
              print(
                'UNFAIR ${sc.id} · ${noise.name} seed $seed: '
                '${run.log.where((l) => l.startsWith('unfair')).join(' | ')}',
              );
            }
            if (run.failures.isEmpty) continue;
            failedRuns++;
            for (final f in run.failures) {
              byFailure[f] = (byFailure[f] ?? 0) + 1;
            }
            first ??= 'seed $seed: ${run.log.first}';
          }
          final share = noise == noiseless
              ? 0.0
              : noise.isStress
              ? _stressShare
              : _gateShare;
          final summary =
              '$failedRuns/$_runs failed $byFailure${first == null ? '' : ', $first'}';
          // ignore: avoid_print
          if (_print) print('${sc.id} · ${noise.name}: $summary');
          expect(
            failedRuns,
            lessThanOrEqualTo((share * _runs).floor()),
            reason: summary,
          );
        });
      }
    }
    tearDownAll(() {
      if (!_print) return;
      for (final MapEntry(key: name, value: e) in errors.entries) {
        final abs = [for (final x in e) x.abs()]..sort();
        double q(double p) =>
            abs.isEmpty ? 0 : abs[((abs.length - 1) * p).round()];
        // ignore: avoid_print
        print(
          'gap error $name: n ${abs.length}, p50 ${q(0.5).toStringAsFixed(1)} s, '
          'p90 ${q(0.9).toStringAsFixed(1)} s, p95 ${q(0.95).toStringAsFixed(1)} s, '
          'max ${q(1).toStringAsFixed(1)} s; failed runs by kind ${wrongByModel[name]}',
        );
      }
      for (final MapEntry(key: name, value: e) in markErrors.entries) {
        final abs = [for (final x in e) x.abs()]..sort();
        double q(double p) => abs[((abs.length - 1) * p).round()];
        // ignore: avoid_print
        print(
          'mark error $name: n ${abs.length}, p50 ${q(0.5).toStringAsFixed(0)} m, p95 ${q(0.95).toStringAsFixed(0)} m, p99 ${q(0.99).toStringAsFixed(0)} m, max ${q(1).toStringAsFixed(0)} m',
        );
      }
      // ignore: avoid_print
      print('time marks spoken on clean routes: $spoken of $due');
    });

    test('the spoken gap is close to the true gap (gate models)', () {
      for (final noise in noiseModels.where((n) => !n.isStress)) {
        final abs = [for (final x in errors[noise.name] ?? <double>[]) x.abs()]
          ..sort();
        expect(abs, isNotEmpty);
        expect(
          abs[((abs.length - 1) * 0.95).round()],
          lessThanOrEqualTo(_gapP95MaxS),
          reason: '95 % of the gaps under ${noise.name}',
        );
      }
    });

    test('the time comparison speaks on clean open routes', () {
      expect(due, greaterThan(0));
      expect(
        spoken / due,
        greaterThanOrEqualTo(_minSpokenShare),
        reason: '$spoken of $due time marks spoken',
      );
    });
  });

  final file = File(realRidesPath);
  group('real rides (local only)', () {
    if (!file.existsSync()) {
      test('real-ride fixture', () {}, skip: 'real-ride fixture not present');
      return;
    }
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final rides = json['rides'] as Map<String, dynamic>;
    for (final MapEntry(key: id, value: raw) in rides.entries) {
      final points = [
        for (final p in raw as List<dynamic>)
          (
            pos: _p(
              ((p as List<dynamic>)[0] as num).toDouble(),
              (p[1] as num).toDouble(),
            ),
            t: (p[2] as num).toDouble(),
          ),
      ];
      final route = SimRoute('ride $id', [for (final p in points) p.pos]);
      if (route.lengthM < 300) continue;
      for (final reverse in [false, true]) {
        for (final factor in [0.9, 1.1]) {
          test(
            'ride $id ${reverse ? 'reversed' : 'itself'} · best ×$factor',
            () {
              final s = route.cumulativeM;
              final endT = points.last.t;
              List<CueFix> fixes(double timeFactor) {
                final out = <CueFix>[
                  for (var i = 0; i < points.length; i++)
                    (
                      pos: points[i].pos,
                      s: s[i],
                      atMs:
                          ((reverse ? endT - points[i].t : points[i].t) *
                                  1000 *
                                  timeFactor)
                              .round(),
                      missing: false,
                    ),
                ];
                return reverse ? out.reversed.toList() : out;
              }

              final run = runCues(
                route: route,
                rider: fixes(1),
                best: fixes(factor),
                expected: reverse ? _rev : _fwd,
                noise: noiseless,
                r: math.Random(seedOf('real $id')),
              );
              expect(run.failures, isEmpty, reason: run.log.join('\n'));
            },
          );
        }
      }
    }
  });
}
