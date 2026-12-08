import 'dart:async';
import 'dart:math' show max;

import 'package:clock/clock.dart';

import '../data/repositories/ride_repository.dart';
import '../data/repositories/trackpoint_repository.dart';
import '../domain/activity_type.dart';
import '../domain/distance_calculator.dart';
import '../domain/fallback_speed.dart';
import '../domain/max_speed.dart';
import 'gps_fix_filter.dart';
import 'location_fix.dart';
import 'ride_tracking_state.dart';
import 'live_lifts.dart';
import 'route_recorder.dart';

/// Holds all live ride-recording state and the GPS recording pipeline.
///
/// A process-lifetime singleton (not tied to the UI) so recording keeps running
/// when the screen is locked or the user navigates away while the platform
/// location source keeps feeding fixes into [onLocationReceived].
///
/// Pure Dart — no Flutter imports, and no Drift: persistence goes through the
/// repositories' intent-revealing methods ([RideRepository.startRide],
/// [TrackpointRepository.addTrackpoint]), never their companion types. The
/// route itself is built by [RouteRecorder] (the GPS filter maths lives in
/// [GpsFixFilter]); this class owns the ride lifecycle around it. Ported from
/// the original Kotlin `RideTracker`.
class RideTracker {
  RideTracker(
    this._rideRepository,
    this._trackpointRepository,
    this._calc, {
    int Function()? nowMs,
    int Function()? nowNanos,
  }) : _route = RouteRecorder(_calc) {
    this.nowMs = nowMs ?? _defaultNowMs;
    this.nowNanos = nowNanos ?? _defaultNowNanos;
  }

  final RideRepository _rideRepository;
  final TrackpointRepository _trackpointRepository;
  final DistanceCalculator _calc;

  /// Clock matching [LocationFix.elapsedRealtimeNanos]. Overridable in tests.
  /// Used by the freshness filter and to date a recorded fix back to when it
  /// was taken (see [_persistPoint]).
  late int Function() nowNanos;

  /// Wall-clock "now" in epoch ms for ride/trackpoint timestamps.
  late int Function() nowMs;

  // ─── Live state (mirrors the original MutableStateFlows) ─────────────────
  LocationFix? _location;
  bool _isTracking = false;
  final RouteRecorder _route;
  double? _speedKmh;
  double _maxSpeedKmh = 0.0;
  int _elapsedSeconds = 0;

  /// The live time comes from the clock, not from counting timer ticks: a
  /// throttled timer then loses no time (#141). The finished runs of a ride
  /// (before a pause) and the start of the current run.
  int _elapsedBeforeMs = 0;
  int? _runStartedMs;
  bool _isPaused = false;
  ActivityType? _activityType;
  bool _locationServiceEnabled = true;

  /// Whether the next ski or snowboard ride detects lifts (#196); set from
  /// the settings before a ride starts.
  bool _liftDetection = true;

  /// The lift detection of the ride in progress, or null when it has none
  /// (another activity, or the switch off).
  LiveLifts? _lifts;

  /// The writes of a ride with lift detection, one after the other: a lift
  /// confirmed later marks points back by an update, and that update must not
  /// overtake the insert of a point it marks (#196).
  Future<void> _liftWrites = Future.value();

  int? _activeRideId;
  int? _lastCompletedRideId;

  /// True while [_beginRide]'s DB insert is in flight — a stop/discard can
  /// arrive in that window (instant back → discard) and must not be lost.
  bool _beginInFlight = false;

  /// Counts the ride inserts started, so a failing older one cannot reset a
  /// ride begun after it.
  int _beginAttempt = 0;

  /// Set when [discardRide] runs before the ride id exists (insert still in
  /// flight): [_beginRide] then deletes the row on completion instead of
  /// orphaning it in the history.
  bool _discardPendingRide = false;
  String? _pendingActivityType;
  LocationFix? _lastSpeedLocation;
  Timer? _elapsedTimer;

  final StreamController<RideTrackingState> _states =
      StreamController<RideTrackingState>.broadcast();

  /// Set by [dispose]; guards emissions from async work still in flight.
  bool _disposed = false;

  /// Current immutable snapshot.
  RideTrackingState get state => RideTrackingState(
    location: _location,
    isTracking: _isTracking,
    trackPoints: List.unmodifiable(_route.points),
    distanceMetres: _lifts?.distanceMetres ?? _route.distanceMetres,
    speedKmh: _speedKmh,
    maxSpeedKmh: _maxSpeedKmh,
    elapsedSeconds: _elapsedSeconds,
    isPaused: _isPaused,
    activityType: _activityType,
    locationServiceEnabled: _locationServiceEnabled,
    elevation: _lifts == null ? _route.elevation : _lifts!.elevation,
    onLift: _lifts?.onLift ?? false,
  );

