import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/ride_with_trackpoints.dart';
import '../data/repositories/data_providers.dart';
import '../domain/best_splits.dart';
import '../domain/distance_calculator.dart';
import '../domain/follow_direction.dart';
import '../domain/heading.dart' show LatLng;
import '../domain/navigation_cues.dart';
import '../domain/route_progress.dart';
import '../domain/turn_hints.dart';
import '../features/follow/route_follow_providers.dart';
import '../features/settings/settings_providers.dart';
import '../tracking/tracking_providers.dart';
import 'best_ride_loader.dart';
import 'navigation_announcer.dart';
import 'navigation_session.dart';
import 'notification_permission.dart';
import 'platform_navigation_clip_player.dart';
import 'ringer_mode.dart';

/// What the follow screen shows about the announcements (#166).
class NavigationState {
  const NavigationState({
    this.comparison,
    this.offReason,
    this.endedCount = 0,
    this.turnsTooCoarse = false,
    this.ringerMuted = false,
    this.notificationsRefused = false,
  });

  /// The time comparison's state; null while no announcements run or the
  /// direction is not decided yet.
  final TimeComparison? comparison;

  /// Why the time comparison ended, if it did.
  final TimeOffReason? offReason;

  /// How many times the comparison ended; the screen shows its snack bar when
  /// this goes up.
  final int endedCount;

  /// The route has more than 50 m between points: no turn hints (#193).
  final bool turnsTooCoarse;

  /// Announcements run, but Android's ringer is not normal, so every clip is
  /// skipped (#214).
  final bool ringerMuted;

  /// A recorded follow with the switch on gets no announcements because the
  /// notification permission is refused (#214).
  final bool notificationsRefused;
}

/// How often the ringer is read while announcements run.
const int navigationRingerCheckMs = 5000;

/// Whether the ringer lets the clips speak; overridden in tests.
final navigationRingerNormalProvider = Provider<Future<bool> Function()>(
  (ref) => isRingerNormal,
);

/// The player of one language's clips; overridden in tests.
final navigationClipPlayerFactoryProvider =
    Provider<NavigationClipPlayer Function(String language)>(
      (ref) =>
          (language) => PlatformNavigationClipPlayer(
            language: language,
            turnHints: ref
                .read(preferencesRepositoryProvider)
                .navigationTurnHintsEnabledNow,
          ),
    );

/// The clock a cue's age is measured on; overridden in tests.
final navigationNowMsProvider = Provider<int Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsedMilliseconds;
});

/// Reads the rides a best ride is chosen from; overridden in tests.
final navigationCandidatesProvider =
    Provider<
      Future<List<BestCandidate>> Function(int originalId, RouteTrack track)
    >(
      (ref) =>
          (originalId, track) async => candidatesOffIsolate(
            await ref
                .read(rideRepositoryProvider)
                .routeGroupWithTrackpoints(originalId),
            originalId,
            track,
          ),
    );

/// [bestCandidatesOf] off the UI isolate: projecting every trackpoint of every
/// ride is heavy on a big group, and the first fixes must not wait. Top-level,
/// so the closure sent to the isolate holds only these values (a closure
/// nested in a provider would carry its `ref`, which cannot be sent).
Future<List<BestCandidate>> candidatesOffIsolate(
  List<RideWithTrackpoints> group,
  int originalId,
  RouteTrack track,
) => Isolate.run(() => bestCandidatesOf(group, originalId, track));

/// The turns of [points] ridden in [direction], off the UI isolate: a long
/// route is thousands of points. Top-level for the same reason as
/// [candidatesOffIsolate]. Null when the route is too coarse.
Future<List<Turn>?> turnsOffIsolate(
  List<LatLng> points,
  FollowDirection direction,
) => Isolate.run(
  () => turnsOf(
    direction == FollowDirection.reverse ? points.reversed.toList() : points,
  ),
);

/// Whether the platform allows the announcements to run (Android: the
/// notification permission, which keeps the recording service alive). True
/// until the permission has been read.
final navigationPermittedProvider = Provider<bool>(
  (ref) => ref.watch(notificationPermissionProvider).asData?.value ?? true,
);

