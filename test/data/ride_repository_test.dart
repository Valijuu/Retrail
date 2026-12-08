import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:retrail/data/repositories/ride_repository.dart';

import '../domain/domain_test_helpers.dart' show FixedDistanceCalculator;
import '../support/ride_lookup.dart';

void main() {
  late AppDatabase db;
  late RideRepository repo;

  setUp(() {
    db = AppDatabase.memory();
    repo = RideRepository(
      db.rideDao,
      now: () => 424242,
      calc: const FixedDistanceCalculator(100),
    );
  });
  tearDown(() => db.close());

  test(
    'updateFavorite(true) stamps favoritedAt with the injected clock',
    () async {
      final id = await repo.startRide(startedAtMs: 1);
      await repo.updateFavorite(id, true);
      final r = await repo.getById(id).first;
      expect(r!.isFavorite, true);
      expect(r.favoritedAt, 424242);
    },
  );

  test('updateFavorite(false) clears favoritedAt', () async {
    final id = await repo.startRide(startedAtMs: 1);
    await repo.updateFavorite(id, true);
    await repo.updateFavorite(id, false);
    final r = await repo.getById(id).first;
    expect(r!.isFavorite, false);
    expect(r.favoritedAt, isNull);
  });

  test(
    'updateEndTime stamps endTime and caches computed stats on the row',
    () async {
      final id = await repo.startRide(startedAtMs: 0);
      for (final tp in [
        TrackpointsCompanion.insert(
          rideId: id,
          latitude: 0,
          longitude: 0,
          timestamp: 0,
        ),
        TrackpointsCompanion.insert(
          rideId: id,
          latitude: 0,
          longitude: 0,
          timestamp: 1000,
        ),
        TrackpointsCompanion.insert(
          rideId: id,
          latitude: 0,
          longitude: 0,
          timestamp: 2000,
        ),
      ]) {
        await db.trackpointDao.insert(tp);
      }

      await repo.updateEndTime(id, 3600000); // 1 hour

      final r = await repo.getById(id).first;
      expect(r!.endTime, 3600000);
      expect(
        r.distanceMetres,
        200,
      ); // 2 segments × 100 m (FixedDistanceCalculator)
      expect(r.durationMs, 3600000);
      expect(r.avgSpeedKmh, closeTo(0.2, 1e-9)); // 0.2 km / 1 h
      expect(r.hasRoute, isTrue);
    },
  );

  // #141: the end time and the stats are one write. An observer must never see
  // a finished ride whose stats are still missing.
  test(
    'updateEndTime is seen whole: no state with an end time and no stats',
    () async {
      final id = await repo.startRide(startedAtMs: 0);
      await db.trackpointDao.insert(
        TrackpointsCompanion.insert(
          rideId: id,
          latitude: 52.0,
          longitude: 13.0,
          timestamp: 0,
        ),
      );
      await db.trackpointDao.insert(
        TrackpointsCompanion.insert(
          rideId: id,
          latitude: 52.001,
          longitude: 13.0,
          timestamp: 60000,
        ),
      );
      final seen = <Ride>[];
      final sub = repo.getById(id).listen((r) {
        if (r != null) seen.add(r);
      });
      await pumpEventQueue();
      await repo.updateEndTime(id, 60000);
      await pumpEventQueue();
      await sub.cancel();
      final partial = seen.where(
        (r) => r.endTime != null && r.distanceMetres == null,
      );
      expect(partial, isEmpty);
      expect(seen.last.distanceMetres, isNotNull);
    },
  );

  test('updateEndTime on a ride with no trackpoints stores zeroed stats and '
      'hasRoute=false', () async {
    final id = await repo.startRide(startedAtMs: 0);
    await repo.updateEndTime(id, 1000);
    final r = await repo.getById(id).first;
    expect(r!.distanceMetres, 0);
    expect(r.maxSpeedKmh, 0);
    expect(r.hasRoute, isFalse);
  });

  group('finalizeUnfinishedRides (issue #26)', () {
    test(
      'closes an orphaned ride at its last trackpoint and caches its stats',
      () async {
        final id = await repo.startRide(startedAtMs: 0);
        for (final tp in [
          TrackpointsCompanion.insert(
            rideId: id,
            latitude: 0,
            longitude: 0,
            timestamp: 0,
          ),
          TrackpointsCompanion.insert(
            rideId: id,
            latitude: 0,
            longitude: 0,
            timestamp: 5000,
          ),
        ]) {
          await db.trackpointDao.insert(tp);
        }

        await repo.finalizeUnfinishedRides();

        final r = await repo.getById(id).first;
        expect(r!.endTime, 5000);
        expect(r.distanceMetres, 100);
        expect(r.hasRoute, isTrue);
      },
    );

    test('deletes an orphaned ride that never recorded a trackpoint', () async {
      final id = await repo.startRide(startedAtMs: 0);

      await repo.finalizeUnfinishedRides();

      expect(await repo.getById(id).first, isNull);
    });

    test('leaves finished rides untouched', () async {
      final id = await repo.startRide(startedAtMs: 0);
      await repo.updateEndTime(id, 7000);

      await repo.finalizeUnfinishedRides();

      expect((await repo.getById(id).first)!.endTime, 7000);
    });
  });

  test(
    'setFollowedRide links a ride and the counts follow (Spec 20)',
    () async {
      final original = await repo.startRide(startedAtMs: 1);
      final id = await repo.startRide(startedAtMs: 2);
      await repo.setFollowedRide(id, originalId: original, coverage: 0.8);

      expect(await repo.watchFollowCounts().first, {original: 1});
      final group = await repo.watchRouteGroup(original).first;
      expect(group.map((r) => r.rideId), unorderedEquals([original, id]));
      final routes = await repo.watchFollowedRoutes().first;
      expect(routes.single.original.rideId, original);
    },
  );

  group('elevation at finalization (#97)', () {
    Future<int> rideWithAltitudes(List<double?> altitudes) async {
      final id = await repo.startRide(startedAtMs: 0);
      for (var i = 0; i < altitudes.length; i++) {
        await db.trackpointDao.insert(
          TrackpointsCompanion.insert(
            rideId: id,
            latitude: 0,
            longitude: 0,
            timestamp: i,
            altitude: Value(altitudes[i]),
          ),
        );
      }
      return id;
    }

    test(
      'updateEndTime stores ascent and descent from the altitudes',
      () async {
        final id = await rideWithAltitudes([100, 110, 100]);
        await repo.updateEndTime(id, 10);
        final r = (await repo.getById(id).first)!;
        expect(r.ascentM, 10);
        expect(r.descentM, 10);
      },
    );

    test('a ride without altitudes stores none, not zero', () async {
      final id = await rideWithAltitudes([null, null, null]);
      await repo.updateEndTime(id, 10);
      final r = (await repo.getById(id).first)!;
      expect(r.ascentM, isNull);
      expect(r.descentM, isNull);
    });
  });

  group('lifts at finalization (#196)', () {
    // A point every 5 s: a minute flat, a lift of 2 minutes rising 3 m a
    // point, then a minute down. Lift flags as the live detection set them.
    Future<int> snowRide({bool withLift = true, int falseStart = 0}) async {
      final id = await repo.startRide(startedAtMs: 0);
      var t = 0;
      var alt = 1000.0;
      Future<void> add(int count, double rise, bool lift) async {
        for (var i = 0; i < count; i++) {
          t += 5000;
          alt += rise;
          await db.trackpointDao.insert(
            TrackpointsCompanion.insert(
              rideId: id,
              latitude: 0,
              longitude: 0,
              timestamp: t,
              speed: Value(lift ? 3.3 : 9.0),
              altitude: Value(alt),
              isLift: Value(lift),
            ),
          );
        }
      }

      await add(12, 0, false);
      await add(falseStart, 0, true); // a stretch too short to be a lift
      await add(12, -6, false);
      await add(24, 3, withLift);
      await add(12, -6, false);
      return id;
    }

    test('stores the lift time and count of the cleaned-up flags', () async {
      final id = await snowRide();
      await repo.updateEndTime(id, 400000);
      final r = (await repo.getById(id).first)!;
      expect(r.liftCount, 1);
      expect(r.liftMs, 115000);
    });

    test('writes the cleaned-up flags back to the points', () async {
      final id = await snowRide(falseStart: 6);
      await repo.updateEndTime(id, 400000);
      final points = await db.trackpointDao.getByRideId(id).first;
      expect(points.where((p) => p.isLift), hasLength(24));
      expect(points.sublist(12, 18).map((p) => p.isLift), everyElement(false));
    });

    test('distance, top speed and climb leave the lift out', () async {
      final id = await snowRide();
      await repo.updateEndTime(id, 400000);
      final r = (await repo.getById(id).first)!;
      // 60 points, 24 of them lift: 35 run segments of 100 m, none touching a lift.
      expect(r.distanceMetres, 100 * (59 - 25));
      expect(r.maxSpeedKmh, closeTo(9.0 * 3.6, 1e-9));
      expect(r.ascentM, 0);
    });

    test('a ride without lift points stores no lift data', () async {
      final id = await snowRide(withLift: false);
      await repo.updateEndTime(id, 400000);
      final r = (await repo.getById(id).first)!;
      expect(r.liftMs, isNull);
      expect(r.liftCount, isNull);
    });
  });
}
