import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/navigation/navigation_announcer.dart';

/// A player whose clips finish when the test says so.
class _FakePlayer implements NavigationClipPlayer {
  final played = <String>[];
  final failing = <String>{};
  final _gates = <Completer<void>>[];
  int stops = 0;
  int disposes = 0;
  int prepares = 0;
  bool holdClips = false;
  bool failPrepare = false;

  /// The first clip never completes, as a hung native player does.
  bool hangFirstClip = false;

  @override
  Future<void> play(String clip) async {
    if (failing.contains(clip)) throw StateError('no clip $clip');
    played.add(clip);
    if (hangFirstClip && played.length == 1) {
      await Completer<void>().future;
    }
    if (!holdClips) return;
    final gate = Completer<void>();
    _gates.add(gate);
    await gate.future;
  }

  /// Lets the clip being played finish.
  void finishClip() => _gates.removeAt(0).complete();

  @override
  Future<void> stop() async {
    stops++;
    for (final gate in _gates) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  Future<void> prepare() async {
    prepares++;
    if (failPrepare) throw StateError('no prepare');
  }

  @override
  Future<void> dispose() async => disposes++;
}

NavigationCue _turn(String clip) =>
    NavigationCue(NavigationCueKind.turn, [clip]);
NavigationCue _distance(String clip) =>
    NavigationCue(NavigationCueKind.distance, [clip]);
NavigationCue _time(String clip) =>
    NavigationCue(NavigationCueKind.time, [clip]);
NavigationCue _route(String clip) =>
    NavigationCue(NavigationCueKind.route, [clip]);

void main() {
  late _FakePlayer player;
  late int nowMs;
  late List<String> log;
  late List<String> trace;
  late NavigationAnnouncer announcer;

  setUp(() {
    player = _FakePlayer();
    nowMs = 0;
    log = [];
    trace = [];
    announcer = NavigationAnnouncer(
      player: player,
      nowMs: () => nowMs,
      log: log.add,
      trace: trace.add,
    );
  });

  test('a cue plays its clips one after the other', () async {
    announcer.enqueue(
      const NavigationCue(NavigationCueKind.distance, ['finish', 'behind_10']),
    );
    await announcer.idle;

    expect(player.played, ['finish', 'behind_10']);
  });

  test('a distance cue plays before a time cue that waited with it', () async {
    player.holdClips = true;
    announcer.enqueue(_route('route_back'));
    announcer.enqueue(_time('behind_10'));
    announcer.enqueue(_distance('remaining_500'));
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['route_back', 'remaining_500', 'behind_10']);
  });

