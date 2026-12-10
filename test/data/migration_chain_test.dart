import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/ride_repository.dart';

// #139: the upgrade steps run in order on an old file. Each step must only use
// the columns that exist at its version, so these tests start from the oldest
// schemas and walk the whole chain to the current one.

const _ridesV1 = '''
  CREATE TABLE rides (
    ride_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    description TEXT, typ TEXT, start_time INTEGER,
    end_time INTEGER, date INTEGER, comment TEXT,
    is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
    favorited_at INTEGER)''';

const _trackpointsV1 = '''
  CREATE TABLE trackpoints (
    trackpoint_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    ride_id INTEGER NOT NULL REFERENCES rides (ride_id) ON DELETE CASCADE,
    latitude REAL NOT NULL, longitude REAL NOT NULL,
    timestamp INTEGER NOT NULL, speed REAL)''';

const _ridesV3 = '''
  CREATE TABLE rides (
    ride_id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    description TEXT, typ TEXT, start_time INTEGER,
    end_time INTEGER, date INTEGER, comment TEXT,
    is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
    favorited_at INTEGER, distance_metres REAL,
    duration_ms INTEGER, avg_speed_kmh REAL, max_speed_kmh REAL,
    has_route INTEGER NOT NULL DEFAULT 0 CHECK (has_route IN (0, 1)))''';

// The exact schema of release 1.6.0 (v9, tag v1.6.0+18), dumped from that
// build: the version riders in the stores updated from to 1.7.0 (#208).
const _ridesV9 =
    'CREATE TABLE "rides" ("ride_id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
    '"description" TEXT NULL, "typ" TEXT NULL, "start_time" INTEGER NULL, '
    '"end_time" INTEGER NULL, "date" INTEGER NULL, "comment" TEXT NULL, '
    '"is_favorite" INTEGER NOT NULL DEFAULT 0 CHECK ("is_favorite" IN (0, 1)), '
    '"favorited_at" INTEGER NULL, "distance_metres" REAL NULL, '
    '"duration_ms" INTEGER NULL, "avg_speed_kmh" REAL NULL, '
    '"max_speed_kmh" REAL NULL, '
    '"has_route" INTEGER NOT NULL DEFAULT 0 CHECK ("has_route" IN (0, 1)), '
    '"followed_ride_id" INTEGER NULL REFERENCES rides (ride_id) ON DELETE SET NULL, '
    '"follow_coverage" REAL NULL, "follow_route_ms" INTEGER NULL, '
    '"ascent_m" REAL NULL, "descent_m" REAL NULL)';

const _trackpointsV9 =
    'CREATE TABLE "trackpoints" ("trackpoint_id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
    '"ride_id" INTEGER NOT NULL REFERENCES rides (ride_id) ON DELETE CASCADE, '
    '"latitude" REAL NOT NULL, "longitude" REAL NOT NULL, '
    '"timestamp" INTEGER NOT NULL, "speed" REAL NULL, "altitude" REAL NULL)';

const _outlinesV9 =
    'CREATE TABLE "ride_outlines" ("ride_id" INTEGER NOT NULL REFERENCES rides (ride_id) ON DELETE CASCADE, '
    '"polyline" TEXT NOT NULL, "south" REAL NOT NULL, "west" REAL NOT NULL, '
    '"north" REAL NOT NULL, "east" REAL NOT NULL, '
    '"revision" INTEGER NOT NULL DEFAULT 0, PRIMARY KEY ("ride_id"))';

const _indexV9 = 'CREATE INDEX trackpoints_ride_id ON trackpoints (ride_id)';

const _savedRoutesV10 =
    'CREATE TABLE "saved_routes" ("saved_route_id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
    '"title" TEXT NOT NULL, "typ" TEXT NOT NULL, "points" BLOB NOT NULL, '
    '"point_count" INTEGER NOT NULL, "distance_m" REAL NOT NULL, '
    '"fingerprint" TEXT NOT NULL UNIQUE, "saved_at" INTEGER NOT NULL)';

const _schemaV9 = [_ridesV9, _trackpointsV9, _outlinesV9, _indexV9];

// A finished ride with an outline, a ride that follows it, and a ride a killed
// process left without an end time: what a 1.6.0 history looks like.
void _historyV9(dynamic raw) {
  raw.execute(
    "INSERT INTO rides (description, typ, start_time, end_time, date, has_route) "
    "VALUES ('Old', 'LONGBOARD', 0, 60000, 0, 1)",
  );
  raw.execute(
    "INSERT INTO rides (description, typ, start_time, end_time, date, has_route, "
    "followed_ride_id, follow_coverage) "
    "VALUES ('Again', 'LONGBOARD', 100000, 160000, 100000, 1, 1, 0.9)",
  );
  raw.execute(
    "INSERT INTO rides (description, typ, start_time, date) "
    "VALUES ('Cut off', 'SNOWBOARD', 200000, 200000)",
  );
  for (final (ride, start) in [(1, 0), (2, 100000), (3, 200000)]) {
    for (var i = 0; i < 500; i++) {
      raw.execute(
        'INSERT INTO trackpoints (ride_id, latitude, longitude, timestamp, '
        'speed, altitude) VALUES (?, ?, 13.0, ?, 3.0, 40.0)',
        [ride, 52 + i * 1e-5, start + i * 100],
      );
    }
  }
  raw.execute("INSERT INTO ride_outlines VALUES (1, 'abc', 52, 13, 53, 14, 1)");
}

