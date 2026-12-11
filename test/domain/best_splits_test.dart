import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/route_group.dart';

const _routeLengthM = 1000.0;

/// A ride straight along the route: 500 m per 50 s.
const List<AlongSample> _straight = [
  (alongM: 0, atMs: 0),
  (alongM: 500, atMs: 50000),
  (alongM: 1000, atMs: 100000),
];

BestCandidate _ride(
  int id,
  List<AlongSample> samples, {
  int durationMs = 100000,
  double? coverage = 1,
  bool original = false,
  int timestampMs = 0,
  ActivityType? activity,
}) => BestCandidate(
  ride: RouteGroupRide(
    rideId: id,
    timestampMs: timestampMs,
    durationMs: durationMs,
    coverage: coverage,
  ),
  isOriginal: original,
  samples: samples,
  activity: activity,
);

BestSplits? _best(
  List<BestCandidate> candidates, {
  FollowDirection direction = FollowDirection.forward,
  ActivityType? activity,
}) => bestSplitsFor(
  activity: activity,
  isLoop: false,
  direction: direction,
  routeLengthM: _routeLengthM,
  candidates: candidates,
);

BestSplits _splitsOf(List<AlongSample> samples, {int durationMs = 100000}) =>
    _best([_ride(1, samples, durationMs: durationMs)])!;