/// Runs the announcements of a recorded follow: starts a session when one
/// begins, feeds it the fixes and ends it with the follow.
class NavigationController extends Notifier<NavigationState> {
  NavigationSession? _session;
  RouteTrack? _sessionTrack;

  /// The rider switched the best-ride comparison off: no chip says so.
  bool _comparisonSwitchedOff = false;
  Object? _lastFix;
  bool _wasPaused = false;

  /// The ride clock at a fix, from the fix's own capture time: the recorder's
  /// elapsed seconds only tick once a second (a throttled timer with the
  /// screen off ticks less), so two fixes could share one time and read as
  /// a jump. [_originNanos] lines the fix clock up with the recorder's at the
  /// session's first fix; [_pausedNanos] takes the pauses out.
  int? _originNanos;
  int _pausedNanos = 0;
  int? _pausedSinceNanos;
  bool _disposed = false;

  /// The ringer as last read, and when (the follow clock, nanoseconds).
  bool _ringerMuted = false;
  int? _ringerReadNanos;

  @override
  NavigationState build() {
    ref.onDispose(() {
      _disposed = true;
      _session?.stop();
    });
    ref.listen(routeFollowProvider, (_, next) => _onFollow(next));
    ref.listen(rideTrackingStateProvider, (_, next) {
      final tracking = next.asData?.value.isTracking ?? false;
      if (!tracking) {
        // Recording stopped: the follow may stay for the summary, the
        // announcements end now (a finish not yet spoken still is); the ride's
        // pause bookkeeping goes with it.
        _session?.finishOnStop();
        _end();
        _wasPaused = false;
        _pausedSinceNanos = null;
        return;
      }
      final paused = next.asData?.value.isPaused ?? false;
      final now = ref.read(followNowNanosProvider)();
      if (!_wasPaused && paused) {
        _pausedSinceNanos = now;
        _session?.paused();
      }
      if (_wasPaused && !paused) {
        final since = _pausedSinceNanos;
        if (since != null) _pausedNanos += now - since;
        _pausedSinceNanos = null;
        _session?.resumed();
      }
      _wasPaused = paused;
    });
    return const NavigationState();
  }

  bool get _switchedOn =>
      ref.read(preferencesRepositoryProvider).navigationAnnouncementsEnabledNow;

  void _onFollow(RouteFollowState? follow) {
    final tracking =
        ref.read(rideTrackingStateProvider).asData?.value.isTracking ?? false;
    final recorded = follow != null && follow.recording && tracking;
    final refused =
        recorded && _switchedOn && !ref.read(navigationPermittedProvider);
    if (!recorded || !_switchedOn || refused) {
      _end(notificationsRefused: refused);
      return;
    }
    if (_session == null || !identical(_sessionTrack, follow.track)) {
      _end();
      _start(follow);
    }
    _readRinger();
    final fix = follow.lastFix, progress = follow.progress;
    if (fix == null || progress == null || identical(fix, _lastFix)) return;
    // Paused: nothing is announced; resuming makes the next fix a jump.
    if (_wasPaused) return;
    _lastFix = fix;
    final recorder = ref.read(rideTrackingStateProvider).asData?.value;
    final nowNanos = ref.read(followNowNanosProvider)();
    var origin = _originNanos;
    if (origin == null) {
      // The recorder's elapsed time already leaves out earlier pauses.
      origin = _originNanos =
          fix.elapsedRealtimeNanos -
          (recorder?.elapsedSeconds ?? 0) * _nanosPerSecond;
      _pausedNanos = 0;
    }
    _session!.onFix(
      progress: progress,
      direction: follow.direction,
      atMs: (fix.elapsedRealtimeNanos - origin - _pausedNanos) ~/ _nanosPerMs,
      fixAgeMs: (nowNanos - fix.elapsedRealtimeNanos) ~/ 1000000,
      accuracyM: fix.accuracy,
      speedMps: fix.speed,
      fromStartM: follow.track.isLoop
          ? _distance.distanceBetween(
              fix.latitude,
              fix.longitude,
              follow.track.points.first.lat,
              follow.track.points.first.lng,
            )
          : null,
    );
  }

