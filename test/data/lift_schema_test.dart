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

  test('the schema version is 11', () {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    expect(db.schemaVersion, 11);
  });
}
