import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../domain/distance_calculator.dart';
import '../../domain/ride_stats.dart';
import 'outline_dao.dart';
import 'ride_dao.dart';
import 'ride_with_trackpoints.dart';
import 'saved_route_dao.dart';
import 'tables.dart';
import 'trackpoint_dao.dart';

part 'app_database.g.dart';

/// Retrail's local SQLite database (Drift). Clean install — schema version 1;
/// the original Room 3→4→5 migrations don't apply (no data migration), so
/// `is_favorite` / `favorited_at` exist from the start.
@DriftDatabase(
  tables: [Rides, Trackpoints, RideOutlines, SavedRoutes],
  daos: [RideDao, TrackpointDao, OutlineDao, SavedRouteDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// In-memory database for tests.
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // v2: denormalized RideStats columns (see tables.dart) — computed
        // once at ride-finalization from here on (RideRepository.
        // updateEndTime), instead of recomputed from the full trackpoint
        // list on every History rebuild.
        await m.addColumn(rides, rides.distanceMetres);
        await m.addColumn(rides, rides.durationMs);
        await m.addColumn(rides, rides.avgSpeedKmh);
        await m.addColumn(rides, rides.maxSpeedKmh);
      }
      if (from < 3) {
        // v3: has_route — lets the History list query rides without
        // joining trackpoints (see issue #21).
        await m.addColumn(rides, rides.hasRoute);
      }
      if (from < 3) {
        // Backfill existing rows so old rides get the same fast path
        // immediately rather than falling back to computeRideStats /
        // showing "no route" forever. Harmless to redo the v2 stats math
        // here too on a hypothetical v2 install — same source data, same
        // (idempotent) result.
        await _backfillStatsAndRoute(this);
      }
      if (from < 4) {
        // v4: rides recorded while following another one link to it
        // (Spec 20). Nullable, so existing rides stay unlinked.
        await m.addColumn(rides, rides.followedRideId);
        await m.addColumn(rides, rides.followCoverage);
      }
      if (from < 5) {
        // v5: the time on the followed route, for a fair best time (#79).
        await m.addColumn(rides, rides.followRouteMs);
      }
      if (from < 6) {
        // v6: altitude per trackpoint and ascent/descent per ride (#97).
        // Older rides stay null: there is no source for their altitude.
        await m.addColumn(trackpoints, trackpoints.altitude);
        await m.addColumn(rides, rides.ascentM);
        await m.addColumn(rides, rides.descentM);
      }
      if (from < 7) {
        // v7: simplified ride geometry for the History map (#96). Filled in
        // the background for rides recorded before (OutlineRepository).
        await m.createTable(rideOutlines);
      }
      if (from == 7) {
        // v8: a revision per outline row (#111). A table created above at v8
        // already has the column.
        await m.addColumn(rideOutlines, rideOutlines.revision);
      }
      if (from < 9) {
        // v9: a ride with one point now has an outline (#136). Rides that were
        // marked as having none are filled again by OutlineRepository.
        await customStatement("DELETE FROM ride_outlines WHERE polyline = ''");
      }
      if (from < 10) {
        // v10: routes other riders shared and this rider saved (#169).
        await m.createTable(savedRoutes);
      }
      if (from < 11) {
        // v11: lift detection on ski and snowboard rides (#196). Fixed SQL, so
        // the step only uses the columns of its own version (#139); a column
        // that already exists is left alone.
        if (!await _hasColumn('trackpoints', 'is_lift')) {
          await customStatement(
            'ALTER TABLE trackpoints ADD COLUMN is_lift INTEGER NOT NULL '
            'DEFAULT 0 CHECK (is_lift IN (0, 1))',
          );
        }
        if (!await _hasColumn('rides', 'lift_ms')) {
          await customStatement('ALTER TABLE rides ADD COLUMN lift_ms INTEGER');
        }
        if (!await _hasColumn('rides', 'lift_count')) {
          await customStatement(
            'ALTER TABLE rides ADD COLUMN lift_count INTEGER',
          );
        }
      }
    },
    beforeOpen: (details) async {
      // Required for the trackpoints → rides ON DELETE CASCADE to fire.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // Whether [table] has [column]; both are fixed names, the query binds them.
  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect(
      'SELECT 1 FROM pragma_table_info(?) WHERE name = ?',
      variables: [Variable.withString(table), Variable.withString(column)],
    ).get();
    return rows.isNotEmpty;
  }
}

/// Computes and stores [RideStats] + [hasRoute] for every existing ride,
/// once, as part of the v3 migration. Reuses [computeRideStats] so the
/// backfilled values are what the app already displayed.
///
/// It runs inside the upgrade, so it reads and writes with fixed SQL over the
/// columns that exist at v3 only: the DAOs select today's columns, which an old
/// file does not have yet (#139).
Future<void> _backfillStatsAndRoute(AppDatabase db) async {
  const calc = HaversineDistanceCalculator();
  final rides = await db
      .customSelect('SELECT ride_id, start_time, end_time FROM rides')
      .get();
  for (final row in rides) {
    final rideId = row.read<int>('ride_id');
    final points = await db
        .customSelect(
          'SELECT trackpoint_id, latitude, longitude, timestamp, speed '
          'FROM trackpoints WHERE ride_id = ? ORDER BY trackpoint_id',
          variables: [Variable.withInt(rideId)],
        )
        .get();
    final rwt = RideWithTrackpoints(
      ride: Ride(
        rideId: rideId,
        startTime: row.readNullable<int>('start_time'),
        endTime: row.readNullable<int>('end_time'),
        isFavorite: false,
        hasRoute: false,
      ),
      trackpoints: [
        for (final p in points)
          Trackpoint(
            isLift: false,
            trackpointId: p.read<int>('trackpoint_id'),
            rideId: rideId,
            latitude: p.read<double>('latitude'),
            longitude: p.read<double>('longitude'),
            timestamp: p.read<int>('timestamp'),
            speed: p.readNullable<double>('speed'),
          ),
      ],
    );
    final stats = computeRideStats(rwt, calc);
    await db.customUpdate(
      'UPDATE rides SET distance_metres = ?, duration_ms = ?, '
      'avg_speed_kmh = ?, max_speed_kmh = ?, has_route = ? WHERE ride_id = ?',
      variables: [
        Variable.withReal(stats.distanceMetres),
        Variable.withInt(stats.durationMs),
        Variable.withReal(stats.avgSpeedKmh),
        Variable.withReal(stats.maxSpeedKmh),
        Variable.withBool(points.isNotEmpty),
        Variable.withInt(rideId),
      ],
    );
  }
}
