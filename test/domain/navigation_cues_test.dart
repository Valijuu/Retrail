import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/domain/route_group.dart';
import 'package:retrail/domain/route_progress.dart';

/// The best ride: 10 m/s along the whole route, a sample every 500 m.
BestSplits _bestRide(double lengthM) {
  final samples = [
    for (var m = 0.0; m <= lengthM; m += 500)
      (alongM: m, atMs: (m * 100).round()),
  ];
  return bestSplitsFor(
    activity: null,
    isLoop: false,
    direction: FollowDirection.forward,
    routeLengthM: lengthM,
    candidates: [
      BestCandidate(
        ride: RouteGroupRide(
          rideId: 1,
          timestampMs: 0,
          durationMs: (lengthM * 100).round(),
        ),
        isOriginal: true,
        samples: samples,
      ),
    ],
  )!;
}

/// A best ride that ends after 800 m: it has no split further on.
BestSplits _shortBestRide() => bestSplitsFor(
  activity: null,
  isLoop: false,
  direction: FollowDirection.forward,
  routeLengthM: 6000,
  candidates: [
    BestCandidate(
      ride: const RouteGroupRide(rideId: 1, timestampMs: 0, durationMs: 600000),
      isOriginal: true,
      samples: const [(alongM: 0, atMs: 0), (alongM: 800, atMs: 80000)],
    ),
  ],
)!;

/// A planner plus a rider who is at 10 m/s unless told otherwise.
class _Rig {
  _Rig(
    this.lengthM, {
    bool best = false,
    BestSplits? bestSplits,
    bool isLoop = false,
  }) : planner = NavigationCuePlanner(
         routeLengthM: lengthM,
         isLoop: isLoop,
         best: bestSplits ?? (best ? _bestRide(lengthM) : null),
       );

  final double lengthM;
  final NavigationCuePlanner planner;

  /// The clip ids that [update] gave, in order.
  List<String> at(
    double alongM, {
    int? atMs,
    int? routeTimeMs,
    bool off = false,
    bool joined = true,
    FollowDirection direction = FollowDirection.forward,
    int fixAgeMs = 0,
    double accuracyM = 5,
    double? remainingM,
    bool? finished,
  }) {
    final clock = atMs ?? (alongM * 100).round();
    final progress = RouteProgress(
      alongM: alongM,
      remainingM: remainingM ?? lengthM - alongM,
      offsetM: off ? 80 : 2,
      isOffRoute: off,
      isFinished: finished ?? (!off && (remainingM ?? lengthM - alongM) <= 0),
      hasJoined: joined,
    );
    return planner
        .update(
          NavigationFrame(
            progress: progress,
            direction: direction,
            atMs: clock,
            routeTimeMs: routeTimeMs ?? clock,
            fixAgeMs: fixAgeMs,
            accuracyM: accuracyM,
          ),
        )
        .expand((cue) => cue.clips)
        .toList();
  }

  /// Rides to [toM] in steps of 50 m at 10 m/s and collects every clip.
  List<String> ride(double fromM, double toM) => [
    for (var m = fromM + 50; m <= toM; m += 50) ...at(m),
  ];
}