  /// Emits on every state change (for the UI / Riverpod). Broadcast and does NOT
  /// replay — a new subscriber should seed from [state] then append [changes].
  Stream<RideTrackingState> get changes => _states.stream;

  /// The id of the most recently stopped ride (until it is saved or discarded).
  /// Read-only; lets the active-ride screen generate its preview after save.
  int? get lastCompletedRideId => _lastCompletedRideId;

  /// Folds the current snapshot into the running top speed, then publishes it.
  ///
  /// Recomputing here — on every state change — mirrors the original app, where
  /// the map screen ran the same fold in a `LaunchedEffect` on each emission.
  /// Doing it in the tracker instead of the screen is what makes the value
  /// survive a screen teardown/rebuild mid-ride.
  void _emit() {
    // startTracking() leaves the ride-insert in flight; if the tracker is
    // disposed before it lands (app shutdown / provider container torn down
    // mid-ride), that continuation must not publish onto a closed controller.
    if (_disposed) return;
    final lifts = _lifts;
    // With lift detection the top speed comes from the recorded run points,
    // so a lift marked back to its start takes its speed out again (#196).
    _maxSpeedKmh = lifts != null
        ? lifts.maxSpeedKmh
        : nextMaxSpeed(
            current: _maxSpeedKmh,
            speedKmh: _speedKmh,
            isTracking: _isTracking,
            isPaused: _isPaused,
          );
    _states.add(state);
  }

  /// Sets the activity type for the next ride started. Commits [_activityType]
  /// immediately (not only in [startTracking]) so the active-ride map renders
  /// the chosen activity's marker from the first frame — the ride screen builds
  /// before [startTracking] runs, so a late commit shows the previous activity.
  /// Emits too: the ride screen reads the state provider, which only follows
  /// [changes] — without it the map still got the previous ride's activity.
  void setPendingActivityType(String? typeId) {
    _pendingActivityType = typeId;
    _activityType = ActivityType.fromId(typeId);
    _emit();
  }

  /// Whether the next ski or snowboard ride detects lifts (#196).
  void setLiftDetection(bool enabled) => _liftDetection = enabled;

  void startTracking() {
    _isTracking = true;
    _isPaused = false;
    _activityType = ActivityType.fromId(_pendingActivityType);
    _emit();
    _beginInFlight = true;
    unawaited(_beginRide(++_beginAttempt));
  }

  Future<void> _beginRide(int attempt) async {
    final now = nowMs();
    final int rideId;
    try {
      rideId = await _rideRepository.startRide(
        activityTypeId: _pendingActivityType,
        startedAtMs: now,
      );
    } catch (_) {
      // No ride row: nothing could be recorded, so the tracker must not claim
      // to be tracking. The error still surfaces as an unhandled one. A newer
      // ride's state is left alone.
      if (attempt == _beginAttempt) {
        _beginInFlight = false;
        _isTracking = false;
        _isPaused = false;
        _cancelElapsedTimer();
        _emit();
      }
      rethrow;
    }
    _beginInFlight = false;
    // A stop (and possibly discard) arrived while the insert was in flight —
    // don't resurrect the ride. Honour the latched discard, else finalize it
    // as the last completed ride so a later save/discard can still act on it.
    if (!_isTracking) {
      if (_discardPendingRide) {
        _discardPendingRide = false;
        await _rideRepository.deleteById(rideId);
        return;
      }
      _lastCompletedRideId = rideId;
      await _rideRepository.updateEndTime(rideId, nowMs());
      return;
    }
    _activeRideId = rideId;
    _route.clear();
    _lifts = _liftDetection && (_activityType?.isSnow ?? false)
        ? LiveLifts()
        : null;
    _speedKmh = null;
    _resetElapsed();
    // A pause that came while the row was inserted holds (review #141).
    if (!_isPaused) _startElapsedTimer();
    _emit();
  }

