import 'dart:math' show min;

import 'package:drift/drift.dart';

import 'app_database.dart';
import 'followed_route.dart';
import 'ride_with_trackpoints.dart';
import 'tables.dart';

part 'ride_dao.g.dart';

/// Drift port of the original Room `RideDao`. Reactive reads return `Stream`s
/// (= Room `Flow`); mutations return `Future`s (= `suspend`).
@DriftAccessor(tables: [Rides, Trackpoints])
class RideDao extends DatabaseAccessor<AppDatabase> with _$RideDaoMixin {
  RideDao(super.db);

  Stream<List<Ride>> getAll() => select(rides).watch();

  /// Whether any ride is stored, whatever the History filters say (#122).
  /// Reads one id at most.
  Stream<bool> watchHasRides() {
    final query = selectOnly(rides)
      ..addColumns([rides.rideId])
      ..limit(1);
    return query.watch().map((rows) => rows.isNotEmpty);
  }

  Stream<List<RideWithTrackpoints>> getAllRidesWithTrackpoints() =>
      _joinedRides().watch().map(_group);

  Stream<RideWithTrackpoints?> getRideWithTrackpointsById(int rideId) {
    final query = _joinedRides()..where(rides.rideId.equals(rideId));
    return query.watch().map((rows) {
      final grouped = _group(rows);
      return grouped.isEmpty ? null : grouped.first;
    });
  }

  Stream<List<RideWithTrackpoints>> getRidesWithTrackpointsBetween(
    int weekStartMs,
    int weekEndMs,
  ) {
    final query = _joinedRides()
      ..where(rides.startTime.isBetweenValues(weekStartMs, weekEndMs));
    return query.watch().map(_group);
  }

