import 'package:drift/drift.dart' show Value;

import '../../domain/distance_calculator.dart';
import '../../domain/elevation.dart';
import '../../domain/lift_segmenter.dart';
import '../../domain/ride_stats.dart';
import '../db/app_database.dart';
import '../db/followed_route.dart';
import '../db/ride_dao.dart';
import '../db/ride_with_trackpoints.dart';
import 'outline_repository.dart';

/// Returns "now" in epoch milliseconds. Injectable so the favorite timestamp is
/// deterministic in tests (the original used `System.currentTimeMillis()`).
typedef NowMs = int Function();

int _systemNow() => DateTime.now().millisecondsSinceEpoch;

/// Thin wrapper over [RideDao], mirroring the original Kotlin `RideRepository`.
class RideRepository {
  RideRepository(
    this._dao, {
    NowMs? now,
    DistanceCalculator? calc,
    this._outlines,
  }) : _now = now ?? _systemNow,
       _calc = calc ?? const HaversineDistanceCalculator();

  final RideDao _dao;
  final OutlineRepository? _outlines;
  final NowMs _now;
  final DistanceCalculator _calc;

  Stream<List<Ride>> getAllRides() => _dao.getAll();

  /// Whether any ride is stored at all (see [RideDao.watchHasRides]).
  Stream<bool> watchHasRides() => _dao.watchHasRides();

  Stream<List<RideWithTrackpoints>> getAllRidesWithTrackpoints() =>
      _dao.getAllRidesWithTrackpoints();

  Stream<List<RideWithTrackpoints>> getRidesWithTrackpointsBetween(
    int weekStartMs,
    int weekEndMs,
  ) => _dao.getRidesWithTrackpointsBetween(weekStartMs, weekEndMs);

  /// Drives the History list — rides only, no trackpoints join (see
  /// issue #21 / [RideDao.getRidesInRange]).
  Stream<List<Ride>> getRidesInRange({int? startMs, int? endMs}) =>
      _dao.getRidesInRange(startMs: startMs, endMs: endMs);

  /// Opens a ride row at recording start and returns its id. Takes plain
  /// values so callers (the tracker) never touch Drift's companion types.
  Future<int> startRide({String? activityTypeId, required int startedAtMs}) =>
      _dao.insert(
        RidesCompanion.insert(
          typ: Value(activityTypeId),
          startTime: Value(startedAtMs),
          date: Value(startedAtMs),
        ),
      );

  /// Stamps the end time AND caches [RideStats] + hasRoute onto the row
  /// (distance, duration, avg/max speed, whether it has any trackpoints) —
  /// computed once here via [computeRideStats], so History reads them
  /// straight off the row instead of recomputing a full Haversine sum (and
  /// joining every trackpoint) on every list rebuild. A ride with no
  /// trackpoints yet (the finalize-race edge case in RideTracker) still gets
  /// a zeroed stats row rather than staying null forever. The ascent and
  /// descent come from the trackpoint altitudes ([ElevationGain.of]) and stay
  /// null for a ride without altitude data (#97).
  Future<void> updateEndTime(int rideId, int endTime) async {
    // One transaction: a crash or a failing write in between must not leave a
    // finished ride without its stats (#141).
    final rwt = await _dao.inTransaction(() async {
      await _dao.updateEndTime(rideId, endTime);
      final read = await _dao.getRideWithTrackpointsById(rideId).first;
      if (read == null) return null;
      // Lift flags are cleaned up once the whole ride is known (#196).
      // In time order: the clean-up reads stretches along the ride, and the
      // join gives no order of its own.
      final ordered = [...read.trackpoints]
        ..sort(
          (a, b) => a.timestamp != b.timestamp
              ? a.timestamp.compareTo(b.timestamp)
              : a.trackpointId.compareTo(b.trackpointId),
        );
      final lifts = LiftSegmenter.cleanRide(ordered);
      final rwt = RideWithTrackpoints(
        ride: read.ride.copyWith(
          liftMs: Value(lifts.liftMs),
          liftCount: Value(lifts.liftCount),
        ),
        trackpoints: lifts.trackpoints,
      );
      if (read.trackpoints.any((tp) => tp.isLift)) {
        await _dao.setLiftFlags(rideId, {
          for (final tp in rwt.trackpoints)
            if (tp.isLift) tp.trackpointId,
        });
      }
      final stats = computeRideStats(rwt, _calc);
      final elevation = ElevationGain.outsideLifts(
        [for (final tp in rwt.trackpoints) tp.altitude],
        [for (final tp in rwt.trackpoints) tp.isLift],
      );
      await _dao.updateStats(
        rideId,
        distanceMetres: stats.distanceMetres,
        durationMs: stats.durationMs,
        avgSpeedKmh: stats.avgSpeedKmh,
        maxSpeedKmh: stats.maxSpeedKmh,
        hasRoute: rwt.trackpoints.isNotEmpty,
        ascentM: elevation?.ascent,
        descentM: elevation?.descent,
        liftMs: rwt.ride.liftMs,
        liftCount: rwt.ride.liftCount,
      );
      return rwt;
    });
    if (rwt == null) return;
    // The outline is derived data: if it cannot be stored now, the background
    // fill (OutlineRepository.fillNext) makes it later, the ride is saved.
    try {
      await _outlines?.save(rideId, [
        for (final tp in rwt.trackpoints)
          if (!tp.isLift) (lat: tp.latitude, lng: tp.longitude),
      ]);
    } on Object {
      // Left to the background fill.
    }
  }