  /// Stops the ride. The live state flips **synchronously** — callers (the
  /// discard-on-dispose path, the home screen's isTracking guard) read the
  /// tracker right after calling this; flipping it only after the async
  /// end-time write raced them (a discard no-oped, and a stalled teardown left
  /// the tracker "tracking" forever). Only the DB write stays async.
  void stopTracking() {
    // Idempotent: nothing to do when not tracking and no ride is in flight.
    if (!_isTracking && _activeRideId == null) return;
    final rideId = _activeRideId;
    _bankElapsed();
    _cancelElapsedTimer();
    _activeRideId = null;
    _isTracking = false;
    _isPaused = false;
    // Set before the emit, so a listener of the stop (the follow link,
    // Spec 20) already finds the stopped ride.
    if (rideId != null) _lastCompletedRideId = rideId;
    _emit();
    // rideId can be null when the begin-insert is still in flight (instant
    // back → discard). The isTracking=false flip above makes [_beginRide]
    // finalize/delete the ride on completion instead of resurrecting it.
    if (rideId != null) {
      final endMs = nowMs();
      if (_lifts == null) {
        unawaited(_rideRepository.updateEndTime(rideId, endMs));
      } else {
        // The last insert and mark-back land first, so the clean-up at
        // finalization sees every point and no late mark undoes it (#196).
        unawaited(
          _liftWrites.then((_) => _rideRepository.updateEndTime(rideId, endMs)),
        );
      }
    }
    // The next ride starts without this ride's lift state (#196).
    _lifts = null;
  }

  /// Pauses recording: freezes the timer and stops recording without ending the
  /// ride. No-op when not tracking or already paused.
  void pause() {
    if (!_isTracking || _isPaused) return;
    _isPaused = true;
    _bankElapsed();
    _cancelElapsedTimer();
    _emit();
  }

  /// Resumes a paused ride, breaking the route so the pause gap isn't counted
  /// as one big distance jump. No-op when not tracking or not paused.
  void resume() {
    if (!_isTracking || !_isPaused) return;
    _isPaused = false;
    _route.breakSegment();
    _startElapsedTimer();
    _emit();
  }

  void saveRideDetails(
    String? description,
    String? comment, {
    bool isFavorite = false,
  }) {
    final rideId = _lastCompletedRideId;
    if (rideId == null) return;
    unawaited(() async {
      await _rideRepository.updateRideDetails(rideId, description, comment);
      await _rideRepository.updateFavorite(rideId, isFavorite);
    }());
  }

  /// Stops AND discards the ride that is still active, in one synchronous
  /// step (the back → discard flow). Unlike stop-then-discard it never writes
  /// an endTime and enqueues the row delete immediately — so the doomed ride
  /// cannot flash into home's "last rides" while a deferred teardown runs.
  /// Fully resets the live state; safe to call when nothing is active.
  void discardActiveRide() {
    final rideId = _activeRideId;
    _cancelElapsedTimer();
    _activeRideId = null;
    _isTracking = false;
    _isPaused = false;
    _lastCompletedRideId = null;
    _route.clear();
    _lifts = null;
    _resetElapsed();
    _emit();
    if (rideId != null) {
      unawaited(_rideRepository.deleteById(rideId));
    } else if (_beginInFlight) {
      // Insert still in flight — [_beginRide] deletes the row when it lands.
      _discardPendingRide = true;
    }
  }

  /// Discards the last stopped ride entirely (CASCADE removes its trackpoints)
  /// and resets live state.
  void discardRide() {
    final rideId = _lastCompletedRideId;
    if (rideId == null) {
      // The ride's insert may still be in flight (instant back → discard):
      // latch the discard so [_beginRide] deletes the row when it lands.
      if (_beginInFlight) _discardPendingRide = true;
      return;
    }
    _lastCompletedRideId = null;
    // Only reset the live counters when no NEW ride has started meanwhile — a
    // deferred discard of the previous ride must not clobber an active one.
    if (!_isTracking) {
      _route.clear();
      _lifts = null;
      _resetElapsed();
      _emit();
    }
    unawaited(_rideRepository.deleteById(rideId));
  }

  /// Seeds the live marker / camera position from the device's last-known fix
  /// when a ride starts, so the map centres on the rider's area immediately
  /// instead of null island (0,0) while the first fresh GPS fix is acquired
  /// (slow on a cold start). Display only — it bypasses the freshness/accuracy
  /// filters and is never recorded as a trackpoint. No-op once a real fix has
  /// already set the location, so it can't regress a fresher position.
  void seedLocation(LocationFix fix) {
    if (_location != null) return;
    _location = fix;
    _emit();
  }

  /// Device location services switched on/off (issue #33). While off no fix
  /// arrives, so the last speed would freeze on screen — clear it instead.
  void setLocationServiceEnabled(bool enabled) {
    if (enabled == _locationServiceEnabled) return;
    _locationServiceEnabled = enabled;
    if (!enabled) _speedKmh = null;
    _emit();
  }

