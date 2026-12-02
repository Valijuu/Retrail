import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'location_permission.dart';
import 'location_source.dart';
import 'ride_tracker.dart';

/// Platform permission + location-services seam (geolocator), behind an interface
/// so the recording orchestration is unit-testable without the platform.
abstract interface class LocationPermissionService {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();

  /// Whether the granted location is precise (false for Android 12+
  /// "Approximate" / iOS reduced accuracy).
  Future<bool> isPreciseLocation();

  /// Asks the OS to upgrade an approximate grant to precise: Android 12+
  /// offers the upgrade on a repeat permission request; iOS 14+ asks for
  /// temporary full accuracy for this session. Re-check [isPreciseLocation]
  /// afterwards — the user may decline.
  Future<void> requestPreciseLocation();

  /// Escalates to background ("Always") authorization where the platform needs
  /// it for screen-off recording. iOS only: a second request upgrades
  /// whileInUse → Always (the location FGS already covers Android). Best-effort.
  Future<void> ensureBackgroundPermission();

  Future<void> openLocationSettings();
  Future<void> openAppSettings();
}

/// Foreground-service + ongoing-notification seam (flutter_foreground_task),
/// behind an interface for the same reason.
abstract interface class RideForegroundService {
  Future<void> start();
  Future<void> stop();
  Future<void> update({
    required bool isPaused,
    required int elapsedSeconds,
    required double distanceMetres,
  });

  /// Android 13+ POST_NOTIFICATIONS — without it the recording notification
  /// (and its controls) never show. Best-effort; recording still proceeds.
  Future<bool> ensureNotificationPermission();
}

/// Owns the platform lifecycle around a ride: gate permission, subscribe the
/// [LocationSource] into [RideTracker], and run the foreground service. The
/// pure-Dart [RideTracker] stays the single source of truth the UI reads.
class RideRecordingController {
  RideRecordingController({
    required RideTracker tracker,
    required LocationSource source,
    required LocationPermissionService permissions,
    required RideForegroundService service,
    bool servicesOffReportsDenied = false,
  }) : _tracker = tracker,
       _source = source,
       _permissions = permissions,
       _service = service,
       _servicesOffReportsDenied = servicesOffReportsDenied;

  // ignore_for_file: prefer_initializing_formals — public named params kept
  // (callers shouldn't pass private field names like `_tracker:`).
  final RideTracker _tracker;
  final LocationSource _source;
  final LocationPermissionService _permissions;
  final RideForegroundService _service;

  /// See `permissionGateDecision`: true on iOS.
  final bool _servicesOffReportsDenied;

  StreamSubscription<void>? _fixSub;
  StreamSubscription<void>? _stateSub;
  StreamSubscription<void>? _serviceSub;

  /// Bumped by [stop]. [start] snapshots it and re-checks after every await:
  /// a stop that lands while start's slow platform calls are in flight must
  /// WIN — the stale start must not resurrect the subscription/service/tracker
  /// (which left a zombie "tracking" state after a fast back → discard).
  int _epoch = 0;

  /// Countdown state (#77): [arm] brought the service + feed up and the ride
  /// waits for [beginArmedRide]. [_arming] is the in-flight [arm];
  /// [_armCancelled] records a [stop] (notification Stop) during the countdown.
  bool _armed = false;
  Future<void>? _arming;
  int _armingEpoch = 0;
  Future<void>? _disarming;
  bool _armCancelled = false;

  /// A [stop] (notification Stop) or [disarm] cancelled the countdown's
  /// start; the countdown polls it to leave at once.
  bool get armCancelled => _armCancelled;

  /// Runs the permission gate **without** starting recording: notification +
  /// location permission (requesting once if undecided) and, on success, the
  /// background escalation. Returns the outcome so the Start-tracking press can
  /// prompt up front and only continue to the countdown when granted — mirroring
  /// the original `HomePage` flow, where permission is resolved before navigating
  /// to the timer. Idempotent with [start]'s own gate (a granted re-check is a
  /// no-op prompt-wise), so [start] stays correct as a defense-in-depth fallback.
  Future<LocationStartAction> prepare() => _runGate();

  /// Whether the last gate found the notification permission granted; the
  /// start flow tells the rider what a refusal costs (#166).
  bool notificationsGranted = true;

