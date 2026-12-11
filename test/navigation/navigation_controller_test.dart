import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/preferences_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/domain/route_group.dart';
import 'package:retrail/domain/route_progress.dart';
import 'package:retrail/features/follow/route_follow_providers.dart';
import 'package:retrail/features/settings/settings_providers.dart';
import 'package:retrail/navigation/navigation_announcer.dart';
import 'package:retrail/navigation/navigation_providers.dart';
import 'package:retrail/tracking/location_fix.dart';
import 'package:retrail/tracking/ride_tracking_state.dart';
import 'package:retrail/tracking/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player implements NavigationClipPlayer {
  _Player(this.language);
  final String language;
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

/// A follow whose state the test sets directly.
class _Follow extends RouteFollowNotifier {
  @override
  RouteFollowState? build() => null;

  void set(RouteFollowState? next) => state = next;
}

const double _mPerDeg = 111194.9;
LatLng _north(double m) => (lat: 48 + m / _mPerDeg, lng: 11);

final _track = RouteTrack([_north(0), _north(6000)]);

RouteProgress _at(double along) => RouteProgress(
  alongM: along,
  remainingM: 6000 - along,
  offsetM: 2,
  isOffRoute: false,
  isFinished: false,
  hasJoined: true,
);

var _fixes = 0;

/// A fresh fix object each call (the controller tells fixes apart by identity).
LocationFix _fix([int atMs = 0]) => LocationFix(
  latitude: 48,
  longitude: 11,
  accuracy: 5 + (_fixes++ % 10) / 100,
  hasSpeed: false,
  speed: 0,
  elapsedRealtimeNanos: atMs * 1000000,
);

