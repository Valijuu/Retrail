import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/domain/route_group.dart';
import 'package:retrail/domain/route_progress.dart';
import 'package:retrail/domain/turn_hints.dart';
import 'package:retrail/navigation/navigation_announcer.dart';
import 'package:retrail/navigation/navigation_session.dart';

class _Player implements NavigationClipPlayer {
  final played = <String>[];
  int stops = 0;
  int disposes = 0;
  int prepares = 0;

  @override
  Future<void> play(String clip) async => played.add(clip);

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> prepare() async => prepares++;

  @override
  Future<void> dispose() async => disposes++;
}

const _length = 6000.0;

RouteProgress _at(double along) => RouteProgress(
  alongM: along,
  remainingM: _length - along,
  offsetM: 2,
  isOffRoute: false,
  isFinished: along >= _length,
  hasJoined: true,
);

BestCandidate _bestRide() => BestCandidate(
  ride: const RouteGroupRide(rideId: 1, timestampMs: 0, durationMs: 600000),
  isOriginal: true,
  samples: [
    for (var m = 0.0; m <= _length; m += 500)
      (alongM: m, atMs: (m * 100).round()),
  ],
);

void main() {
  late _Player player;
  late int changed;

  setUp(() {
    player = _Player();
    changed = 0;
  });

  NavigationSession session(
    Future<List<BestCandidate>> candidates, {
    Future<List<Turn>?> Function(FollowDirection)? turnsFor,
  }) => NavigationSession(
    routeLengthM: _length,
    isLoop: false,
    announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
    candidates: candidates,
    turnsFor: turnsFor,
    onChanged: () => changed++,
  );

  void fix(
    NavigationSession s,
    double along, {
    FollowDirection direction = FollowDirection.forward,
    int? atMs,
    int fixAgeMs = 0,
    double speedMps = 5,
  }) => s.onFix(
    progress: _at(along),
    direction: direction,
    atMs: atMs ?? (along * 100).round(),
    fixAgeMs: fixAgeMs,
    accuracyM: 5,
    speedMps: speedMps,
  );

  test('the player is readied when the session starts', () async {
    session(Future.value(const []));

    expect(player.prepares, 1);
  });

  test('silent until the candidates are read', () async {
    final gate = Completer<List<BestCandidate>>();
    final s = session(gate.future);

    fix(s, 950);
    fix(s, 1000);
    expect(s.timeComparison, isNull);

    gate.complete(const []);
    await s.loaded;
    fix(s, 1050);
    fix(s, 1100);
    await s.announcer.idle;
    expect(player.played, isEmpty);
  });

  test('a mark is spoken through the announcer', () async {
    final s = session(Future.value(const []));
    await s.loaded;

    fix(s, 950);
    fix(s, 1000);
    await s.announcer.idle;

    expect(player.played, ['remaining_5000']);
  });

  test('undecided direction — nothing, and no planner yet', () async {
    final s = session(Future.value(const []));
    await s.loaded;

    fix(s, 950, direction: FollowDirection.undecided);
    fix(s, 1000, direction: FollowDirection.undecided);

    expect(s.timeComparison, isNull);
    expect(player.played, isEmpty);
  });

  test('the best splits are taken once the direction is decided', () async {
    final s = session(Future.value([_bestRide()]));
    await s.loaded;

    fix(s, 950);
    expect(s.timeComparison, TimeComparison.running);
    expect(changed, 1);

    fix(s, 1000, atMs: 100000);
    await s.announcer.idle;
    expect(player.played, ['remaining_5000', 'level']);
  });

  test('the trace names the best ride and each gap, never a position '
      '(#212, #213)', () async {
    final trace = <String>[];
    final s = NavigationSession(
      routeLengthM: _length,
      isLoop: false,
      announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
      candidates: Future.value([_bestRide()]),
      trace: trace.add,
    );
    await s.loaded;

    fix(s, 950);
    fix(s, 1000, atMs: 104000);
    await s.announcer.idle;

    expect(
      trace,
      contains(
        'planner: direction forward, best ride #1 (0 gaps), running, '
        'activity unknown: every candidate counts',
      ),
    );
    expect(
      trace,
      contains('gap +4.0 s: from=950m to=1000m, rider 9.0 s, best 5.0 s'),
    );
  });

  test('only rides of the follow\'s activity compete, and the trace says how '
      'many another activity left out (#212)', () async {
    final trace = <String>[];
    final scooter = BestCandidate(
      ride: const RouteGroupRide(rideId: 2, timestampMs: 0, durationMs: 1000),
      isOriginal: false,
      samples: _bestRide().samples,
      activity: ActivityType.scooter,
    );
    final s = NavigationSession(
      routeLengthM: _length,
      isLoop: false,
      announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
      candidates: Future.value([_bestRide(), scooter]),
      activity: ActivityType.longboard,
      trace: trace.add,
    );
    await s.loaded;

    fix(s, 950);

    expect(
      trace,
      contains(
        'planner: direction forward, best ride #1 (0 gaps), running, '
        '1 of 2 rides of another activity left out',
      ),
    );
  });

  group('no comparison only because of another activity (#212)', () {
    NavigationSession session(List<BestCandidate> candidates) =>
        NavigationSession(
          routeLengthM: _length,
          isLoop: false,
          announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
          candidates: Future.value(candidates),
          activity: ActivityType.longboard,
        );
    final scooterOriginal = BestCandidate(
      ride: const RouteGroupRide(rideId: 1, timestampMs: 0, durationMs: 600000),
      isOriginal: true,
      samples: _bestRide().samples,
      activity: ActivityType.scooter,
    );

    test(
      'only rides of another activity — the reason is other activity',
      () async {
        final s = session([scooterOriginal]);
        await s.loaded;

        fix(s, 950);

        expect(s.timeComparison, TimeComparison.unavailable);
        expect(s.otherActivityOnly, isTrue);
      },
    );

    test('no ride at all — not the other-activity reason', () async {
      final s = session(const []);
      await s.loaded;

      fix(s, 950);

      expect(s.timeComparison, TimeComparison.unavailable);
      expect(s.otherActivityOnly, isFalse);
    });

    test('a best ride of the same activity — not the reason either', () async {
      final s = session([_bestRide()]);
      await s.loaded;

      fix(s, 950);

      expect(s.timeComparison, TimeComparison.running);
      expect(s.otherActivityOnly, isFalse);
    });
  });

  test('without full detail the fix trace rounds route metres to 100 m '
      '(#213 privacy)', () async {
    final trace = <String>[];
    final s = NavigationSession(
      routeLengthM: _length,
      isLoop: false,
      announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
      candidates: Future.value(const []),
      trace: trace.add,
      detailedTrace: false,
    );
    await s.loaded;

    fix(s, 1234);

    expect(trace.last, startsWith('fix t=123s along~1200m left~4800m '));
    expect(trace.join('\n'), isNot(contains('1234')));
  });

  test('without a best ride the comparison is unavailable', () async {
    final s = session(Future.value(const []));
    await s.loaded;

    fix(s, 950);

    expect(s.timeComparison, TimeComparison.unavailable);
  });

  test('a failed read of the rides — no best ride, still the marks', () async {
    final s = session(Future<List<BestCandidate>>.error(StateError('db')));
    await s.loaded.catchError((_) => <BestCandidate>[]);

    fix(s, 950);
    fix(s, 1000);
    await s.announcer.idle;

    expect(player.played, ['remaining_5000']);
  });

  test('the change callback fires when the comparison ends', () async {
    final s = session(Future.value([_bestRide()]));
    await s.loaded;
    fix(s, 2900, atMs: 290000);
    final before = changed;

    fix(s, 3400, atMs: 295000);
    await s.announcer.idle;

    expect(s.timeComparison, TimeComparison.off);
    expect(s.timeOffReason, TimeOffReason.shortcut);
    expect(changed, before + 1);
    expect(player.played, contains('time_off'));
  });

  test('stop cuts the player and nothing more is spoken', () async {
    final s = session(Future.value(const []));
    await s.loaded;
    fix(s, 950);

    await s.stop();
    fix(s, 1000);
    await s.announcer.idle;

    expect(player.stops, 1);
    expect(player.played, isEmpty);
  });

  test('a stop inside the finish radius still speaks the finish', () async {
    final s = session(Future.value(const []));
    await s.loaded;
    fix(s, 5900);
    s.onFix(
      progress: const RouteProgress(
        alongM: 5975,
        remainingM: 25,
        offsetM: 2,
        isOffRoute: false,
        isFinished: true,
        hasJoined: true,
      ),
      direction: FollowDirection.forward,
      atMs: 597500,
      fixAgeMs: 0,
      accuracyM: 5,
    );

    s.finishOnStop();
    await s.stop();

    expect(player.played, contains('finish'));
  });

  test('resuming after a pause is passed to the planner', () async {
    final s = session(Future.value(const []));
    await s.loaded;
    fix(s, 3900);

    s.resumed();
    fix(s, 4100, atMs: 391000);
    await s.announcer.idle;

    expect(player.played, isEmpty);
  });

  group('a loop (#166)', () {
    NavigationSession loop() => NavigationSession(
      routeLengthM: _length,
      isLoop: true,
      announcer: NavigationAnnouncer(player: player, nowMs: () => 0),
      candidates: Future.value([_bestRide()]),
      onChanged: () => changed++,
    );

    void loopFix(NavigationSession s, double along, double fromStartM) =>
        s.onFix(
          progress: _at(along),
          direction: FollowDirection.forward,
          atMs: (along * 100).round(),
          fixAgeMs: 0,
          accuracyM: 5,
          fromStartM: fromStartM,
        );

    test('joined at its start — compared like a line', () async {
      final s = loop();
      await s.loaded;

      loopFix(s, 10, 10);
      loopFix(s, 20, 20);

      expect(s.timeComparison, TimeComparison.running);
    });

    test('joined in the middle — distance only', () async {
      final s = loop();
      await s.loaded;

      loopFix(s, 2000, 800);
      loopFix(s, 2010, 810);

      expect(s.timeComparison, TimeComparison.unavailable);
    });
  });

  group('turn hints (#193)', () {
    const turn = Turn(alongM: 3000, kind: TurnKind.right, angleDeg: 90);

    test(
      'the turns are found once the direction is decided and spoken',
      () async {
        final asked = <FollowDirection>[];
        final s = session(
          Future.value(const []),
          turnsFor: (direction) async {
            asked.add(direction);
            return [turn];
          },
        );
        await s.loaded;

        fix(s, 2900);
        await pumpEventQueue();
        fix(s, 2940);
        fix(s, 2952);
        fix(s, 2992);
        await s.announcer.idle;

        expect(asked, [FollowDirection.forward]);
        expect(player.played, ['turn_right_50', 'turn_right_now']);
      },
    );

    test('without turnsFor the turns are silent', () async {
      final s = session(Future.value(const []));
      await s.loaded;

      for (final along in [2900.0, 2940.0, 2948.0, 2992.0]) {
        fix(s, along);
      }
      await s.announcer.idle;

      expect(player.played, isEmpty);
    });

    test('a route too coarse: no turn cues, and the screen is told', () async {
      final s = session(
        Future.value(const []),
        turnsFor: (direction) async => null,
      );
      await s.loaded;

      fix(s, 2900);
      await pumpEventQueue();

      expect(s.turnsTooCoarse, isTrue);
      expect(changed, greaterThan(1));
      fix(s, 2948);
      fix(s, 2992);
      await s.announcer.idle;
      expect(player.played, isEmpty);
    });

    test('a flip of direction finds the turns again', () async {
      final asked = <FollowDirection>[];
      final s = session(
        Future.value(const []),
        turnsFor: (direction) async {
          asked.add(direction);
          return const [];
        },
      );
      await s.loaded;

      fix(s, 1000);
      await pumpEventQueue();
      fix(s, 1010, direction: FollowDirection.reverse);
      await pumpEventQueue();

      expect(asked, [FollowDirection.forward, FollowDirection.reverse]);
    });

    test('a fix the planner does not use does not bring a hint late', () async {
      final s = session(
        Future.value(const []),
        turnsFor: (direction) async => [turn],
      );
      await s.loaded;
      fix(s, 2900);
      await pumpEventQueue();
      fix(s, 2940);

      fix(s, 2948, fixAgeMs: 20000); // too old: not used
      fix(s, 2952);
      await s.announcer.idle;

      expect(player.played, isEmpty);
    });
  });
}