  Future<void> updateRideDetails(
    int rideId,
    String? description,
    String? comment,
  ) => _dao.updateRideDetails(rideId, description, comment);

  Future<void> updateRideType(int rideId, String? typ) =>
      _dao.updateRideType(rideId, typ);

  Future<Ride?> findById(int rideId) => _dao.findById(rideId);

  /// Sets/clears the favorite flag, stamping `favoritedAt` with "now" when
  /// favoriting and clearing it when un-favoriting (so the home screen can sort
  /// recent favorites by when they were hearted).
  Future<void> updateFavorite(int rideId, bool isFavorite) =>
      _dao.updateFavorite(rideId, isFavorite, isFavorite ? _now() : null);

  /// Repairs rides left open by a recording that never ended — the process
  /// was killed mid-ride (OS, force-stop, reinstall), so no stop ever stamped
  /// an endTime (issue #26). Those rows were invisible in every list (which
  /// only show finished rides) yet still counted in Home's stats. Call only
  /// while no ride can be recording, i.e. at app start: a ride with
  /// trackpoints is closed at its last fix (keeping what was recorded), one
  /// without any is deleted — there is nothing to keep.
  Future<void> finalizeUnfinishedRides() async {
    for (final ride in await _dao.getUnfinished()) {
      final rwt = await _dao.getRideWithTrackpointsById(ride.rideId).first;
      final points = rwt?.trackpoints ?? const [];
      if (points.isEmpty) {
        await _dao.deleteById(ride.rideId);
      } else {
        final lastFix = points
            .map((tp) => tp.timestamp)
            .reduce((a, b) => a > b ? a : b);
        await updateEndTime(ride.rideId, lastFix);
      }
    }
  }

  /// Links [rideId] to the original it was recorded following, with the
  /// share of that route ridden and the time on it (Spec 20, #79).
  Future<void> setFollowedRide(
    int rideId, {
    required int originalId,
    required double coverage,
    int? routeTimeMs,
  }) => _dao.updateFollowedRide(
    rideId,
    originalId,
    coverage,
    routeTimeMs: routeTimeMs,
  );

  /// How often each original was followed, by its ride id.
  Stream<Map<int, int>> watchFollowCounts() => _dao.watchFollowCounts();

  /// The original [rootId] and its follows; empty once it is gone.
  Stream<List<Ride>> watchRouteGroup(int rootId) =>
      _dao.watchRouteGroup(rootId);

  /// The route group of [rootId] with every ride's trackpoints in recorded
  /// order, read once: the rides a best ride is chosen from (#166). Empty when
  /// [rootId] is gone.
  Future<List<RideWithTrackpoints>> routeGroupWithTrackpoints(
    int rootId,
  ) async {
    final group = await _dao.watchRouteGroup(rootId).first;
    final out = <RideWithTrackpoints>[];
    for (final ride in group) {
      final withPoints = await _dao
          .getRideWithTrackpointsById(ride.rideId)
          .first;
      if (withPoints == null) continue;
      final points = [...withPoints.trackpoints]
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      out.add(RideWithTrackpoints(ride: withPoints.ride, trackpoints: points));
    }
    return out;
  }

  /// Every followed original, most recently ridden first.
  Stream<List<FollowedRoute>> watchFollowedRoutes() =>
      _dao.watchFollowedRoutes();

  Future<void> deleteById(int rideId) => _dao.deleteById(rideId);

  Future<void> deleteByIds(List<int> rideIds) => _dao.deleteByIds(rideIds);
}