  /// Notification permission + location-services + location permission, returning
  /// the gate outcome. On [LocationStartAction.proceed] it also escalates to
  /// background ("Always") auth where the platform needs it for screen-off
  /// recording (iOS); no-op on Android. Shared by [prepare] and [start].
  Future<LocationStartAction> _runGate() async {
    notificationsGranted = await _service.ensureNotificationPermission();

    final serviceEnabled = await _permissions.isLocationServiceEnabled();
    var permission = await _permissions.checkPermission();
    var action = permissionGateDecision(
      serviceEnabled: serviceEnabled,
      permission: permission,
      servicesOffReportsDenied: _servicesOffReportsDenied,
    );

    if (action == LocationStartAction.requestPermission) {
      permission = await _permissions.requestPermission();
      action = permissionGateDecision(
        serviceEnabled: serviceEnabled,
        permission: permission,
        servicesOffReportsDenied: _servicesOffReportsDenied,
      );
    }
    if (action == LocationStartAction.proceed) {
      action = permissionGateDecision(
        serviceEnabled: serviceEnabled,
        permission: permission,
        precise: await _permissions.isPreciseLocation(),
      );
    }
    if (action == LocationStartAction.requestPreciseLocation) {
      // One OS prompt to upgrade to precise; if it's declined the gate
      // reports it so the UI can point to the app settings.
      await _permissions.requestPreciseLocation();
      permission = await _permissions.checkPermission();
      action = permissionGateDecision(
        serviceEnabled: serviceEnabled,
        permission: permission,
        precise: await _permissions.isPreciseLocation(),
      );
    }
    if (action != LocationStartAction.proceed) return action;

    // Best-effort — foreground recording proceeds regardless.
    await _permissions.ensureBackgroundPermission();
    return action;
  }

  /// Resolves permission (requesting once if undecided), and on success starts
  /// the source + service + tracker. Returns the gate outcome so the UI can show
  /// the rationale / enable-location prompt when not [LocationStartAction.proceed].
  /// Already armed by the countdown → only begins the ride.
  Future<LocationStartAction> start() async {
    if (_tracker.state.isTracking) return LocationStartAction.proceed;
    if (_armed || _arming != null) {
      await beginArmedRide();
      if (_tracker.state.isTracking) return LocationStartAction.proceed;
      // The arm was cancelled meanwhile (countdown left): start normally.
    }
    final epoch = _epoch;

    final action = await _runGate();
    if (action != LocationStartAction.proceed) return action;
    if (epoch != _epoch) {
      return LocationStartAction.proceed; // stopped meanwhile
    }

    if (await _startFeedAndService(epoch)) _tracker.startTracking();
    return LocationStartAction.proceed;
  }

  /// Brings the service + GPS feed up while the countdown is on screen — the
  /// app is surely in front, which Android requires to start a location
  /// foreground service and iOS to keep running once locked (#77). The ride
  /// itself waits for [beginArmedRide]; until then fixes only move the marker.
  Future<void> arm() {
    if (_tracker.state.isTracking || _armed) return Future.value();
    _armCancelled = false;
    final pending = _arming;
    if (pending != null && _armingEpoch == _epoch) return pending;
    // A cancelled arm may still be in flight: arm afresh once it settled,
    // under the current epoch.
    final epoch = _armingEpoch = _epoch;
    late final Future<void> arming;
    arming = (pending ?? Future<void>.value())
        .then((_) => _arm(epoch))
        .whenComplete(() {
          if (identical(_arming, arming)) _arming = null;
        });
    return _arming = arming;
  }

  Future<void> _arm(int epoch) async {
    // A back + instant restart: the old countdown's teardown must land
    // before this one's service start, or it would stop it again.
    await _disarming;
    if (epoch != _epoch) return;
    final LocationStartAction action;
    try {
      action = await _runGate();
    } catch (_) {
      // Unarmed: at 0 the ride screen's own start() takes over (and reports).
      return;
    }
    if (action != LocationStartAction.proceed || epoch != _epoch) return;
    try {
      if (await _startFeedAndService(epoch)) _armed = true;
    } catch (_) {
      // Unarmed: at 0 the ride screen's own start() takes over (and reports).
    }
  }

  /// The countdown reached 0 (or Start now): begins the armed ride with no
  /// platform call, so it starts even with the phone already pocketed. Returns
  /// false when a [stop] cancelled the countdown — the caller then goes home.
  /// Not armed for another reason (gate blocked) → true: the ride screen's
  /// [start] takes over and shows its prompt.
  Future<bool> beginArmedRide() async {
    await _arming;
    if (_armCancelled) return false;
    if (_armed) {
      _armed = false;
      _tracker.startTracking();
    }
    return true;
  }

  /// The countdown was left without starting: tears the armed service + feed
  /// down again. Never touches a ride in progress.
  Future<void> disarm() async {
    if (_tracker.state.isTracking || (!_armed && _arming == null)) return;
    _epoch++; // an in-flight arm() must not bring the service back
    _armed = false;
    _armCancelled = true;
    final disarming = _disarming = () async {
      await _cancelSubscriptions();
      await _service.stop();
    }();
    await disarming;
    if (identical(_disarming, disarming)) _disarming = null;
  }

