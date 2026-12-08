import '../data/db/app_database.dart' show Ride;
import 'ride_stats.dart';

const _metresPerKilometre = 1000.0;
const _millisPerSecond = 1000;
const _millisPerHour = 3600000.0;

/// Aggregated stats for a set of rides (the "This week"/day/year hero card).
/// Mirrors the original Kotlin `WeeklyStats`.
class WeeklyStats {
  const WeeklyStats({
    required this.totalKm,
    required this.rideCount,
    required this.avgSpeedKmh,
    required this.totalDurationSeconds,
  });

  const WeeklyStats.zero()
    : totalKm = 0.0,
      rideCount = 0,
      avgSpeedKmh = 0.0,
      totalDurationSeconds = 0;

  final double totalKm;
  final int rideCount;
  final double avgSpeedKmh;
  final int totalDurationSeconds;
}

/// Aggregates the values stored with each ride into [WeeklyStats], never
/// reading trackpoints (#198). A ride without stored values adds its
/// start-to-end duration and no distance. Empty input → all zeros.
WeeklyStats aggregateStats(List<Ride> rides) {
  final stats = rides
      .map((r) => storedRideStats(r) ?? statsWithoutTrackpoints(r))
      .toList();
  final totalDistanceMetres = stats.fold<double>(
    0.0,
    (sum, s) => sum + s.distanceMetres,
  );
  final totalDurationMs = stats.fold<int>(0, (sum, s) => sum + s.durationMs);
  final totalKm = totalDistanceMetres / _metresPerKilometre;

  return WeeklyStats(
    totalKm: totalKm,
    rideCount: rides.length,
    avgSpeedKmh: totalDurationMs > 0
        ? totalKm / (totalDurationMs / _millisPerHour)
        : 0.0,
    totalDurationSeconds: totalDurationMs ~/ _millisPerSecond,
  );
}