void main() {
  group('distance marks', () {
    test('the first usable fix is a baseline — nothing is announced', () {
      expect(_Rig(6000).at(0), isEmpty);
    });

    test('every mark on a long route, then the finish, once each', () {
      final rig = _Rig(6000)..at(0);

      expect(rig.ride(0, 6000), [
        'remaining_5000',
        'remaining_4000',
        'remaining_3000',
        'remaining_2000',
        'remaining_1000',
        'remaining_500',
        'remaining_100',
        'remaining_50',
        'finish',
      ]);
    });

    test('every kilometre left, each followed by the gap (a best ride)', () {
      final rig = _Rig(7000, best: true)..at(0);

      final spoken = rig.ride(0, 7000);

      expect(spoken, [
        'remaining_6000',
        'level',
        'remaining_5000',
        'level',
        'remaining_4000',
        'level',
        'remaining_3000',
        'level',
        'remaining_2000',
        'level',
        'remaining_1000',
        'level',
        'remaining_500',
        'remaining_100',
        'remaining_50',
        'finish',
        'level',
        'time_off',
      ]);
    });

    test('a route of 800 m skips the long marks, keeps 500 m', () {
      final rig = _Rig(800)..at(0);

      expect(rig.ride(0, 800), [
        'remaining_500',
        'remaining_100',
        'remaining_50',
        'finish',
      ]);
    });

    test('a mark equal to the route length is skipped', () {
      final rig = _Rig(1000)..at(0);

      expect(rig.ride(0, 1000), [
        'remaining_500',
        'remaining_100',
        'remaining_50',
        'finish',
      ]);
    });

    test('joining mid-route — marks already passed stay silent', () {
      final rig = _Rig(6000);

      expect(rig.at(5500), isEmpty);
      expect(rig.ride(5500, 5950), ['remaining_100', 'remaining_50']);
    });

    test('a step across several marks announces only the last one', () {
      final rig = _Rig(6000)..at(5480);

      expect(rig.at(5960, atMs: 558000), ['remaining_50']);
    });

    test('the same frame twice announces nothing the second time', () {
      final rig = _Rig(6000)..at(950);

      expect(rig.at(1000), ['remaining_5000']);
      expect(rig.at(1000, atMs: 101000), isEmpty);
    });
  });

  group('silence', () {
    test('direction undecided — nothing', () {
      final rig = _Rig(6000)..at(950);

      expect(rig.at(1000, direction: FollowDirection.undecided), isEmpty);
    });

    test('before the route is joined — nothing', () {
      expect(_Rig(6000).at(1000, joined: false), isEmpty);
    });

    test('a fix older than 10 s — nothing, exactly 10 s still counts', () {
      final rig = _Rig(6000)..at(950);

      expect(rig.at(1000, fixAgeMs: 10001), isEmpty);
      expect(rig.at(1000, atMs: 101000, fixAgeMs: 10000), ['remaining_5000']);
    });

    test('accuracy worse than 30 m — nothing, exactly 30 m still counts', () {
      final rig = _Rig(6000)..at(950);

      expect(rig.at(1000, accuracyM: 30.5), isEmpty);
      expect(rig.at(1000, atMs: 101000, accuracyM: 30), ['remaining_5000']);
    });
  });

  group('leaving and rejoining the route', () {
    test('off route for more than 10 s — "route left" once', () {
      final rig = _Rig(6000)..at(500, atMs: 0);

      expect(rig.at(500, atMs: 1000, off: true), isEmpty);
      expect(rig.at(500, atMs: 11000, off: true), isEmpty);
      expect(rig.at(500, atMs: 11001, off: true), ['route_left']);
      expect(rig.at(500, atMs: 20000, off: true), isEmpty);
    });

    test('a too-fast step while the tracker catches up after a gap is a jump '
        'that keeps the comparison', () {
      final rig = _Rig(6000, best: true)..at(800, atMs: 80000);
      rig.at(850, atMs: 85000);
      rig.at(870, atMs: 125000); // 40 s gap: a jump
      final said = rig.at(1070, atMs: 126000); // +200 m in 1 s, over 1000 m

      expect(said, isEmpty);
      expect(rig.planner.timeComparison, TimeComparison.running);
    });

    test(
      'a GPS gap does not count as time off route (fresh 10 s after it)',
      () {
        final rig = _Rig(6000)..at(500, atMs: 0);
        rig.at(500, atMs: 1000, off: true);

        expect(rig.at(500, atMs: 12500, off: true), isEmpty);
        expect(rig.at(500, atMs: 18000, off: true), isEmpty);
        expect(rig.at(500, atMs: 22600, off: true), ['route_left']);
      },
    );

    test('a break in the off-route stretch restarts the 10 s', () {
      final rig = _Rig(6000)..at(500, atMs: 0);

      rig.at(500, atMs: 1000, off: true);
      rig.at(500, atMs: 9000);
      expect(rig.at(500, atMs: 15000, off: true), isEmpty);
      expect(rig.at(500, atMs: 20000, off: true), isEmpty);
      expect(rig.at(500, atMs: 25001, off: true), ['route_left']);
    });

    test('back on route for more than 10 s — "route back" once', () {
      final rig = _Rig(6000)..at(500, atMs: 0);
      rig.at(500, atMs: 1000, off: true);
      rig.at(500, atMs: 6000, off: true);
      rig.at(500, atMs: 12000, off: true);

      expect(rig.at(500, atMs: 13000), isEmpty);
      expect(rig.at(500, atMs: 18000), isEmpty);
      expect(rig.at(500, atMs: 23000), isEmpty);
      expect(rig.at(500, atMs: 23001), ['route_back']);
      expect(rig.at(500, atMs: 30000), isEmpty);
    });

    test('off route before the route was ever joined — no "route left"', () {
      final rig = _Rig(6000);

      expect(rig.at(0, atMs: 0, off: true, joined: false), isEmpty);
      expect(rig.at(0, atMs: 20000, off: true, joined: false), isEmpty);
    });

    test('a mark passed while off route is not announced later', () {
      final rig = _Rig(6000)..at(900, atMs: 0);
      rig.at(900, atMs: 1000, off: true);
      rig.at(900, atMs: 6000, off: true);
      rig.at(1050, atMs: 6000, off: true);

      expect(rig.at(1200, atMs: 12000, off: true), ['route_left']);
      expect(rig.at(1250, atMs: 13000), isEmpty);
    });
  });

  group('a loop compared from its start (#166)', () {
    test('metres come from the position along the route, so the tracker '
        'ending the lap early does not end it early here', () {
      final planner = NavigationCuePlanner(
        routeLengthM: 400,
        isLoop: false,
        lapFromStart: true,
      );
      RouteProgress at(double along, {double remaining = 0}) => RouteProgress(
        alongM: along,
        remainingM: remaining,
        offsetM: 2,
        isOffRoute: false,
        isFinished: remaining == 0,
        hasJoined: true,
      );
      NavigationFrame frame(RouteProgress p, int atMs) => NavigationFrame(
        progress: p,
        direction: FollowDirection.forward,
        atMs: atMs,
        routeTimeMs: atMs,
        fixAgeMs: 0,
        accuracyM: 5,
      );

      planner.update(frame(at(10, remaining: 390), 300000));
      planner.update(frame(at(100, remaining: 300), 309000));
      planner.update(frame(at(200, remaining: 200), 318000));
      planner.update(frame(at(300, remaining: 100), 327000));
      planner.update(frame(at(340, remaining: 60), 331000));
      // The tracker already shows 0 left at 380 m of 400.
      expect(
        planner.update(frame(at(380), 335000)).expand((c) => c.clips),
        isNot(contains('finish')),
      );
      expect(
        planner.update(frame(at(397), 337000)).expand((c) => c.clips),
        contains('finish'),
      );
    });

    test('ridden in reverse, the join falls on the second laid-out lap: '
        'still counted from the start', () {
      final planner = NavigationCuePlanner(
        routeLengthM: 400,
        isLoop: false,
        lapFromStart: true,
      );
      RouteProgress at(double along) => RouteProgress(
        alongM: along,
        remainingM: 400,
        offsetM: 2,
        isOffRoute: false,
        isFinished: false,
        hasJoined: true,
      );
      NavigationFrame frame(double along, int atMs) => NavigationFrame(
        progress: at(along),
        direction: FollowDirection.reverse,
        atMs: atMs,
        routeTimeMs: atMs,
        fixAgeMs: 0,
        accuracyM: 5,
      );

      planner.update(frame(415, 0));
      planner.update(frame(500, 10000));
      planner.update(frame(600, 20000));
      // 300 m from the start: the 100 m mark is due, not a finish.
      expect(planner.update(frame(715, 29000)).expand((c) => c.clips), [
        'remaining_100',
      ]);
    });
  });

  test('a finish reached in a jump carries no gap', () {
    final rig = _Rig(6000, best: true)..at(5000, atMs: 500000);
    // 40 s without a fix, then at the end: a jump.
    expect(rig.at(6000, atMs: 545000, routeTimeMs: 545000), [
      'finish',
      'time_off',
    ]);
  });

  group('time against the best ride', () {
    test('every kilometre — the gap, with a best ride', () {
      final rig = _Rig(6000, best: true)..at(900);

      expect(rig.at(1000, atMs: 100000, routeTimeMs: 112000), [
        'remaining_5000',
        'behind_10',
      ]);
    });

    test('ahead of the best ride', () {
      final rig = _Rig(6000, best: true)..at(900);

      expect(rig.at(1000, atMs: 100000, routeTimeMs: 90000), [
        'remaining_5000',
        'ahead_10',
      ]);
    });

    test(
      'gap examples — +2 level, +3 behind 5, -58 ahead 60, +61 behind more',
      () {
        List<String> gap(int routeTimeMs) {
          final rig = _Rig(6000, best: true)..at(900);
          return rig
              .at(1000, atMs: 100000, routeTimeMs: routeTimeMs)
              .skip(1)
              .toList();
        }

        expect(gap(102000), ['level']);
        expect(gap(103000), ['behind_5']);
        expect(gap(42000), ['ahead_60']);
        expect(gap(161000), ['behind_more']);
        expect(gap(39000), ['ahead_more']);
      },
    );

    test('the last comparison is kept for the trace (#212, #213)', () {
      final rig = _Rig(6000, best: true)..at(900);

      expect(rig.planner.lastComparison, isNull);
      rig.at(1000, atMs: 100000, routeTimeMs: 112000);

      final last = rig.planner.lastComparison!;
      expect(last.fromM, 900);
      expect(last.toM, 1000);
      expect(last.riderMs, 22000);
      expect(last.bestMs, 10000);
    });

    test('the last comparison is forgotten on a jump and a turnaround', () {
      final rig = _Rig(6000, best: true)..at(900);
      rig.at(1000, atMs: 100000);
      expect(rig.planner.lastComparison, isNotNull);

      // 15 s without a fix: a jump that keeps the comparison.
      rig.at(1300, atMs: 115000);
      expect(rig.planner.lastComparison, isNull);

      for (var m = 1350.0; m <= 2000; m += 50) {
        rig.at(m, atMs: 115000 + ((m - 1300) * 100).round());
      }
      expect(rig.planner.lastComparison, isNotNull);
      rig.at(1990, atMs: 186000, direction: FollowDirection.reverse);
      expect(rig.planner.lastComparison, isNull);
    });

    test('a pause in the best ride does not silence the rest (#211)', () {
      // The best ride rides 10 m/s but stands 120 s between 2000 and 2500 m.
      final best = bestSplitsFor(
        activity: null,
        isLoop: false,
        direction: FollowDirection.forward,
        routeLengthM: 6000,
        candidates: [
          BestCandidate(
            ride: const RouteGroupRide(
              rideId: 1,
              timestampMs: 0,
              durationMs: 720000,
            ),
            isOriginal: true,
            samples: [
              for (var m = 0.0; m <= 6000; m += 500)
                (alongM: m, atMs: (m * 100).round() + (m > 2000 ? 120000 : 0)),
            ],
          ),
        ],
      )!;
      final rig = _Rig(6000, bestSplits: best)..at(0);

      final spoken = rig.ride(0, 5000);

      expect(spoken, [
        'remaining_5000',
        'level',
        'remaining_4000',
        'level',
        'remaining_3000',
        'level',
        'remaining_2000',
        'level',
        'remaining_1000',
        'level',
      ]);
    });

    test('rounding to 5 s — 2.4 level, 2.5 → 5, 7.4 → 5, 7.5 → 10', () {
      List<String> gap(int routeTimeMs) {
        final rig = _Rig(6000, best: true)..at(900);
        return rig
            .at(1000, atMs: 100000, routeTimeMs: routeTimeMs)
            .skip(1)
            .toList();
      }

      expect(gap(102400), ['level']);
      expect(gap(102500), ['behind_5']);
      expect(gap(107400), ['behind_5']);
      expect(gap(107500), ['behind_10']);
    });

    test('a route under 1 km compares once, at half its length', () {
      final rig = _Rig(800, best: true)..at(350, atMs: 35000);

      expect(rig.at(410, atMs: 41000, routeTimeMs: 41000), ['level']);
      expect(rig.at(600, atMs: 60000, routeTimeMs: 60000), isEmpty);
    });

    test('a route under 3 km compares every 500 m', () {
      final rig = _Rig(2000, best: true)..at(400);

      expect(rig.at(500, atMs: 50000, routeTimeMs: 50000), ['level']);
    });

    test('a route of 3 km or more compares every km, not every 500 m', () {
      final rig = _Rig(3000, best: true)..at(400);

      expect(rig.at(500, atMs: 50000, routeTimeMs: 50000), isEmpty);
    });

    test('without a best ride — no time cues', () {
      final rig = _Rig(6000)..at(900);

      expect(rig.at(1000, atMs: 100000), ['remaining_5000']);
    });

    test('no split at the mark — silent', () {
      final rig = _Rig(6000, bestSplits: _shortBestRide())..at(2900);

      // The distance is spoken, the gap is not (no split there).
      expect(rig.at(3000, atMs: 300000), ['remaining_3000']);
    });
  });

  group('kilometres left without a best ride', () {
    test('a route over 10 km — every 5 km from 10 km left', () {
      final rig = _Rig(12000)..at(1900);

      expect(rig.at(2000, atMs: 200000), ['km_left_10']);
    });

    test('a route of 60 km starts at 50 km left', () {
      final rig = _Rig(60000)..at(9900);

      expect(rig.at(10000, atMs: 1000000), ['km_left_50']);
    });

    test('a route of 10 km or less — none', () {
      final rig = _Rig(10000)..at(4900);

      expect(rig.at(5000, atMs: 500000), ['remaining_5000']);
    });

    test('with a best ride too, and the gap right after it', () {
      final rig = _Rig(12000, best: true)..at(1900);

      expect(rig.at(2000, atMs: 200000, routeTimeMs: 200000), [
        'km_left_10',
        'level',
      ]);
    });
  });

  group('the finish', () {
    test('without a best ride — just the finish', () {
      final rig = _Rig(6000)..at(5900);

      expect(rig.at(6000), ['finish']);
    });

    test('with a best ride — the finish, its gap and the comparison ended', () {
      final rig = _Rig(6000, best: true)..at(5900);

      expect(rig.at(6000, routeTimeMs: 612000), [
        'finish',
        'behind_10',
        'time_off',
      ]);
    });

    test('a comparison already ended — the finish does not say it again', () {
      final rig = _Rig(6000, best: true)..at(4900, atMs: 490000);
      rig.at(4900, atMs: 495000, off: true);
      rig.at(4900, atMs: 500000, off: true);
      rig.at(4900, atMs: 506000, off: true);
      rig.at(4950, atMs: 511000);
      rig.at(5900, atMs: 600000);

      expect(rig.at(6000, atMs: 610000, routeTimeMs: 610000), ['finish']);
    });

    test('the screen\'s finish radius is too early to speak (29 m left)', () {
      final rig = _Rig(6000)..at(5900);

      expect(rig.at(5971, atMs: 597100, finished: true), ['remaining_50']);
      expect(rig.at(5979, atMs: 597900, finished: true), isEmpty);
    });

    test('a ride stopped inside the finish radius still hears the finish', () {
      final rig = _Rig(6000, best: true)..at(5900);
      rig.at(5971, atMs: 597100, finished: true);

      final cue = rig.planner.finishOnStop();

      expect(cue?.clips.first, 'finish');
      expect(cue?.clips.last, 'time_off');
      expect(rig.planner.finishOnStop(), isNull);
    });

    test('a ride stopped outside the finish radius hears nothing', () {
      final rig = _Rig(6000)..at(5900);

      expect(rig.planner.finishOnStop(), isNull);
    });

    test('a finish already spoken is not spoken again on stop', () {
      final rig = _Rig(6000)..at(5900);
      rig.at(6000);

      expect(rig.planner.finishOnStop(), isNull);
    });

    test('spoken within 5 m of the end, with the gap', () {
      final rig = _Rig(6000, best: true)..at(5900);
      rig.at(5971, atMs: 597100, finished: true);

      expect(rig.at(5995, atMs: 599500, routeTimeMs: 612000, finished: true), [
        'finish',
        'behind_15',
        'time_off',
      ]);
    });

    test(
      'no gap at the finish when the best ride dwelled in its last metres',
      () {
        final rig = _Rig(
          6000,
          bestSplits: bestSplitsFor(
            activity: null,
            direction: FollowDirection.forward,
            routeLengthM: 6000,
            isLoop: false,
            candidates: [
              BestCandidate(
                ride: const RouteGroupRide(
                  rideId: 1,
                  timestampMs: 0,
                  durationMs: 700000,
                ),
                isOriginal: true,
                samples: const [
                  (alongM: 0, atMs: 0),
                  (alongM: 5980, atMs: 600000),
                  (alongM: 5992, atMs: 650000),
                  (alongM: 6000, atMs: 700000),
                ],
              ),
            ],
          ),
        )..at(5900);

        expect(
          rig.at(5985, atMs: 610000, routeTimeMs: 610000, finished: true),
          ['finish', 'time_off'],
        );
      },
    );

    test('stopped 25 m short for 10 s — still spoken', () {
      final rig = _Rig(6000)..at(5900);
      rig.at(5975, atMs: 597500, finished: true);

      expect(rig.at(5975, atMs: 602000, finished: true), isEmpty);
      expect(rig.at(5976, atMs: 607500, finished: true), ['finish']);
    });

    test('standing still 25 m short is not enough before 10 s', () {
      final rig = _Rig(6000)..at(5900);
      rig.at(5975, atMs: 597500, finished: true);

      expect(rig.at(5975, atMs: 604000, finished: true), isEmpty);
    });

    test('walking slowly (1.3 m per fix) 29 m short is not standing still', () {
      final rig = _Rig(6000)..at(5900);
      var spoken = <String>[];
      for (var i = 0; i < 12; i++) {
        spoken = rig.at(
          5971 + i * 1.3,
          atMs: 597000 + i * 1100,
          finished: true,
        );
        expect(spoken, isNot(contains('finish')), reason: 'fix $i');
      }
    });

    test('after a turnaround, the old standstill anchor does not make the '
        'finish early', () {
      final rig = _Rig(1000)..at(900, atMs: 90000);
      rig.at(980, atMs: 98000);
      // Turned around at 980 m; reverse: done = 1000 - along, remaining = along.
      var atMs = 100000;
      List<String> back(double done) {
        atMs += 2000;
        return rig.at(
          1000 - done,
          atMs: atMs,
          direction: FollowDirection.reverse,
          remainingM: 1000 - done,
          finished: 1000 - done <= followFinishRadiusM,
        );
      }

      for (var done = 30.0; done <= 960; done += 10) {
        back(done);
      }
      for (var done = 970.0; done < 995; done += 2) {
        expect(back(done), isNot(contains('finish')), reason: 'done $done');
      }
    });

    test('an unusable fix after a jump does not report the jump again', () {
      final rig = _Rig(6000)..at(900, atMs: 90000);
      rig.at(1500, atMs: 91000);
      expect(rig.planner.lastUpdateJumped, isTrue);

      rig.at(1501, atMs: 92000, accuracyM: 80);
      expect(rig.planner.lastUpdateJumped, isFalse);
    });

    test('a jump is reported, a normal step is not', () {
      final rig = _Rig(6000)..at(900);
      rig.at(950, atMs: 95000);
      expect(rig.planner.lastUpdateJumped, isFalse);

      rig.at(1500, atMs: 96000);
      expect(rig.planner.lastUpdateJumped, isTrue);
    });

    test('GPS creep near the end does not reset the standstill', () {
      final rig = _Rig(6000)..at(5900);
      rig.at(5975, atMs: 597500, finished: true);
      rig.at(5976, atMs: 600000, finished: true);

      expect(rig.at(5977, atMs: 608000, finished: true), ['finish']);
    });

    test('nothing after the finish', () {
      final rig = _Rig(6000)..at(5900);
      rig.at(6000, atMs: 600000);

      expect(rig.at(6050, atMs: 605000), isEmpty);
    });

    test('a loop start is not a finish', () {
      final rig = _Rig(6000);

      expect(rig.at(10, atMs: 1000), isEmpty);
    });
  });

  group('jumps', () {
    test('a gap in the fixes — marks inside are silent, time stays on', () {
      final rig = _Rig(6000, best: true)..at(100, atMs: 10000);

      expect(rig.at(1400, atMs: 150000), isEmpty);
      for (var m = 1450.0; m < 2000; m += 50) {
        rig.at(m, atMs: 150000 + ((m - 1400) * 100).round());
      }
      expect(rig.at(2000, atMs: 210000, routeTimeMs: 222000), [
        'remaining_4000',
        'behind_10',
      ]);
    });

    test('a jump faster than 50 m/s — time is off to the finish', () {
      final rig = _Rig(6000, best: true)..at(2900, atMs: 290000);

      expect(rig.at(3400, atMs: 295000), ['time_off']);
      rig.at(3950, atMs: 300000);
      expect(rig.at(4000, atMs: 305000, routeTimeMs: 60000), [
        'remaining_2000',
      ]);
    });

    test('a pass jump without a gap (1 s, 400 m) — marks silent, time off', () {
      final rig = _Rig(6000, best: true)..at(1600, atMs: 160000);
      rig.at(1650, atMs: 165000);

      expect(rig.at(2100, atMs: 166000), ['time_off']);
      rig.at(2950, atMs: 251000);
      expect(rig.at(3000, atMs: 256000), ['remaining_3000']);
    });

    test('a short off-route moment — the rejoin keeps the time comparison', () {
      final rig = _Rig(6000, best: true)..at(950, atMs: 95000);
      rig.at(950, atMs: 96000, off: true);
      rig.at(990, atMs: 99000);

      expect(rig.at(1000, atMs: 100000), ['remaining_5000', 'level']);
    });

    test('rejoining after "route left" — time off, distance marks go on', () {
      final rig = _Rig(6000, best: true)..at(900, atMs: 0);
      rig.at(900, atMs: 1000, off: true);
      rig.at(900, atMs: 6000, off: true);
      rig.at(900, atMs: 12000, off: true);
      rig.at(1500, atMs: 13000);

      expect(rig.at(3950, atMs: 19000), isEmpty);
      expect(rig.at(4000, atMs: 22000, routeTimeMs: 99999), ['remaining_2000']);
    });

    test('after a pause — a mark reached meanwhile stays silent', () {
      final rig = _Rig(6000)..at(3900);
      rig.planner.resumed();

      expect(rig.at(4100, atMs: 391000), isEmpty);
      expect(rig.at(4150, atMs: 396000), isEmpty);
    });

    test('going back and forward again — no mark twice', () {
      final rig = _Rig(6000)..at(950);
      expect(rig.at(1000), ['remaining_5000']);
      rig.at(900, atMs: 101000);

      expect(rig.at(1000, atMs: 111000), isEmpty);
    });
  });

  group('second review', () {
    test('a slow shortcut (8 s off, 250 m on) — time comparison off', () {
      final rig = _Rig(6000, best: true)..at(1000, atMs: 100000);
      rig.at(1000, atMs: 101000, off: true);
      rig.at(1250, atMs: 109000);
      for (var m = 1300.0; m < 2000; m += 50) {
        rig.at(m, atMs: 109000 + ((m - 1250) * 100).round());
      }

      expect(rig.at(2000, atMs: 184000), ['remaining_4000']);
    });

    test('turning around — no time comparison, a fresh baseline', () {
      final rig = _Rig(6000, best: true)..at(950);
      rig.at(1000);

      expect(
        rig.at(
          4950,
          atMs: 105000,
          direction: FollowDirection.reverse,
          remainingM: 5000 + 50,
        ),
        ['time_off'],
      );
      expect(
        rig.at(
          5000,
          atMs: 110000,
          direction: FollowDirection.reverse,
          remainingM: 5000,
        ),
        ['remaining_5000'],
      );
    });

    test('the rider joins before the best ride\'s first sample', () {
      final late = bestSplitsFor(
        activity: null,
        isLoop: false,
        direction: FollowDirection.forward,
        routeLengthM: 6000,
        candidates: [
          BestCandidate(
            ride: const RouteGroupRide(
              rideId: 1,
              timestampMs: 0,
              durationMs: 600000,
            ),
            isOriginal: true,
            samples: [
              for (var m = 20.0; m <= 6000; m += 500)
                (alongM: m, atMs: ((m - 20) * 100).round()),
            ],
          ),
        ],
      );
      final rig = _Rig(6000, bestSplits: late)..at(0);
      for (var m = 50.0; m < 1000; m += 50) {
        rig.at(m);
      }

      expect(rig.at(1000), ['remaining_5000', 'level']);
    });

    test('two fixes with the same time — a jump, time stays on', () {
      final rig = _Rig(6000, best: true)..at(950);

      expect(rig.at(1000, atMs: 95000), isEmpty);
      for (var m = 1050.0; m < 2000; m += 50) {
        rig.at(m, atMs: 95000 + ((m - 1000) * 100).round());
      }
      expect(rig.at(2000, atMs: 195000), ['remaining_4000', 'level']);
    });
  });

  group('time comparison ended', () {
    test('it runs while a best ride is there', () {
      final rig = _Rig(6000, best: true)..at(950);

      expect(rig.planner.timeComparison, TimeComparison.running);
      expect(rig.planner.timeOffReason, isNull);
    });

    test('route left with a best ride — told once, with the reason', () {
      final rig = _Rig(6000, best: true)..at(900, atMs: 0);
      rig.at(900, atMs: 1000, off: true);
      rig.at(900, atMs: 6000, off: true);

      expect(rig.at(900, atMs: 12000, off: true), ['route_left', 'time_off']);
      expect(rig.planner.timeComparison, TimeComparison.off);
      expect(rig.planner.timeOffReason, TimeOffReason.leftRoute);
      expect(rig.at(900, atMs: 20000, off: true), isEmpty);
    });

    test('route left without a best ride — no time hint', () {
      final rig = _Rig(6000)..at(900, atMs: 0);
      rig.at(900, atMs: 1000, off: true);
      rig.at(900, atMs: 6000, off: true);

      expect(rig.at(900, atMs: 12000, off: true), ['route_left']);
      expect(rig.planner.timeComparison, TimeComparison.unavailable);
    });

    test('a shortcut at more than 50 m/s — told once', () {
      final rig = _Rig(6000, best: true)..at(2900, atMs: 290000);

      expect(rig.at(3400, atMs: 295000), ['time_off']);
      expect(rig.planner.timeOffReason, TimeOffReason.shortcut);
      expect(rig.at(3450, atMs: 300000), isEmpty);
    });

    test('a slow shortcut after a short off-route stretch — told', () {
      final rig = _Rig(6000, best: true)..at(1000, atMs: 100000);
      rig.at(1000, atMs: 101000, off: true);

      expect(rig.at(1250, atMs: 109000), ['time_off']);
      expect(rig.planner.timeOffReason, TimeOffReason.shortcut);
    });

    test('turning around — told with its reason', () {
      final rig = _Rig(6000, best: true)..at(950);
      rig.at(1000);
      rig.at(
        4950,
        atMs: 105000,
        direction: FollowDirection.reverse,
        remainingM: 5050,
      );

      expect(rig.planner.timeOffReason, TimeOffReason.turnaround);
    });

    test('already ended — a second reason says nothing more', () {
      final rig = _Rig(6000, best: true)..at(900, atMs: 0);
      rig.at(900, atMs: 1000, off: true);
      rig.at(900, atMs: 6000, off: true);
      rig.at(900, atMs: 12000, off: true);
      rig.at(1500, atMs: 13000);

      expect(rig.at(3950, atMs: 19000), isEmpty);
      expect(rig.planner.timeOffReason, TimeOffReason.leftRoute);
    });

    test('a loop — unavailable from the start, never a hint', () {
      final rig = _Rig(3000, best: true, isLoop: true)
        ..at(1000, remainingM: 3000, atMs: 100000);

      expect(rig.planner.timeComparison, TimeComparison.unavailable);
      expect(rig.at(1100, remainingM: 2900, atMs: 110000), isEmpty);
      expect(rig.at(3500, remainingM: 500, atMs: 112000), isEmpty);
    });

    test('a pause or a gap that keeps the comparison — no hint', () {
      final rig = _Rig(6000, best: true)..at(900, atMs: 90000);

      expect(rig.at(1400, atMs: 150000), isEmpty);
      expect(rig.planner.timeComparison, TimeComparison.running);
    });
  });

  group('loops', () {
    test('joined mid-way — marks from the remaining distance', () {
      final rig = _Rig(3000, isLoop: true)
        ..at(1000, remainingM: 3000, atMs: 100000);
      for (var m = 1050.0; m < 2000; m += 50) {
        rig.at(m, remainingM: 4000 - m, atMs: (m * 100).round());
      }

      expect(rig.at(2000, remainingM: 2000, atMs: 200000), ['remaining_2000']);
    });

    test('a loop with a best ride — no time comparison', () {
      final rig = _Rig(3000, best: true, isLoop: true)
        ..at(1000, remainingM: 3000, atMs: 100000);
      for (var m = 1050.0; m < 2000; m += 50) {
        rig.at(m, remainingM: 4000 - m, atMs: (m * 100).round());
      }

      expect(rig.at(2000, remainingM: 2000, atMs: 200000), ['remaining_2000']);
    });
  });
}
