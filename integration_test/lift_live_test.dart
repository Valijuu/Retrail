import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';
import 'package:retrail/app.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/preferences_repository.dart';
import 'package:retrail/features/active_ride/active_ride_providers.dart';
import 'package:retrail/tracking/location_fix.dart';
import 'package:retrail/tracking/location_source.dart';
import 'package:retrail/tracking/ride_recording_controller.dart';
import 'package:retrail/tracking/ride_tracker.dart';
import 'package:retrail/tracking/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Live lift detection (#196) on a device: a scripted ski day (queue, chair
/// lift, run, twice) is fed through the real recording pipeline, tracker, DB
/// and screens; a fix comes every 100 ms of real time, one second of script time.
/// Run with `tool/integration_test_on_device.sh integration_test/lift_live_test.dart` (keeps the debug app's data).
const _speedUp = 10;

/// The script's clock: it moves by exactly one second per fix, whatever the
/// device does in between, so the run is the same on a slow phone.
class _Clock {
  final _start = DateTime.now().microsecondsSinceEpoch;
  int seconds = 0;
  int get micros => _start + seconds * 1000000;
}

class _Source implements LocationSource {
  final fixesController = StreamController<LocationFix>.broadcast();
  Future<void> close() => fixesController.close();
  @override
  Stream<LocationFix> get fixes => fixesController.stream;
  @override
  Stream<bool> get serviceEnabled => const Stream.empty();
  @override
  Future<LocationFix?> lastKnown() async => null;
}

class _Permissions implements LocationPermissionService {
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.always;
  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.always;
  @override
  Future<bool> isPreciseLocation() async => true;
  @override
  Future<void> requestPreciseLocation() async {}
  @override
  Future<void> ensureBackgroundPermission() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<void> openAppSettings() async {}
}

class _Service implements RideForegroundService {
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> update({
    required bool isPaused,
    required int elapsedSeconds,
    required double distanceMetres,
  }) async {}
  @override
  Future<bool> ensureNotificationPermission() async => true;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'a ski day is detected live and cleaned at the end',
    timeout: const Timeout(Duration(minutes: 6)),
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'app_language': 'en',
        'last_activity_type': 'SKI',
        'battery_hint_dismissed': true,
      });
      final prefs = PreferencesRepository(
        await SharedPreferences.getInstance(),
      );
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final clock = _Clock();
      final source = _Source();
      addTearDown(source.close);
      final previewDir = await Directory.systemTemp.createTemp('lift');
      addTearDown(() => previewDir.delete(recursive: true));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesRepositoryProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            previewCacheDirProvider.overrideWithValue(previewDir),
            locationSourceProvider.overrideWithValue(source),
            locationPermissionServiceProvider.overrideWithValue(_Permissions()),
            rideForegroundServiceProvider.overrideWithValue(_Service()),
            rideTrackerProvider.overrideWith((ref) {
              final tracker = RideTracker(
                ref.read(rideRepositoryProvider),
                ref.read(trackpointRepositoryProvider),
                ref.read(distanceCalculatorProvider),
                nowMs: () => clock.micros ~/ 1000,
                nowNanos: () => clock.micros * 1000,
              );
              ref.onDispose(tracker.dispose);
              return tracker;
            }),
          ],
          child: const RetrailApp(),
        ),
      );
      await tester.pump(const Duration(seconds: 2));

      for (
        var i = 0;
        i < 80 && find.text('Start tracking').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      await tester.tap(find.text('Start tracking'));
      // The countdown runs on real time.
      for (
        var i = 0;
        i < 80 && find.text('Stop ride').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.text('Stop ride'), findsOneWidget);

      // The script: seconds, speed m/s, vertical m/s.
      const plan = [
        (20, 0.3, 0.0),
        (150, 4.0, 0.6),
        (100, 6.0, -0.9),
        (20, 0.3, 0.0),
        (150, 4.0, 0.6),
        (100, 6.0, -0.9),
        (20, 0.3, 0.0),
      ];
      var lat = 47.0;
      var alt = 1500.0;
      var second = 0;
      final sawBanner = <int>[];
      final sawNoBanner = <int>[];
      for (final (secs, speed, vertical) in plan) {
        final dir = vertical > 0 ? 1 : (vertical < 0 ? -1 : 0);
        for (var s = 0; s < secs; s++) {
          lat += dir * speed / 111320;
          alt += vertical;
          clock.seconds = second;
          source.fixesController.add(
            LocationFix(
              latitude: lat,
              longitude: 11.0,
              accuracy: 4,
              hasSpeed: true,
              speed: speed,
              elapsedRealtimeNanos: clock.micros * 1000,
              altitude: alt,
              altitudeAccuracy: 3,
            ),
          );
          second++;
          await tester.pump(const Duration(milliseconds: 1000 ~/ _speedUp));
          final banner = find.text('Lift detected – not counted');
          (banner.evaluate().isNotEmpty ? sawBanner : sawNoBanner).add(second);
        }
      }

      // First lift: 20 s queue, lift from 20 to 170 s. The hint comes within
      // the detection delay and is gone again on the run.
      expect(
        sawBanner.where((t) => t > 20 && t <= 170),
        isNotEmpty,
        reason: 'hint on the first lift',
      );
      expect(
        sawBanner.where((t) => t > 190 && t <= 270),
        isEmpty,
        reason: 'no hint on the first run',
      );
      expect(
        sawBanner.where((t) => t > 290 && t <= 440),
        isNotEmpty,
        reason: 'hint on the second lift',
      );
      // ignore: avoid_print
      print('banner seconds: first=${sawBanner.first} last=${sawBanner.last}');

      clock.seconds = second + 1;
      await tester.tap(find.text('Stop ride'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Stop'));
      // The clean-up runs after the stop; wait for it, then let the rest settle.
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        final all = await db.rideDao.getAll().first;
        if (all.isNotEmpty && all.single.liftCount != null) break;
      }
      await tester.pump(const Duration(seconds: 5));

      final rides = await db.rideDao.getAll().first;
      final ride = rides.single;
      // ignore: avoid_print
      print(
        'ride: lifts=${ride.liftCount} liftMs=${ride.liftMs} '
        'km=${ride.distanceMetres} ascent=${ride.ascentM} descent=${ride.descentM}',
      );
      expect(ride.liftCount, 2);
      expect(ride.ascentM, anyOf(isNull, lessThan(10)));
      final points = await db.trackpointDao.getByRideId(ride.rideId).first;
      expect(points.where((p) => p.isLift), isNotEmpty);
      // Two lifts of 150 s, plus the queue and the first seconds of the run that
      // the detection pulls in (about 20 s and 15 s each).
      expect(ride.liftMs, inInclusiveRange(290000, 380000));
    },
  );
}
