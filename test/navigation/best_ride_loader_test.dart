import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/ride_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/best_splits.dart';
import 'package:retrail/domain/follow_direction.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/route_progress.dart';
import 'package:retrail/navigation/best_ride_loader.dart';
import 'package:retrail/navigation/navigation_providers.dart';

/// Metres per degree of latitude for the Haversine radius.
const _mPerDeg = 111194.9;

LatLng _north(double m) => (lat: 48 + m / _mPerDeg, lng: 11);

void main() {
  late AppDatabase db;
  late RideRepository repo;
  late RouteTrack track;

  setUp(() {
    db = AppDatabase.memory();
    repo = RideRepository(db.rideDao);
    track = RouteTrack([_north(0), _north(1000)]);
  });
  tearDown(() => db.close());

  Future<int> ride({
    int? followedId,
    double? coverage,
    int? routeMs,
    int? durationMs,
    int date = 1000,
    String? typ,
  }) async {
    final id = await db.rideDao.insert(
      RidesCompanion.insert(
        date: Value(date),
        durationMs: Value(durationMs),
        typ: Value(typ),
      ),
    );
    if (followedId != null) {
      await db.rideDao.updateFollowedRide(
        id,
        followedId,
        coverage ?? 1,
        routeTimeMs: routeMs,
      );
    }
    return id;
  }

  Future<void> points(int rideId, List<(double, int)> metresAndMs) async {
    for (final (m, ms) in metresAndMs) {
      await db.trackpointDao.insert(
        TrackpointsCompanion.insert(
          rideId: rideId,
          latitude: _north(m).lat,
          longitude: 11,
          timestamp: ms,
        ),
      );
    }
  }

  test('the group comes with its trackpoints in recorded order', () async {
    final original = await ride(durationMs: 100000);
    await points(original, [(500, 50000), (0, 0), (1000, 100000)]);

    final group = await repo.routeGroupWithTrackpoints(original);

    expect(group.single.trackpoints.map((t) => t.timestamp), [
      0,
      50000,
      100000,
    ]);
  });

  test('a ride that is gone gives an empty group', () async {
    expect(await repo.routeGroupWithTrackpoints(42), isEmpty);
  });

  test(
    'candidates: original by its duration, follow by its route time',
    () async {
      final original = await ride(durationMs: 120000);
      final follow = await ride(
        followedId: original,
        coverage: 0.95,
        routeMs: 90000,
        durationMs: 400000,
        date: 2000,
      );
      await points(original, [(0, 0), (500, 60000), (1000, 120000)]);
      await points(follow, [(0, 0), (500, 45000), (1000, 90000)]);

      final candidates = bestCandidatesOf(
        await repo.routeGroupWithTrackpoints(original),
        original,
        track,
      );
      final byId = {for (final c in candidates) c.ride.rideId: c};

      expect(byId[original]!.isOriginal, isTrue);
      expect(byId[original]!.ride.durationMs, 120000);
      expect(byId[follow]!.isOriginal, isFalse);
      expect(byId[follow]!.ride.durationMs, 90000);
      expect(byId[follow]!.ride.coverage, 0.95);
      expect(byId[follow]!.samples, hasLength(3));
    },
  );

  test('each candidate carries its stored activity, none when there is none '
      '(#212)', () async {
    final original = await ride();
    final follow = await ride(followedId: original, typ: 'SCOOTER');
    final unknown = await ride(followedId: original, typ: 'BIKE');

    final candidates = bestCandidatesOf(
      await repo.routeGroupWithTrackpoints(original),
      original,
      track,
    );
    final byId = {for (final c in candidates) c.ride.rideId: c};

    expect(byId[original]!.activity, isNull);
    expect(byId[follow]!.activity, ActivityType.scooter);
    expect(byId[unknown]!.activity, isNull);
  });

  test('the faster follow gives the best splits', () async {
    final original = await ride(durationMs: 120000);
    final follow = await ride(
      followedId: original,
      coverage: 0.95,
      routeMs: 90000,
      date: 2000,
    );
    await points(original, [(0, 0), (500, 60000), (1000, 120000)]);
    await points(follow, [(0, 0), (500, 45000), (1000, 90000)]);

    final best = bestSplitsFor(
      activity: null,
      direction: FollowDirection.forward,
      routeLengthM: track.lengthM,
      isLoop: false,
      candidates: bestCandidatesOf(
        await repo.routeGroupWithTrackpoints(original),
        original,
        track,
      ),
    );

    expect(best?.rideId, follow);
    expect(best?.timeAtM(500), 45000);
  });

  test('trackpoints off the route are left out', () async {
    final original = await ride(durationMs: 100000);
    await db.trackpointDao.insert(
      TrackpointsCompanion.insert(
        rideId: original,
        latitude: _north(300).lat,
        longitude: 11.01,
        timestamp: 30000,
      ),
    );
    await points(original, [(0, 0), (1000, 100000)]);

    final candidates = bestCandidatesOf(
      await repo.routeGroupWithTrackpoints(original),
      original,
      track,
    );

    expect(candidates.single.samples, hasLength(2));
  });

  test('the projection runs on another isolate with the real group', () async {
    final original = await ride(durationMs: 120000);
    await points(original, [(0, 0), (500, 60000), (1000, 120000)]);

    final candidates = await candidatesOffIsolate(
      await repo.routeGroupWithTrackpoints(original),
      original,
      track,
    );

    expect(candidates.single.samples, hasLength(3));
  });
}