  // Uses coalesce(date, startTime) rather than startTime alone to replicate
  // the timestamp fallback the History feature uses in Dart
  // (`ride.date ?? ride.startTime ?? 0`, history_items.dart).
  //
  // Rides only — no trackpoints join. The History list used to join every
  // visible ride's full trackpoint list here, re-fetching/re-parsing it on
  // every write to either table (issue #21). Stats are denormalized (see
  // updateStats) and hasRoute tells the list whether a card has a preview to
  // show; the actual points are fetched lazily, per card, only for a preview
  // that isn't cached yet (see HistoryRideCard/_Thumbnail).
  Stream<List<Ride>> getRidesInRange({int? startMs, int? endMs}) {
    final query = select(rides);
    if (startMs != null || endMs != null) {
      final ts = coalesce([rides.date, rides.startTime]);
      if (startMs != null) query.where((_) => ts.isBiggerOrEqualValue(startMs));
      if (endMs != null) query.where((_) => ts.isSmallerOrEqualValue(endMs));
    }
    return query.watch();
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joinedRides() {
    return select(rides).join([
      leftOuterJoin(trackpoints, trackpoints.rideId.equalsExp(rides.rideId)),
    ]);
  }

  List<RideWithTrackpoints> _group(List<TypedResult> rows) {
    // LinkedHashMap preserves first-seen ride order (matches Room's rowid order).
    final ordered = <int, (Ride, List<Trackpoint>)>{};
    for (final row in rows) {
      final ride = row.readTable(rides);
      final tp = row.readTableOrNull(trackpoints);
      final entry = ordered.putIfAbsent(
        ride.rideId,
        () => (ride, <Trackpoint>[]),
      );
      if (tp != null) entry.$2.add(tp);
    }
    return ordered.values
        .map((e) => RideWithTrackpoints(ride: e.$1, trackpoints: e.$2))
        .toList();
  }

  Future<int> insert(RidesCompanion ride) =>
      into(rides).insertOnConflictUpdate(ride);

  /// Rides whose row was opened but never stamped with an end time.
  Future<List<Ride>> getUnfinished() =>
      (select(rides)..where((r) => r.endTime.isNull())).get();

  /// Runs [body] as one transaction: its writes commit together and observers
  /// see the result once, never a half-written ride (#141).
  Future<T> inTransaction<T>(Future<T> Function() body) =>
      attachedDatabase.transaction(body);

  Future<void> updateEndTime(int rideId, int endTime) =>
      (update(rides)..where((r) => r.rideId.equals(rideId))).write(
        RidesCompanion(endTime: Value(endTime)),
      );

  /// Writes the denormalized [RideStats] fields + [hasRoute] (see tables.dart)
  /// computed once at ride finalization, so History never recomputes them
  /// from raw trackpoints on every list rebuild.
  Future<void> updateStats(
    int rideId, {
    required double distanceMetres,
    required int durationMs,
    required double avgSpeedKmh,
    required double maxSpeedKmh,
    required bool hasRoute,
    double? ascentM,
    double? descentM,
    int? liftMs,
    int? liftCount,
  }) => (update(rides)..where((r) => r.rideId.equals(rideId))).write(
    RidesCompanion(
      distanceMetres: Value(distanceMetres),
      durationMs: Value(durationMs),
      avgSpeedKmh: Value(avgSpeedKmh),
      maxSpeedKmh: Value(maxSpeedKmh),
      hasRoute: Value(hasRoute),
      ascentM: Value(ascentM),
      descentM: Value(descentM),
      liftMs: Value(liftMs),
      liftCount: Value(liftCount),
    ),
  );

  static const _liftIdChunk = 500;

  /// Sets the lift flag of the trackpoints in [liftIds] and clears it on the
  /// other points of [rideId] (#196).
  Future<void> setLiftFlags(int rideId, Set<int> liftIds) async {
    await (update(trackpoints)..where((t) => t.rideId.equals(rideId))).write(
      const TrackpointsCompanion(isLift: Value(false)),
    );
    // In chunks, so a long lift day stays under SQLite's variable limit.
    final ids = liftIds.toList();
    for (var i = 0; i < ids.length; i += _liftIdChunk) {
      final chunk = ids.sublist(i, min(i + _liftIdChunk, ids.length));
      await (update(
            trackpoints,
          )..where((t) => t.rideId.equals(rideId) & t.trackpointId.isIn(chunk)))
          .write(const TrackpointsCompanion(isLift: Value(true)));
    }
  }

  /// One ride row, or null when it is gone (the "Ride saved" hint, #75).
  Future<Ride?> findById(int rideId) =>
      (select(rides)..where((r) => r.rideId.equals(rideId))).getSingleOrNull();

  Future<void> updateRideDetails(
    int rideId,
    String? description,
    String? comment,
  ) => (update(rides)..where((r) => r.rideId.equals(rideId))).write(
    RidesCompanion(description: Value(description), comment: Value(comment)),
  );

  Future<void> updateRideType(int rideId, String? typ) =>
      (update(rides)..where((r) => r.rideId.equals(rideId))).write(
        RidesCompanion(typ: Value(typ)),
      );

  Future<void> updateFavorite(int rideId, bool isFavorite, int? favoritedAt) =>
      (update(rides)..where((r) => r.rideId.equals(rideId))).write(
        RidesCompanion(
          isFavorite: Value(isFavorite),
          favoritedAt: Value(favoritedAt),
        ),
      );

  /// Links [rideId] to the [originalId] it was recorded following, with the
  /// share of it ridden and the time on it (Spec 20, #79).
  Future<void> updateFollowedRide(
    int rideId,
    int originalId,
    double coverage, {
    int? routeTimeMs,
  }) => (update(rides)..where((r) => r.rideId.equals(rideId))).write(
    RidesCompanion(
      followedRideId: Value(originalId),
      followCoverage: Value(coverage),
      followRouteMs: Value(routeTimeMs),
    ),
  );

  /// How often each original was followed, by its ride id.
  Stream<Map<int, int>> watchFollowCounts() {
    final count = rides.rideId.count();
    final query = selectOnly(rides)
      ..addColumns([rides.followedRideId, count])
      ..where(rides.followedRideId.isNotNull())
      ..groupBy([rides.followedRideId]);
    return query.watch().map(
      (rows) => {
        for (final row in rows)
          row.read(rides.followedRideId)!: row.read(count)!,
      },
    );
  }

  /// The original [rootId] and every ride that followed it; empty once the
  /// original is gone (its follows are unlinked then).
  Stream<List<Ride>> watchRouteGroup(int rootId) =>
      (select(rides)..where(
            (r) => r.rideId.equals(rootId) | r.followedRideId.equals(rootId),
          ))
          .watch()
          .map(
            (group) => group.any((r) => r.rideId == rootId) ? group : const [],
          );

  /// Every followed original with its group size and last ride, most
  /// recently ridden first (the History route filter, Spec 20). Times use
  /// coalesce(date, startTime) like [getRidesInRange].
  Stream<List<FollowedRoute>> watchFollowedRoutes() =>
      customSelect(
        'SELECT o.*, COUNT(*) + 1 AS ride_count, '
        'MAX(MAX(COALESCE(f.date, f.start_time, 0)), '
        'COALESCE(o.date, o.start_time, 0)) AS last_ridden_ms '
        'FROM rides f JOIN rides o ON o.ride_id = f.followed_ride_id '
        'GROUP BY o.ride_id ORDER BY last_ridden_ms DESC',
        readsFrom: {rides},
      ).watch().map(
        (rows) => [
          for (final row in rows)
            FollowedRoute(
              original: rides.map(row.data),
              rideCount: row.read<int>('ride_count'),
              lastRiddenMs: row.read<int>('last_ridden_ms'),
            ),
        ],
      );

  Future<void> deleteById(int rideId) =>
      (delete(rides)..where((r) => r.rideId.equals(rideId))).go();

  Future<void> deleteByIds(List<int> rideIds) =>
      (delete(rides)..where((r) => r.rideId.isIn(rideIds))).go();
}
