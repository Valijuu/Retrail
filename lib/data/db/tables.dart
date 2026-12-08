import 'package:drift/drift.dart';

/// Mirrors the original Room `rides` table (entity `Ride`).
@DataClassName('Ride')
class Rides extends Table {
  IntColumn get rideId => integer().autoIncrement()();
  TextColumn get description => text().nullable()();
  TextColumn get typ => text().nullable()();
  IntColumn get startTime => integer().nullable()();
  IntColumn get endTime => integer().nullable()();
  IntColumn get date => integer().nullable()();
  TextColumn get comment => text().nullable()();
  BoolColumn get isFavorite =>
      boolean().named('is_favorite').withDefault(const Constant(false))();
  IntColumn get favoritedAt => integer().named('favorited_at').nullable()();

  // Denormalized [RideStats] fields (lib/domain/ride_stats.dart), written once
  // at ride finalization (RideRepository.updateEndTime) instead of recomputed
  // from the full trackpoint list on every History list rebuild. Null means
  // "not yet computed" (an in-progress ride, or a pre-migration row before
  // the v2 backfill runs) — callers fall back to computeRideStats in that case.
  RealColumn get distanceMetres => real().named('distance_metres').nullable()();
  IntColumn get durationMs => integer().named('duration_ms').nullable()();
  RealColumn get avgSpeedKmh => real().named('avg_speed_kmh').nullable()();
  RealColumn get maxSpeedKmh => real().named('max_speed_kmh').nullable()();

  // Whether this ride has any recorded trackpoints, written once at
  // finalization alongside the stats above (see RideRepository.updateEndTime).
  // Lets the History list (RideDao.getRidesInRange) decide whether a card has
  // a route to preview/navigate to WITHOUT joining trackpoints for every
  // visible ride on every rebuild — see issue #21. Defaults false; an
  // in-progress ride (no endTime yet) reads as routeless until finalized.
  BoolColumn get hasRoute =>
      boolean().named('has_route').withDefault(const Constant(false))();

  // Spec 20: the original ride this one was recorded while following (always
  // the first ride of the route group — a follow of a follow points at its
  // original). Deleting the original clears it, so its follows stay as
  // ordinary rides.
  IntColumn get followedRideId => integer()
      .named('followed_ride_id')
      .nullable()
      .references(Rides, #rideId, onDelete: KeyAction.setNull)();

  // Share of the original ridden (followCoverage, 0–1) when this ride was
  // saved; null on a ride that followed nothing.
  RealColumn get followCoverage => real().named('follow_coverage').nullable()();

  // Recorded time on the followed route (join → last progress, pauses
  // excluded, #79) — what the route group's best time compares; null on a
  // ride that followed nothing.
  IntColumn get followRouteMs =>
      integer().named('follow_route_ms').nullable()();

  // Total climb and drop in metres (ElevationGain, #97), written once at
  // finalization like the stats above. Null on a ride without altitude data
  // and on every ride recorded before schema v6.
  RealColumn get ascentM => real().named('ascent_m').nullable()();
  RealColumn get descentM => real().named('descent_m').nullable()();

  // Time on lifts and number of lifts of a ski or snowboard ride (#196),
  // written once at finalization like the stats above. Null on a ride without
  // lift detection and on every ride recorded before schema v11.
  IntColumn get liftMs => integer().named('lift_ms').nullable()();
  IntColumn get liftCount => integer().named('lift_count').nullable()();
}

/// Mirrors the original Room `trackpoints` table (entity `Trackpoint`).
/// `rideId` is a foreign key onto [Rides] with ON DELETE CASCADE.
@DataClassName('Trackpoint')
@TableIndex(name: 'trackpoints_ride_id', columns: {#rideId})
class Trackpoints extends Table {
  IntColumn get trackpointId => integer().autoIncrement()();
  IntColumn get rideId =>
      integer().references(Rides, #rideId, onDelete: KeyAction.cascade)();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  IntColumn get timestamp => integer()();
  RealColumn get speed => real().nullable()();

  // Recorded altitude in metres (#97); null when the platform gave no valid one.
  RealColumn get altitude => real().nullable()();

  // Whether the point was recorded on a lift (#196); false on every other
  // point and on every point recorded before schema v11.
  BoolColumn get isLift =>
      boolean().named('is_lift').withDefault(const Constant(false))();
}

/// The simplified route of one ride for the History map overview (#96,
/// ADR 0001): an encoded polyline and its bounding box. A separate table, so
/// ride list queries never load the polyline text. Deleted with its ride.
@DataClassName('RideOutlineRow')
class RideOutlines extends Table {
  IntColumn get rideId =>
      integer().references(Rides, #rideId, onDelete: KeyAction.cascade)();
  TextColumn get polyline => text()();
  RealColumn get south => real()();
  RealColumn get west => real()();
  RealColumn get north => real()();
  RealColumn get east => real()();

  /// Raised on every rewrite of the row, so the in-memory outline cache sees
  /// a changed outline without reading the polyline again (#111).
  IntColumn get revision => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {rideId};
}

/// A route someone shared and the rider saved (#169, ADR 0003): not a ride, so
/// it never counts in History, the stats or the map. The points are the bytes
/// of `RoutePointsCodec`; the fingerprint spots the same route saved twice.
@DataClassName('SavedRouteRow')
class SavedRoutes extends Table {
  IntColumn get savedRouteId =>
      integer().named('saved_route_id').autoIncrement()();
  TextColumn get title => text()();

  /// The stored id of an `ActivityType`.
  TextColumn get typ => text()();
  BlobColumn get points => blob()();
  IntColumn get pointCount => integer().named('point_count')();
  RealColumn get distanceM => real().named('distance_m')();
  TextColumn get fingerprint => text().unique()();
  IntColumn get savedAt => integer().named('saved_at')();
}