  void onLocationReceived(LocationFix fix) {
    // Step 0 — freshness: drop stale cached fixes before any state update.
    if (!GpsFixFilter.isFresh(fix, nowNanos())) return;

    // Always update the live marker + speed (shown regardless of recording state).
    _location = fix;
    _speedKmh = _computeSpeedKmh(fix);
    _lastSpeedLocation = fix;
    _emit();

    if (_isPaused) return;

    final rideId = _activeRideId;
    if (rideId == null) return;

    final recorded = _route.add(fix);
    if (recorded.isEmpty) return;
    final segments = _route.lastSegmentsMetres;
    for (var i = 0; i < recorded.length; i++) {
      _recordPoint(rideId, recorded[i], segments[i]);
    }
    _emit();
  }

  /// Persists a recorded [fix], stamped with the time it was taken (a held fix
  /// is recorded seconds later), with its lift flag on a ride that detects
  /// lifts; points a confirmed lift marked back are marked where stored.
  void _recordPoint(int rideId, LocationFix fix, double segmentMetres) {
    final timestampMs =
        nowMs() - (nowNanos() - fix.elapsedRealtimeNanos) ~/ 1000000;
    final speedMs = fix.hasSpeed ? fix.speed : null;
    final lifts = _lifts;
    final markedBack = lifts?.add(
      timeMs: timestampMs,
      altitude: fix.recordedAltitude,
      speedMs: speedMs,
      segmentMetres: segmentMetres,
    );
    // Read now: a queued insert runs after later fixes moved the classifier on.
    final isLift = lifts?.onLift ?? false;
    Future<void> insert() => _trackpointRepository.addTrackpoint(
      rideId: rideId,
      latitude: fix.latitude,
      longitude: fix.longitude,
      timestampMs: timestampMs,
      speedMs: speedMs,
      altitudeM: fix.recordedAltitude,
      isLift: isLift,
    );
    if (lifts == null) {
      unawaited(insert());
      return;
    }
    _liftWrites = _liftWrites.then((_) async {
      try {
        await insert();
        if (markedBack != null && markedBack.isNotEmpty) {
          await _trackpointRepository.markLift(rideId, markedBack);
        }
      } on Object catch (error, stack) {
        // Like an unawaited write: the error surfaces, the next write runs.
        Zone.current.handleUncaughtError(error, stack);
      }
    });
  }

  /// Prefer the provider's speed; else fall back to displacement / time between
  /// the last two fixes — guarded like the recording filter, because on iOS
  /// the fallback is the norm while standing still (speed -1) and noisy indoor
  /// fixes otherwise read as hundreds of km/h.
  double? _computeSpeedKmh(LocationFix fix) {
    if (fix.hasSpeed) return fix.speed * 3.6;
    final prev = _lastSpeedLocation;
    if (prev == null) return null;
    return fallbackSpeedKmh(
      distanceMetres: _calc.distanceBetween(
        prev.latitude,
        prev.longitude,
        fix.latitude,
        fix.longitude,
      ),
      elapsedSeconds:
          (fix.elapsedRealtimeNanos - prev.elapsedRealtimeNanos) / 1000000000.0,
      accuracyA: prev.accuracy,
      accuracyB: fix.accuracy,
      maxAccuracyM: GpsFixFilter.accuracyThresholdM,
      maxSpeedMs: GpsFixFilter.maxSpeedMs,
    );
  }

  void _startElapsedTimer() {
    _cancelElapsedTimer();
    _runStartedMs = clock.now().millisecondsSinceEpoch;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsedSeconds = _elapsedMs ~/ 1000;
      _emit();
    });
  }

  /// Elapsed time of the ride in ms: the finished runs plus the current one.
  int get _elapsedMs {
    final started = _runStartedMs;
    return _elapsedBeforeMs +
        // A clock set back must not make the time negative.
        (started == null
            ? 0
            : max(0, clock.now().millisecondsSinceEpoch - started));
  }

  /// Ends the current run (pause, stop): its time joins the finished runs.
  void _bankElapsed() {
    if (_runStartedMs == null) return;
    _elapsedBeforeMs = _elapsedMs;
    _runStartedMs = null;
    _elapsedSeconds = _elapsedBeforeMs ~/ 1000;
  }

  void _resetElapsed() {
    _elapsedBeforeMs = 0;
    _runStartedMs = null;
    _elapsedSeconds = 0;
  }

  void _cancelElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
  }

  void dispose() {
    _disposed = true;
    _cancelElapsedTimer();
    _states.close();
  }

  static int _defaultNowMs() => DateTime.now().millisecondsSinceEpoch;

  // Wall-clock "now" in nanoseconds. Must share the same time source as the
  // fixes' [LocationFix.elapsedRealtimeNanos] (geolocator's real capture
  // timestamp) so the freshness filter compares like-for-like and still catches
  // a minutes-old cached fix.
  static int _defaultNowNanos() => DateTime.now().microsecondsSinceEpoch * 1000;
}