AppDatabase _open(
  int version,
  List<String> schema,
  void Function(dynamic) fill,
) => AppDatabase(
  NativeDatabase.memory(
    setup: (raw) {
      for (final table in schema) {
        raw.execute(table);
      }
      fill(raw);
      raw.execute('PRAGMA user_version = $version');
    },
  ),
);

void _ride(dynamic raw) {
  raw.execute(
    "INSERT INTO rides (description, start_time, end_time, date) "
    "VALUES ('Old', 0, 60000, 0)",
  );
  raw.execute(
    'INSERT INTO trackpoints (ride_id, latitude, longitude, timestamp, speed) '
    'VALUES (1, 52.0, 13.0, 0, 2.0), (1, 52.001, 13.0, 60000, 3.0)',
  );
}

void main() {
  test('a v1 file reaches the current version with its stats filled', () async {
    final db = _open(1, [_ridesV1, _trackpointsV1], _ride);
    addTearDown(db.close);

    final ride = (await db.rideDao.getAll().first).single;
    expect(ride.description, 'Old');
    expect(ride.hasRoute, isTrue);
    expect(ride.distanceMetres, closeTo(111, 1));
    expect(ride.durationMs, 60000);
    expect(ride.maxSpeedKmh, closeTo(10.8, 1e-9));
    expect(ride.ascentM, isNull);
  });

  test('a v1 ride without points gets zero stats and no route', () async {
    final db = _open(1, [_ridesV1, _trackpointsV1], (raw) {
      raw.execute("INSERT INTO rides (description) VALUES ('Empty')");
    });
    addTearDown(db.close);

    final ride = (await db.rideDao.getAll().first).single;
    expect(ride.hasRoute, isFalse);
    expect(ride.distanceMetres, 0);
    expect(ride.durationMs, 0);
    expect(ride.avgSpeedKmh, 0);
  });

  test('a v3 file walks every step to the current version', () async {
    final db = _open(3, [_ridesV3, _trackpointsV1], _ride);
    addTearDown(db.close);

    final ride = (await db.rideDao.getAll().first).single;
    expect(ride.description, 'Old');
    expect(ride.followedRideId, isNull);
    expect(ride.followRouteMs, isNull);
    expect(ride.ascentM, isNull);
    final points = await db.trackpointDao.getByRideId(ride.rideId).first;
    expect(points, hasLength(2));
    expect(points.first.altitude, isNull);
    // v7/v8: the outline table exists with its revision column.
    final outlines = await db
        .customSelect('SELECT revision FROM ride_outlines')
        .get();
    expect(outlines, isEmpty);
    // v10: the saved routes table exists.
    final saved = await db.customSelect('SELECT * FROM saved_routes').get();
    expect(saved, isEmpty);
    // v11: no lift data on an old ride and none of its points is a lift (#196).
    expect(ride.liftMs, isNull);
    expect(ride.liftCount, isNull);
    expect(points.map((p) => p.isLift), everyElement(isFalse));
  });

  // #208: the store update from 1.6.0 (v9) to 1.7.0 runs v10 and v11 at once,
  // then the launch closes the ride a killed process left open.
  for (final (version, schema) in [
    (9, _schemaV9),
    (10, [..._schemaV9, _savedRoutesV10]),
  ]) {
    test(
      'a v$version file with a history opens and finishes its rides',
      () async {
        final db = _open(version, schema, _historyV9);
        addTearDown(db.close);

        await RideRepository(db.rideDao).finalizeUnfinishedRides();

        final rides = await db.rideDao.getAll().first;
        expect(
          rides.map((r) => r.description),
          unorderedEquals(['Old', 'Again', 'Cut off']),
        );
        final cutOff = rides.singleWhere((r) => r.description == 'Cut off');
        expect(cutOff.endTime, 200000 + 499 * 100);
        expect(
          rides.singleWhere((r) => r.description == 'Again').followedRideId,
          1,
        );
        expect(rides.map((r) => r.liftMs), everyElement(isNull));
        final points = await db.trackpointDao.getByRideId(1).first;
        expect(points, hasLength(500));
        expect(points.map((p) => p.isLift), everyElement(isFalse));
        final outlines = await db
            .customSelect('SELECT ride_id FROM ride_outlines')
            .get();
        expect(outlines, hasLength(1));
        final saved = await db.customSelect('SELECT * FROM saved_routes').get();
        expect(saved, isEmpty);
        final v = await db.customSelect('PRAGMA user_version').getSingle();
        expect(v.read<int>('user_version'), 11);
      },
    );
  }
}
