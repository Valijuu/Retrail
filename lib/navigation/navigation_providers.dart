import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_providers.dart';
import '../domain/best_splits.dart';
import '../domain/navigation_cues.dart';
import '../domain/route_progress.dart';
import '../features/follow/route_follow_providers.dart';
import '../features/settings/settings_providers.dart';
import '../tracking/tracking_providers.dart';
import 'best_ride_loader.dart';
import 'navigation_announcer.dart';
import 'navigation_session.dart';
import 'notification_permission.dart';
import 'platform_navigation_clip_player.dart';

/// What the follow screen shows about the announcements (#166).
class NavigationState {
  const NavigationState({this.comparison, this.offReason, this.endedCount = 0});

  /// The time comparison's state; null while no announcements run or the
  /// direction is not decided yet.
  final TimeComparison? comparison;

  /// Why the time comparison ended, if it did.
  final TimeOffReason? offReason;

  /// How many times the comparison ended; the screen shows its snack bar when
  /// this goes up.
  final int endedCount;
}

/// The player of one language's clips; overridden in tests.
final navigationClipPlayerFactoryProvider =
    Provider<NavigationClipPlayer Function(String language)>(
      (ref) =>
          (language) => PlatformNavigationClipPlayer(language: language),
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
          (originalId, track) async => bestCandidatesOf(
            await ref
                .read(rideRepositoryProvider)
                .routeGroupWithTrackpoints(originalId),
            originalId,
            track,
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
  Object? _lastFix;
  bool _wasPaused = false;
  bool _disposed = false;

  @override
  NavigationState build() {
    ref.onDispose(() {
      _disposed = true;
      _session?.stop();
    });
    ref.listen(routeFollowProvider, (_, next) => _onFollow(next));
    ref.listen(rideTrackingStateProvider, (_, next) {
      final paused = next.asData?.value.isPaused ?? false;
      if (_wasPaused && !paused) _session?.resumed();
      _wasPaused = paused;
    });
    return const NavigationState();
  }

  bool get _enabled =>
      ref
          .read(preferencesRepositoryProvider)
          .navigationAnnouncementsEnabledNow &&
      ref.read(navigationPermittedProvider);

  void _onFollow(RouteFollowState? follow) {
    if (follow == null || !follow.recording || !_enabled) {
      _end();
      return;
    }
    if (_session == null || !identical(_sessionTrack, follow.track)) {
      _end();
      _start(follow);
    }
    final fix = follow.lastFix, progress = follow.progress;
    if (fix == null || progress == null || identical(fix, _lastFix)) return;
    _lastFix = fix;
    final recorder = ref.read(rideTrackingStateProvider).asData?.value;
    final nowNanos = ref.read(followNowNanosProvider)();
    _session!.onFix(
      progress: progress,
      direction: follow.direction,
      atMs: (recorder?.elapsedSeconds ?? 0) * 1000,
      fixAgeMs: (nowNanos - fix.elapsedRealtimeNanos) ~/ 1000000,
      accuracyM: fix.accuracy,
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
      onChanged: _publish,
      trace: _trace,
    );
    _trace(
      'session start: ${language.toUpperCase()}, '
      '${track.lengthM.round()} m${track.isLoop ? ' loop' : ''}, '
      '${compare ? 'with' : 'without'} best-ride read',
    );
  }

  /// Debug builds only: the ride's cues and states in the log.
  static void _trace(String message) {
    if (kDebugMode) debugPrint('navigation: $message');
  }

  void _publish() {
    final session = _session;
    if (session == null || _disposed) return;
    final reason = session.timeOffReason;
    final endedNow = reason != null && state.offReason == null;
    state = NavigationState(
      comparison: session.timeComparison,
      offReason: reason,
      endedCount: state.endedCount + (endedNow ? 1 : 0),
    );
  }

  void _end() {
    if (_session != null) _trace('session end');
    _session?.stop();
    _session = null;
    _sessionTrack = null;
    _lastFix = null;
    if (!_disposed && state.comparison != null) {
      state = NavigationState(endedCount: state.endedCount);
    }
  }
}

final navigationControllerProvider =
    NotifierProvider<NavigationController, NavigationState>(
      NavigationController.new,
    );
