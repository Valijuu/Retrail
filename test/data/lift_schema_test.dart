import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';

// Schema v11 (#196): a trackpoint carries its lift flag, a ride its lift time
// and count.
void main() {
  test('a trackpoint round-trips its lift flag, false by default', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final id = await db.rideDao.insert(
      RidesCompanion.insert(startTime: const Value(1)),
    );
    await db.trackpointDao.insert(
      TrackpointsCompanion.insert(
        rideId: id,
        latitude: 0,
        longitude: 0,
        timestamp: 1,
        isLift: const Value(true),
      ),
    );
    await db.trackpointDao.insert(
      TrackpointsCompanion.insert(
        rideId: id,
        latitude: 0,
        longitude: 0,
        timestamp: 2,
      ),
    );
    final points = await db.trackpointDao.getByRideId(id).first;
    expect(points.map((p) => p.isLift), [true, false]);
  });

  test('a ride round-trips its lift time and count, none by default', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final withLifts = await db.rideDao.insert(
      RidesCompanion.insert(
        startTime: const Value(1),
        liftMs: const Value(420000),
        liftCount: const Value(3),
      ),
    );
    final without = await db.rideDao.insert(
      RidesCompanion.insert(startTime: const Value(2)),
    );
    final rides = {
      for (final r in await db.rideDao.getAll().first) r.rideId: r,
    };
    expect(rides[withLifts]!.liftMs, 420000);
    expect(rides[withLifts]!.liftCount, 3);
    expect(rides[without]!.liftMs, isNull);
    expect(rides[without]!.liftCount, isNull);
  });

  test(
    'markLift marks the points of one ride taken at the given times',
    () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final ride = await db.rideDao.insert(
        RidesCompanion.insert(startTime: const Value(1)),
      );
      final other = await db.rideDao.insert(
        RidesCompanion.insert(startTime: const Value(2)),
      );
      for (final id in [ride, other]) {
        for (var t = 1; t <= 4; t++) {
          await db.trackpointDao.insert(
            TrackpointsCompanion.insert(
              rideId: id,
              latitude: 0,
              longitude: 0,
              timestamp: t,
            ),
          );
        }
      }
      await db.trackpointDao.markLift(ride, [2, 3]);
      final marked = await db.trackpointDao.getByRideId(ride).first;
      final untouched = await db.trackpointDao.getByRideId(other).first;
      expect(marked.map((p) => p.isLift), [false, true, true, false]);
      expect(untouched.map((p) => p.isLift), everyElement(isFalse));
    },
  );

  test('the schema version is 11', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    expect(db.schemaVersion, 11);
  });

  test('setLiftFlags marks a long lift day in chunks, one ride only', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final ride = await db.rideDao.insert(
      RidesCompanion.insert(startTime: const Value(1)),
    );
    final other = await db.rideDao.insert(
      RidesCompanion.insert(startTime: const Value(2)),
    );
    for (var i = 0; i < 1200; i++) {
      await db.trackpointDao.insert(
        TrackpointsCompanion.insert(
          rideId: i < 1100 ? ride : other,
          latitude: 0,
          longitude: 0,
          timestamp: i,
        ),
      );
    }
    final ids = {
      for (final p in await db.trackpointDao.getByRideId(ride).first)
        if (p.timestamp >= 50) p.trackpointId,
      // A point of the other ride never changes.
      for (final p in await db.trackpointDao.getByRideId(other).first)
        p.trackpointId,
    };
    await db.rideDao.setLiftFlags(ride, ids);
    final points = await db.trackpointDao.getByRideId(ride).first;
    expect(points.where((p) => p.isLift), hasLength(1050));
    expect(points.take(50).any((p) => p.isLift), isFalse);
    final others = await db.trackpointDao.getByRideId(other).first;
    expect(others.any((p) => p.isLift), isFalse);
  });
}