void main() {
  group('BestSplits.timeAtM', () {
    test('no samples — no splits (bestSplitsFor gives null)', () {
      expect(_best([_ride(1, const [], original: true)]), isNull);
    });

    test('one sample — not usable, no splits', () {
      expect(
        _best([
          _ride(1, const [(alongM: 0, atMs: 0)]),
        ]),
        isNull,
      );
    });

    test('at the first sample — 0 ms (time is relative to the join)', () {
      final splits = _splitsOf(const [
        (alongM: 200, atMs: 5000),
        (alongM: 700, atMs: 105000),
      ]);

      expect(splits.timeAtM(200), 0);
    });

    test('before the first sample — null', () {
      final splits = _splitsOf(const [
        (alongM: 200, atMs: 5000),
        (alongM: 700, atMs: 105000),
      ]);

      expect(splits.timeAtM(100), isNull);
    });

    test('between two samples — time interpolated by distance', () {
      expect(_splitsOf(_straight).timeAtM(250), 25000);
    });

    test('exactly on a sample — that sample\'s time', () {
      expect(_splitsOf(_straight).timeAtM(500), 50000);
    });

    test('past the last sample, before the finish — null', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 800, atMs: 160000),
      ]);

      expect(splits.timeAtM(900), isNull);
    });

    test(
      'at the route end — the last sample\'s time when it reached the finish',
      () {
        final splits = _splitsOf(_straight, durationMs: 195000);

        expect(splits.timeAtM(_routeLengthM), 50000 * 2);
      },
    );

    test('last sample short of the finish radius — no finish split', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 900, atMs: 90000),
      ]);

      expect(splits.timeAtM(_routeLengthM), isNull);
    });

    test('gap of exactly 60 s — still interpolated', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 600, atMs: 60000),
        (alongM: 1000, atMs: 100000),
      ]);

      expect(splits.timeAtM(300), 30000);
    });

    test('mark inside a 90 s gap — null, marks outside keep theirs', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 300, atMs: 30000),
        (alongM: 600, atMs: 120000),
        (alongM: 1000, atMs: 160000),
      ]);

      expect(splits.timeAtM(450), isNull);
      expect(splits.timeAtM(150), 15000);
      expect(splits.timeAtM(800), 140000);
    });

    test('small backward jitter — progress never decreases', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 100, atMs: 10000),
        (alongM: 95, atMs: 11000),
        (alongM: 200, atMs: 20000),
      ]);

      expect(splits.timeAtM(100), 10000);
      expect(splits.timeAtM(150), 15000);
    });
  });

  group('BestSplits.elapsedMs', () {
    test('within one stretch — the time between the two distances', () {
      expect(_splitsOf(_straight).elapsedMs(250, 750), 50000);
    });

    test(
      'across a 90 s gap — the gap counts at the ride\'s moving pace (#211)',
      () {
        // Gap-free: 300 m in 30 s and 400 m in 40 s, so 10 m/s; the 300 m of
        // the gap count 30 s instead of the 90 s the ride took (a pause).
        final splits = _splitsOf(const [
          (alongM: 0, atMs: 0),
          (alongM: 300, atMs: 30000),
          (alongM: 600, atMs: 120000),
          (alongM: 1000, atMs: 160000),
        ]);

        expect(splits.elapsedMs(100, 800), 20000 + 30000 + 20000);
        expect(splits.elapsedMs(700, 900), 20000);
      },
    );

    test('two gaps — each counts at the moving pace (#211)', () {
      // Gap-free: 200 m in 20 s, 200 m in 20 s and 200 m in 20 s: 10 m/s.
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 200, atMs: 20000),
        (alongM: 400, atMs: 200000),
        (alongM: 600, atMs: 220000),
        (alongM: 800, atMs: 400000),
        (alongM: 1000, atMs: 420000),
      ]);

      expect(splits.elapsedMs(0, 1000), 100000);
    });

    test('the moving pace leaves the gap stretches out (#211)', () {
      // Gap-free: 100 m in 20 s and 400 m in 40 s, so 500 m in 60 s; the
      // gap's 500 m (80 s ridden) count 60 s.
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 100, atMs: 20000),
        (alongM: 600, atMs: 100000),
        (alongM: 1000, atMs: 140000),
      ]);

      expect(splits.elapsedMs(0, 1000), 20000 + 60000 + 40000);
    });

    test('the gaps are counted for the trace (#212)', () {
      expect(_splitsOf(_straight).gapCount, 0);
      expect(
        _splitsOf(const [
          (alongM: 0, atMs: 0),
          (alongM: 300, atMs: 30000),
          (alongM: 600, atMs: 120000),
          (alongM: 1000, atMs: 160000),
        ]).gapCount,
        1,
      );
    });

    test('a bridged gap never counts less than nothing', () {
      // A gap that goes back along the route cannot be kept by the chain, so
      // its bridged time is at least zero.
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 300, atMs: 30000),
        (alongM: 301, atMs: 120000),
        (alongM: 1000, atMs: 190000),
      ]);

      expect(splits.elapsedMs(0, 1000), greaterThanOrEqualTo(0));
    });

    test('a mark inside the gap still has no split (#211)', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 300, atMs: 30000),
        (alongM: 600, atMs: 120000),
        (alongM: 1000, atMs: 160000),
      ]);

      expect(splits.elapsedMs(100, 450), isNull);
      expect(splits.elapsedMs(450, 800), isNull);
    });

    test('a gap of exactly 60 s is ridden time, not a gap', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 300, atMs: 30000),
        (alongM: 600, atMs: 90000),
        (alongM: 1000, atMs: 130000),
      ]);

      expect(splits.elapsedMs(0, 1000), 130000);
    });
  });

  group('bestSplitsFor — outliers', () {
    test('a sample too fast to be real is dropped', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 300, atMs: 30000),
        (alongM: 950, atMs: 31000),
        (alongM: 600, atMs: 60000),
        (alongM: 1000, atMs: 100000),
      ]);

      expect(splits.timeAtM(450), 45000);
    });

    test('a spike ahead of the ride (40 m) is replaced', () {
      final splits = _splitsOf(const [
        (alongM: 0, atMs: 0),
        (alongM: 100, atMs: 10000),
        (alongM: 160, atMs: 11000),
        (alongM: 120, atMs: 12000),
        (alongM: 300, atMs: 30000),
      ]);

      expect(splits.timeAtM(110), 11000);
      expect(splits.timeAtM(150), 15000);
    });

    test('a loop gives no splits', () {
      expect(
        bestSplitsFor(
          activity: null,
          isLoop: true,
          direction: FollowDirection.forward,
          routeLengthM: _routeLengthM,
          candidates: [_ride(1, _straight)],
        ),
        isNull,
      );
    });

    const loopInReverse = <AlongSample>[
      (alongM: 0, atMs: 0),
      (alongM: 990, atMs: 1000),
      (alongM: 900, atMs: 10000),
      (alongM: 500, atMs: 50000),
      (alongM: 5, atMs: 99500),
    ];

    test(
      'a loop ridden in reverse, first sample on the far side — reverse',
      () {
        expect(
          _best([_ride(1, loopInReverse)], direction: FollowDirection.reverse),
          isNotNull,
        );
        expect(_best([_ride(1, loopInReverse)]), isNull);
      },
    );
  });

  group('bestSplitsFor — direction', () {
    test('forward ride for a forward follow — the ride\'s distances', () {
      expect(_splitsOf(_straight).timeAtM(250), 25000);
    });

    test('reverse ride for a reverse follow — distance is length - along', () {
      final splits = _best([
        _ride(1, const [
          (alongM: 900, atMs: 0),
          (alongM: 600, atMs: 30000),
          (alongM: 0, atMs: 150000),
        ]),
      ], direction: FollowDirection.reverse)!;

      expect(splits.timeAtM(100), 0);
      expect(splits.timeAtM(250), 15000);
    });

    test('ride without net movement — not usable', () {
      expect(
        _best([
          _ride(1, const [
            (alongM: 300, atMs: 0),
            (alongM: 500, atMs: 20000),
            (alongM: 300, atMs: 40000),
          ]),
        ]),
        isNull,
      );
    });

    test('undecided follow — null', () {
      expect(
        _best([_ride(1, _straight)], direction: FollowDirection.undecided),
        isNull,
      );
    });

    test('only a reverse ride for a forward follow — null', () {
      expect(
        _best([
          _ride(1, const [(alongM: 1000, atMs: 0), (alongM: 0, atMs: 200000)]),
        ]),
        isNull,
      );
    });
  });

  group('bestSplitsFor — candidates', () {
    test('no candidates — null', () {
      expect(_best(const []), isNull);
    });

    test('the original competes without a coverage', () {
      final best = _best([_ride(7, _straight, coverage: null, original: true)]);

      expect(best?.rideId, 7);
    });

    test('follow with 90 % coverage — a candidate (inclusive)', () {
      expect(_best([_ride(2, _straight, coverage: 0.9)])?.rideId, 2);
    });

    test('follow with 85 % coverage — not a candidate', () {
      expect(_best([_ride(2, _straight, coverage: 0.85)]), isNull);
    });

    test('follow with unknown coverage — not a candidate', () {
      expect(_best([_ride(2, _straight, coverage: null)]), isNull);
    });

    test('the fastest of several eligible rides wins', () {
      final best = _best([
        _ride(1, _straight, durationMs: 200000),
        _ride(2, _straight, durationMs: 180000),
        _ride(3, _straight, durationMs: 190000),
      ]);

      expect(best?.rideId, 2);
    });

    test('equal times — the older ride wins', () {
      final best = _best([
        _ride(1, _straight, timestampMs: 5000),
        _ride(2, _straight, timestampMs: 1000),
      ]);

      expect(best?.rideId, 2);
    });

    test('untimed ride (0 ms) ranks last', () {
      final best = _best([
        _ride(1, _straight, durationMs: 0),
        _ride(2, _straight, durationMs: 250000),
      ]);

      expect(best?.rideId, 2);
    });

    test('faster ride in the other direction — the slower one wins', () {
      final best = _best([
        _ride(1, const [
          (alongM: 1000, atMs: 0),
          (alongM: 0, atMs: 150000),
        ], durationMs: 150000),
        _ride(2, _straight, durationMs: 200000),
      ]);

      expect(best?.rideId, 2);
    });

    test('fastest ride cannot compute splits — the next one wins', () {
      final best = _best([
        _ride(1, const [(alongM: 0, atMs: 0)], durationMs: 150000),
        _ride(2, _straight, durationMs: 200000),
      ]);

      expect(best?.rideId, 2);
    });
  });

  group('bestSplitsFor — a loop compared from its start (#166)', () {
    BestSplits? fromStart(List<AlongSample> samples) => bestSplitsFor(
      activity: null,
      isLoop: false,
      fromStart: true,
      direction: FollowDirection.forward,
      routeLengthM: _routeLengthM,
      candidates: [_ride(1, samples, original: true)],
    );

    test('a best ride that began at the start counts', () {
      expect(
        fromStart(const [
          (alongM: 10, atMs: 0),
          (alongM: 500, atMs: 50000),
          (alongM: 1000, atMs: 100000),
        ]),
        isNotNull,
      );
    });

    test('a best ride that began 200 m in does not', () {
      expect(
        fromStart(const [
          (alongM: 200, atMs: 0),
          (alongM: 500, atMs: 30000),
          (alongM: 1000, atMs: 80000),
        ]),
        isNull,
      );
    });
  });

  group('only rides of the follow\'s activity (#212)', () {
    const longboard = ActivityType.longboard;

    test('a faster ride of another activity is left out: the longboard '
        'original is the best ride', () {
      final best = _best(activity: longboard, [
        _ride(1, _straight, original: true, activity: longboard),
        _ride(2, _straight, durationMs: 50000, activity: ActivityType.scooter),
      ]);

      expect(best?.rideId, 1);
    });

    test('no ride of the same activity — no best ride', () {
      final best = _best(activity: longboard, [
        _ride(1, _straight, original: true, activity: ActivityType.skateboard),
        _ride(2, _straight, activity: ActivityType.skateboard),
      ]);

      expect(best, isNull);
    });

    test('an original without an activity counts for any activity', () {
      final best = _best(activity: longboard, [
        _ride(1, _straight, original: true),
        _ride(2, _straight, durationMs: 120000, activity: longboard),
      ]);

      expect(best?.rideId, 1);
    });

    test('a follow without an activity does not count', () {
      final best = _best(activity: longboard, [
        _ride(2, _straight, durationMs: 50000),
        _ride(3, _straight, activity: longboard),
      ]);

      expect(best?.rideId, 3);
    });

    test('an original of another activity is left out: a follow of the same '
        'activity wins', () {
      final best = _best(activity: longboard, [
        _ride(1, _straight, original: true, activity: ActivityType.ski),
        _ride(2, _straight, durationMs: 120000, activity: longboard),
      ]);

      expect(best?.rideId, 2);
    });

    test('the follow\'s activity unknown — every candidate counts', () {
      final best = _best([
        _ride(1, _straight, original: true, activity: longboard),
        _ride(2, _straight, durationMs: 50000, activity: ActivityType.ski),
      ]);

      expect(best?.rideId, 2);
    });

    test('countsForActivity tells which candidates count', () {
      final original = _ride(1, _straight, original: true);
      final scooter = _ride(2, _straight, activity: ActivityType.scooter);

      expect(countsForActivity(original, longboard), isTrue);
      expect(countsForActivity(scooter, longboard), isFalse);
      expect(countsForActivity(scooter, null), isTrue);
    });
  });
}