  void _start(RouteFollowState follow) {
    final track = follow.track;
    final language = ref.read(effectiveLocaleProvider).languageCode == 'de'
        ? 'de'
        : 'en';
    final prefs = ref.read(preferencesRepositoryProvider);
    final originalId = follow.sourceRideId;
    final compare = prefs.navigationBestTimeEnabledNow && originalId != null;
    _comparisonSwitchedOff = !prefs.navigationBestTimeEnabledNow;
    _sessionTrack = track;
    _session = NavigationSession(
      routeLengthM: track.lengthM,
      isLoop: track.isLoop,
      announcer: NavigationAnnouncer(
        player: ref.read(navigationClipPlayerFactoryProvider)(language),
        nowMs: ref.read(navigationNowMsProvider),
        log: (message) => debugPrint('navigation: $message'),
        trace: _trace,
      ),
      candidates: compare
          ? ref.read(navigationCandidatesProvider)(originalId, track)
          : Future.value(const []),
      turnsFor: prefs.navigationTurnHintsEnabledNow
          ? (direction) => turnsOffIsolate(track.points, direction)
          : null,
      onChanged: _publish,
      trace: _trace,
    );
    _trace(
      'session start: ${language.toUpperCase()}, '
      '${track.lengthM.round()} m${track.isLoop ? ' loop' : ''}, '
      '${compare ? 'with' : 'without'} best-ride read',
    );
  }

  /// The ride's cues and states in the app log, in release builds too (#213),
  /// so a ride with missing or wrong announcements can be read back. It holds
  /// route metres and times only, never a position.
  static void _trace(String message) => debugPrint('navigation: $message');

  /// Reads the ringer at most every [navigationRingerCheckMs] while a session
  /// runs, so the screen can say why nothing is spoken (#214).
  void _readRinger() {
    final now = ref.read(followNowNanosProvider)();
    final last = _ringerReadNanos;
    if (last != null && now - last < navigationRingerCheckMs * _nanosPerMs) {
      return;
    }
    _ringerReadNanos = now;
    final session = _session;
    ref.read(navigationRingerNormalProvider)().then((normal) {
      if (_disposed || !identical(session, _session)) return;
      if (_ringerMuted == !normal) return;
      _ringerMuted = !normal;
      _trace('ringer ${normal ? 'normal' : 'not normal: clips are skipped'}');
      _publish();
    }, onError: (Object _) {});
  }

  void _publish() {
    final session = _session;
    if (session == null || _disposed) return;
    final reason = session.timeOffReason;
    final endedNow = reason != null && state.offReason == null;
    state = NavigationState(
      comparison: _comparisonSwitchedOff ? null : session.timeComparison,
      offReason: reason,
      endedCount: state.endedCount + (endedNow ? 1 : 0),
      turnsTooCoarse: session.turnsTooCoarse,
      ringerMuted: _ringerMuted,
    );
  }

  /// Ends a session, if one runs; [notificationsRefused] says that a recorded
  /// follow gets none because notifications are refused (#214).
  void _end({bool notificationsRefused = false}) {
    if (_session != null) _trace('session end');
    _session?.stop();
    _session = null;
    _sessionTrack = null;
    _lastFix = null;
    _originNanos = null;
    _pausedNanos = 0;
    // A ride still paused stays paused: a session started now must see it.
    if (_pausedSinceNanos != null) {
      _pausedSinceNanos = ref.read(followNowNanosProvider)();
    }
    _ringerMuted = false;
    _ringerReadNanos = null;
    final shown = state;
    if (!_disposed &&
        (shown.comparison != null ||
            shown.turnsTooCoarse ||
            shown.ringerMuted ||
            shown.notificationsRefused != notificationsRefused)) {
      state = NavigationState(
        endedCount: state.endedCount,
        notificationsRefused: notificationsRefused,
      );
    }
  }
}

const int _nanosPerSecond = 1000000000;
const _distance = HaversineDistanceCalculator();
const int _nanosPerMs = 1000000;

final navigationControllerProvider =
    NotifierProvider<NavigationController, NavigationState>(
      NavigationController.new,
    );