void main() {
  late ProviderContainer c;
  late StreamController<RideTrackingState> recorder;
  late PreferencesRepository prefs;
  late List<_Player> players;
  late List<int> candidateReads;
  var elapsed = 0;
  var fixAtMs = 0;
  ActivityType? activity;

  Future<void> build({
    bool announcements = true,
    bool bestTime = true,
    String language = 'en',
    bool permitted = true,
    List<BestCandidate> candidates = const [],
  }) async {
    SharedPreferences.setMockInitialValues({
      'navigation_announcements_enabled': announcements,
      'navigation_best_time_enabled': bestTime,
    });
    prefs = PreferencesRepository(await SharedPreferences.getInstance());
    recorder = StreamController<RideTrackingState>.broadcast();
    players = [];
    candidateReads = [];
    elapsed = 0;
    fixAtMs = 0;
    activity = null;
    c = ProviderContainer(
      overrides: [
        preferencesRepositoryProvider.overrideWithValue(prefs),
        routeFollowProvider.overrideWith(_Follow.new),
        rideTrackingStateProvider.overrideWith((ref) => recorder.stream),
        effectiveLocaleProvider.overrideWithValue(Locale(language)),
        followNowNanosProvider.overrideWithValue(() => fixAtMs * 1000000),
        navigationNowMsProvider.overrideWithValue(() => 0),
        navigationPermittedProvider.overrideWithValue(permitted),
        navigationClipPlayerFactoryProvider.overrideWithValue((lang) {
          final p = _Player(lang);
          players.add(p);
          return p;
        }),
        navigationCandidatesProvider.overrideWithValue((id, track) async {
          candidateReads.add(id);
          return candidates;
        }),
      ],
    );
    c.listen(routeFollowProvider, (_, _) {});
    c.listen(navigationControllerProvider, (_, _) {});
  }

  tearDown(() async {
    c.dispose();
    await recorder.close();
  });

  _Follow follow() => c.read(routeFollowProvider.notifier) as _Follow;

  RouteFollowState state(
    double along, {
    bool recording = true,
    int? sourceRideId = 7,
    LocationFix? fix,
  }) => RouteFollowState(
    track: _track,
    recording: recording,
    sourceRideId: sourceRideId,
    direction: FollowDirection.forward,
    progress: _at(along),
    lastFix: fix ?? _fix(fixAtMs),
  );

  Future<void> settle() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  /// One fix [secs] after the last: the recorder's clock moves, then the follow.
  /// The fix is captured at [fixAtMs] (the phone's clock), [secs] later.
  Future<void> feed(
    double along, {
    int secs = 5,
    int? fixMs,
    bool recording = true,
    int? sourceRideId = 7,
  }) async {
    elapsed += secs;
    fixAtMs += fixMs ?? secs * 1000;
    recorder.add(
      RideTrackingState(
        isTracking: true,
        elapsedSeconds: elapsed,
        activityType: activity,
      ),
    );
    await settle();
    follow().set(
      state(along, recording: recording, sourceRideId: sourceRideId),
    );
    await settle();
  }

  test('a recorded follow with the switch on speaks its marks', () async {
    await build();

    await feed(900);
    await feed(950);
    await feed(1000);

    expect(players.single.played, ['remaining_5000']);
  });

  test('two fixes within one tick of the ride clock: the mark is still '
      'spoken (the time comes from the fix, not the 1 s clock)', () async {
    await build();

    await feed(985, secs: 1);
    await feed(995, secs: 1, fixMs: 400);
    await feed(1002, secs: 0, fixMs: 600);

    expect(players.single.played, ['remaining_5000']);
  });

  group('the best ride comes from the follow\'s own activity (#212)', () {
    final skated = BestCandidate(
      ride: const RouteGroupRide(rideId: 7, timestampMs: 0, durationMs: 600000),
      isOriginal: true,
      samples: [
        for (var m = 0.0; m <= 6000; m += 500)
          (alongM: m, atMs: (m * 100).round()),
      ],
      activity: ActivityType.skateboard,
    );

    test(
      'a longboard follow of a skated route has no time comparison',
      () async {
        await build(candidates: [skated]);
        activity = ActivityType.longboard;

        await feed(900);
        await feed(950);

        expect(
          c.read(navigationControllerProvider).comparison,
          TimeComparison.unavailable,
        );
        expect(c.read(navigationControllerProvider).otherActivityOnly, isTrue);
      },
    );

    test('a skateboard follow of it compares', () async {
      await build(candidates: [skated]);
      activity = ActivityType.skateboard;

      await feed(900);
      await feed(950);

      expect(
        c.read(navigationControllerProvider).comparison,
        TimeComparison.running,
      );
    });
  });

  test('the switch off — no session, no player', () async {
    await build(announcements: false);

    await feed(950);
    await feed(1000);

    expect(players, isEmpty);
  });

  test('just follow (no recording) — nothing', () async {
    await build();

    await feed(950, recording: false);
    await feed(1000, recording: false);

    expect(players, isEmpty);
  });

  test('the platform does not allow it — nothing', () async {
    await build(permitted: false);

    await feed(950);
    await feed(1000);

    expect(players, isEmpty);
  });

  test('notifications refused with the switch on — the screen is told '
      '(#214)', () async {
    await build(permitted: false);

    await feed(950);

    expect(c.read(navigationControllerProvider).notificationsRefused, isTrue);
  });

  test('notifications refused but the switch off — nothing to tell', () async {
    await build(permitted: false, announcements: false);

    await feed(950);

    expect(c.read(navigationControllerProvider).notificationsRefused, isFalse);
  });

  test('the clips are in the app language, German here', () async {
    await build(language: 'de');

    await feed(950);

    expect(players.single.language, 'de');
  });

  test('an unknown language falls back to English', () async {
    await build(language: 'fr');

    await feed(950);

    expect(players.single.language, 'en');
  });

  test('the rides of the original are read once per follow', () async {
    await build();

    await feed(950);
    await feed(1000);

    expect(candidateReads, [7]);
  });

  test('the best-ride switch off — the rides are not read', () async {
    await build(bestTime: false);

    await feed(900);
    await feed(950);

    expect(candidateReads, isEmpty);
    // The rider chose this: no chip says "distance only".
    expect(c.read(navigationControllerProvider).comparison, isNull);
  });

  test('a follow without an original — no comparison', () async {
    await build();

    await feed(900, sourceRideId: null);
    await feed(950, sourceRideId: null);

    expect(candidateReads, isEmpty);
    expect(
      c.read(navigationControllerProvider).comparison,
      TimeComparison.unavailable,
    );
  });

  test('ending the follow cuts the player', () async {
    await build();
    await feed(950);

    follow().set(null);
    await settle();

    expect(players.single.stops, 1);
    expect(c.read(navigationControllerProvider).comparison, isNull);
  });

  test('the same fix twice is fed once', () async {
    await build();
    final fix = _fix();
    await feed(900);

    follow().set(state(950, fix: fix));
    await settle();
    follow().set(state(1000, fix: fix));
    await settle();

    expect(players.single.played, isEmpty);
  });

  test(
    'a ride paused and resumed — the mark reached meanwhile is silent',
    () async {
      await build();
      await feed(900);
      await feed(950);
      recorder.add(
        RideTrackingState(
          isTracking: true,
          isPaused: true,
          elapsedSeconds: elapsed,
        ),
      );
      await settle();
      recorder.add(
        RideTrackingState(isTracking: true, elapsedSeconds: elapsed),
      );
      await settle();

      // A plausible step (20 m/s) over the 1000 m mark: only the resume
      // makes it a jump, so the mark stays silent.
      await feed(1050, secs: 5);

      expect(players.single.played, isEmpty);
    },
  );

  test('without a best ride there is nothing to end', () async {
    await build();

    await feed(2800);
    await feed(2900);
    await feed(3400);
    final s = c.read(navigationControllerProvider);

    expect(s.comparison, TimeComparison.unavailable);
    expect(s.endedCount, 0);
  });

  test('fixes while paused are not announced', () async {
    await build();
    await feed(900);
    await feed(950);
    recorder.add(
      RideTrackingState(
        isTracking: true,
        isPaused: true,
        elapsedSeconds: elapsed,
      ),
    );
    await settle();
    follow().set(state(1000, fix: _fix(fixAtMs += 5000)));
    await settle();
    follow().set(state(1010, fix: _fix(fixAtMs += 5000)));
    await settle();

    expect(players.single.played, isEmpty);
  });

  test('stopping the recording ends the announcements', () async {
    await build();
    await feed(900);
    recorder.add(const RideTrackingState(isTracking: false));
    await settle();
    follow().set(state(1000, fix: _fix(fixAtMs += 5000)));
    await settle();

    expect(players.single.played, isEmpty);
    expect(players.single.disposes, 1);
  });

  test('a session started while paused: the mark crossed in the pause is '
      'silent after resuming', () async {
    await build(announcements: false);
    await feed(900);
    recorder.add(
      RideTrackingState(
        isTracking: true,
        isPaused: true,
        elapsedSeconds: elapsed,
      ),
    );
    await settle();
    await prefs.setNavigationAnnouncementsEnabled(true);
    follow().set(state(950, fix: _fix(fixAtMs += 5000)));
    await settle();
    follow().set(state(980, fix: _fix(fixAtMs += 5000)));
    await settle();
    recorder.add(RideTrackingState(isTracking: true, elapsedSeconds: elapsed));
    await settle();
    await feed(1040, secs: 5);

    expect(players.single.played, isEmpty);
  });
}