  /// Seeds the map, subscribes the fix/service/state streams and starts the
  /// foreground service. False when a stop/disarm won the race meanwhile
  /// (everything is undone again).
  Future<bool> _startFeedAndService(int epoch) async {
    // Centre the map on the last-known fix immediately (display only — it may be
    // stale on a cold start, which the recording path would drop), then stream
    // fresh fixes. seedLocation no-ops once a real fix has set the position.
    final seed = await _source.lastKnown();
    if (epoch != _epoch) return false;
    if (seed != null) _tracker.seedLocation(seed);
    // onError: a platform error on the fix stream (e.g. location services
    // switched off) must not escape as an unhandled exception; the service
    // stream below reports that state to the UI instead (issue #33).
    _fixSub = _source.fixes.listen(
      _tracker.onLocationReceived,
      onError: (Object _) {},
    );
    // The gate just confirmed services are on; track changes from here.
    _tracker.setLocationServiceEnabled(true);
    _serviceSub = _source.serviceEnabled.listen(
      _tracker.setLocationServiceEnabled,
    );
    // Keep the ongoing notification's live stats in sync — from the ride's
    // start only: while armed the countdown would show stale or ticking-back
    // stats (#77). Pushed once per elapsed second (or pause flip): the text is
    // MM:SS and km, so more pushes only cost platform round trips (#141).
    int? sentSecond;
    bool? sentPaused;
    _stateSub = _tracker.changes.where((s) => s.isTracking).listen((s) {
      if (s.elapsedSeconds == sentSecond && s.isPaused == sentPaused) {
        return;
      }
      sentSecond = s.elapsedSeconds;
      sentPaused = s.isPaused;
      unawaited(
        _service
            .update(
              isPaused: s.isPaused,
              elapsedSeconds: s.elapsedSeconds,
              distanceMetres: s.distanceMetres,
            )
            .catchError((Object _) {}),
      );
    });

    try {
      await _service.start();
    } catch (_) {
      // The service could not start (e.g. not allowed from the background):
      // undo the subscriptions so nothing keeps feeding a ride that never
      // began, then let the caller report it (#141). A stop (or a newer start)
      // that came meanwhile already owns the subscriptions: leave them alone.
      if (epoch == _epoch) await _cancelSubscriptions();
      rethrow;
    }
    if (epoch != _epoch) {
      // A stop won the race after the service came up: undo this start
      // instead of resurrecting a ride the user already left/discarded.
      await _cancelSubscriptions();
      await _service.stop();
      return false;
    }
    return true;
  }

  void pauseOrResume(bool isPaused) =>
      isPaused ? _tracker.resume() : _tracker.pause();

  /// Stops recording: finalizes the ride, cancels the subscriptions, and tears
  /// down the service. Idempotent with the in-app/notification stop paths.
  ///
  /// The tracker flip runs FIRST — synchronously, before any await — so the
  /// tracker state is committed the moment this is called. Callers like the
  /// discard-on-dispose path read the tracker right after calling this; with
  /// the flip behind the cancel awaits, the discard raced it, no-oped, and
  /// left the ride saved and (if the teardown stalled) the tracker stuck
  /// "tracking" forever. The few fixes that may still stream in before the
  /// cancel land with no active ride id and are ignored.
  ///
  /// [discard] (back → discard): stop and DELETE the active ride in one shot
  /// — no endTime write, delete enqueued immediately — instead of finalizing
  /// it first and deleting later (which flashed the doomed ride into home's
  /// "last rides" while the service teardown ran).
  Future<void> stop({bool discard = false}) async {
    _epoch++; // an in-flight start() must not resurrect the ride (see above)
    // A Stop during the countdown cancels the pending start (#77).
    if (_armed || _arming != null) _armCancelled = true;
    _armed = false;
    if (discard) {
      _tracker.discardActiveRide();
    } else {
      _tracker.stopTracking();
    }
    await _cancelSubscriptions();
    await _service.stop();
  }

  Future<void> _cancelSubscriptions() async {
    await _fixSub?.cancel();
    _fixSub = null;
    await _stateSub?.cancel();
    _stateSub = null;
    await _serviceSub?.cancel();
    _serviceSub = null;
    // Nothing tracks the services any more: forget their last state, or a
    // ride ended with GPS off greets the next countdown with "off" (#78).
    _tracker.setLocationServiceEnabled(true);
  }

  Future<void> openLocationSettings() => _permissions.openLocationSettings();
  Future<void> openAppSettings() => _permissions.openAppSettings();

  /// Releases the platform subscriptions without touching the ride or the DB.
  ///
  /// [stop] is the normal teardown; this is the safety net for when the provider
  /// container goes away while a ride is still recording (app shutdown mid-ride,
  /// a disposed provider scope, a fresh container in a test). Without it the
  /// fix subscription kept feeding a torn-down tracker. Deliberately NOT a
  /// stop: disposing a container must not write an endTime or finalize a ride.
  void dispose() {
    _epoch++; // an in-flight start() must not resurrect the subscriptions
    _armed = false;
    unawaited(_fixSub?.cancel());
    _fixSub = null;
    unawaited(_stateSub?.cancel());
    _stateSub = null;
    unawaited(_serviceSub?.cancel());
    _serviceSub = null;
  }
}