  test('a cue that waited more than 10 s is dropped', () async {
    player.holdClips = true;
    announcer.enqueue(_distance('remaining_500'));
    announcer.enqueue(_time('behind_10'));
    nowMs = 10001;
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['remaining_500']);
  });

  test('a cue that waited exactly 10 s still plays', () async {
    player.holdClips = true;
    announcer.enqueue(_distance('remaining_500'));
    announcer.enqueue(_time('behind_10'));
    nowMs = 10000;
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['remaining_500', 'behind_10']);
  });

  test(
    'a turn hint goes before distance, time and route cues (#193)',
    () async {
      player.holdClips = true;
      announcer.enqueue(_distance('remaining_500'));
      announcer.enqueue(_time('behind_10'));
      announcer.enqueue(_route('route_back'));
      announcer.enqueue(_turn('turn_right_50'));
      player.finishClip();
      await Future<void>.delayed(Duration.zero);
      player.finishClip();
      await Future<void>.delayed(Duration.zero);
      player.finishClip();
      await Future<void>.delayed(Duration.zero);
      player.finishClip();
      await announcer.idle;

      expect(player.played, [
        'remaining_500',
        'turn_right_50',
        'behind_10',
        'route_back',
      ]);
    },
  );

  test(
    'a turn hint that waited more than 3 s is dropped, other cues stay',
    () async {
      player.holdClips = true;
      announcer.enqueue(_distance('remaining_500'));
      announcer.enqueue(_turn('turn_right_50'));
      announcer.enqueue(_time('behind_10'));
      nowMs = 3001;
      player.finishClip();
      await Future<void>.delayed(Duration.zero);
      player.finishClip();
      await announcer.idle;

      expect(player.played, ['remaining_500', 'behind_10']);
    },
  );

  test('a turn hint that waited exactly 3 s still plays', () async {
    player.holdClips = true;
    announcer.enqueue(_distance('remaining_500'));
    announcer.enqueue(_turn('turn_right_now'));
    nowMs = 3000;
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['remaining_500', 'turn_right_now']);
  });

  test('a newer cue of the same kind replaces the one still waiting', () async {
    player.holdClips = true;
    announcer.enqueue(_distance('remaining_500'));
    announcer.enqueue(_time('behind_10'));
    announcer.enqueue(_time('behind_20'));
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['remaining_500', 'behind_20']);
  });

  test('a clip already playing is not replaced by a newer one', () async {
    player.holdClips = true;
    announcer.enqueue(_time('behind_10'));
    await Future<void>.delayed(Duration.zero);
    announcer.enqueue(_time('behind_20'));
    player.finishClip();
    await Future<void>.delayed(Duration.zero);
    player.finishClip();
    await announcer.idle;

    expect(player.played, ['behind_10', 'behind_20']);
  });

  test('a missing clip ends its cue silently and is logged', () async {
    player.failing.add('finish');
    announcer.enqueue(
      const NavigationCue(NavigationCueKind.distance, ['finish', 'behind_10']),
    );
    announcer.enqueue(_time('level'));
    await announcer.idle;

    expect(player.played, ['level']);
    expect(log, hasLength(1));
    expect(log.single, contains('finish'));
  });

  test(
    'stop empties the queue, stops the player and ignores later cues',
    () async {
      player.holdClips = true;
      announcer.enqueue(_distance('remaining_500'));
      announcer.enqueue(_time('behind_10'));
      await Future<void>.delayed(Duration.zero);
      await announcer.stop();
      announcer.enqueue(_time('behind_20'));
      await announcer.idle;

      expect(player.stops, 1);
      expect(player.played, ['remaining_500']);
    },
  );

  test('the trace says what was queued, dropped and played', () async {
    player.holdClips = true;
    announcer.enqueue(_distance('remaining_500'));
    announcer.enqueue(_time('behind_10'));
    nowMs = 10001;
    player.finishClip();
    await announcer.idle;

    expect(trace, [
      'queued distance remaining_500',
      'playing remaining_500',
      'queued time behind_10',
      'dropped stale behind_10',
    ]);
  });

  test('clear drops what waits and the rest of the cue being spoken', () async {
    player.holdClips = true;
    announcer.enqueue(
      const NavigationCue(NavigationCueKind.distance, ['finish', 'behind_10']),
    );
    announcer.enqueue(_time('ahead_5'));
    await Future<void>.delayed(Duration.zero);

    await announcer.clear();
    await announcer.idle;

    expect(player.played, ['finish']);
    expect(player.stops, 1);
  });

  test('after clear, new cues still play', () async {
    await announcer.clear();
    announcer.enqueue(_distance('remaining_50'));
    await announcer.idle;

    expect(player.played, ['remaining_50']);
  });

  test('stop releases the player once', () async {
    announcer.enqueue(_distance('remaining_50'));
    await announcer.stop();

    expect(player.disposes, 1);
  });

  test(
    'a player that cannot prepare is logged and the cues still play',
    () async {
      player.failPrepare = true;
      await announcer.prepare();
      announcer.enqueue(_distance('remaining_50'));
      await announcer.idle;

      expect(log, contains('prepare failed: Bad state: no prepare'));
      expect(player.played, ['remaining_50']);
    },
  );

  test('a clip that never completes does not block the cues after it', () {
    fakeAsync((async) {
      player.hangFirstClip = true;
      announcer.enqueue(_distance('remaining_500'));
      async.flushMicrotasks();
      announcer.enqueue(_time('behind_10'));
      async.elapse(navigationClipPlayMaxLength + const Duration(seconds: 1));

      expect(player.played, ['remaining_500', 'behind_10']);
      expect(log.single, contains('remaining_500'));
    });
  });

  test('stop ends although a clip never completes', () {
    fakeAsync((async) {
      player.hangFirstClip = true;
      announcer.enqueue(_distance('remaining_500'));
      async.flushMicrotasks();
      var stopped = false;
      announcer.stop().then((_) => stopped = true);
      async.elapse(navigationClipPlayMaxLength + const Duration(seconds: 1));

      expect(stopped, isTrue);
    });
  });

  group('the finish sentence on stop (#210)', () {
    /// Real clip lengths (de, ms) plus about 300 ms to start each clip.
    const lengthsMs = {'finish': 2268, 'behind_more': 3948, 'time_off': 2724};

    test('stop right after the finish starts lets all three clips play', () {
      fakeAsync((async) {
        final timed = _TimedPlayer(lengthsMs);
        final a = NavigationAnnouncer(player: timed, nowMs: () => 0);
        a.enqueue(
          const NavigationCue(NavigationCueKind.distance, [
            'finish',
            'behind_more',
            'time_off',
          ]),
        );
        async.flushMicrotasks();
        a.stop();
        async.elapse(const Duration(seconds: 20));

        expect(timed.completed, ['finish', 'behind_more', 'time_off']);
      });
    });

    test('the grace is about 4 s per clip, counted from the finish start', () {
      expect(navigationFinishGraceFor(1), const Duration(seconds: 4));
      expect(navigationFinishGraceFor(3), const Duration(seconds: 12));
      expect(navigationFinishGraceFor(5), const Duration(seconds: 15));
    });

    test('a queued finish dropped as stale does not hold the stop', () {
      fakeAsync((async) {
        var now = 0;
        final timed = _TimedPlayer({'remaining_50': 3000});
        final a = NavigationAnnouncer(player: timed, nowMs: () => now);
        a.enqueue(_distance('remaining_50'));
        a.enqueue(
          const NavigationCue(NavigationCueKind.distance, ['finish', 'level']),
        );
        async.flushMicrotasks();
        now = 20000;
        var stopped = false;
        a.stop().then((_) => stopped = true);
        async.elapse(const Duration(seconds: 3, milliseconds: 100));

        expect(stopped, isTrue);
        expect(timed.completed, ['remaining_50']);
      });
    });

    test(
      'a clear while the stop waits for the finish to start ends the wait',
      () {
        fakeAsync((async) {
          final timed = _TimedPlayer({'remaining_50': 3000});
          final a = NavigationAnnouncer(player: timed, nowMs: () => 0);
          a.enqueue(_distance('remaining_50'));
          a.enqueue(
            const NavigationCue(NavigationCueKind.distance, [
              'finish',
              'level',
            ]),
          );
          async.flushMicrotasks();
          var stopped = false;
          a.stop().then((_) => stopped = true);
          async.flushMicrotasks();
          a.clear();
          async.elapse(const Duration(milliseconds: 100));

          expect(stopped, isTrue);
          expect(timed.completed, isEmpty);
        });
      },
    );

    test('a queue that runs dry without the finish ends the wait', () {
      fakeAsync((async) {
        final timed = _TimedPlayer({'remaining_50': 3000});
        final a = NavigationAnnouncer(player: timed, nowMs: () => 0);
        a.enqueue(_distance('remaining_50'));
        a.enqueue(
          const NavigationCue(NavigationCueKind.distance, ['finish', 'level']),
        );
        async.flushMicrotasks();
        var stopped = false;
        a.stop().then((_) => stopped = true);
        async.flushMicrotasks();
        // The finish leaves the queue without a clear; the clip playing ends.
        a.dropWaiting(NavigationCueKind.distance);
        async.elapse(const Duration(milliseconds: 3100));

        expect(stopped, isTrue);
        expect(timed.completed, ['remaining_50']);
      });
    });

    test('a finish that hangs is cut after its grace', () {
      fakeAsync((async) {
        final timed = _TimedPlayer({'finish': 60000, 'time_off': 2724});
        final a = NavigationAnnouncer(player: timed, nowMs: () => 0);
        a.enqueue(
          const NavigationCue(NavigationCueKind.distance, [
            'finish',
            'time_off',
          ]),
        );
        async.flushMicrotasks();
        var stopped = false;
        a.stop().then((_) => stopped = true);
        async.elapse(const Duration(seconds: 8, milliseconds: 100));

        expect(stopped, isTrue);
        expect(timed.completed, isEmpty);
      });
    });
  });
}

/// A player whose clips run for their real length on the fake clock.
class _TimedPlayer implements NavigationClipPlayer {
  _TimedPlayer(this.lengthsMs);

  final Map<String, int> lengthsMs;
  final completed = <String>[];
  Completer<void>? _cut;

  @override
  Future<void> play(String clip) async {
    final cut = _cut = Completer<void>();
    final ended = Future<void>.delayed(
      Duration(milliseconds: lengthsMs[clip] ?? 2000),
    ).then((_) => true);
    final done = await Future.any([ended, cut.future.then((_) => false)]);
    if (done) completed.add(clip);
  }

  @override
  Future<void> stop() async {
    final cut = _cut;
    if (cut != null && !cut.isCompleted) cut.complete();
  }

  @override
  Future<void> prepare() async {}

  @override
  Future<void> dispose() async {}
}
