import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/stats_aggregation.dart';

import 'domain_test_helpers.dart';

void main() {
  test('empty input → all zeros', () {
    final w = aggregateStats([]);
    expect(w.totalKm, 0);
    expect(w.rideCount, 0);
    expect(w.avgSpeedKmh, 0);
    expect(w.totalDurationSeconds, 0);
  });

  test('sums the stored distance and duration across rides', () {
    final r1 = buildRide(
      distanceMetres: 200,
      durationMs: 3600000,
      avgSpeedKmh: 0.2,
      maxSpeedKmh: 1,
    );
    final r2 = buildRide(
      distanceMetres: 100,
      durationMs: 3600000,
      avgSpeedKmh: 0.1,
      maxSpeedKmh: 1,
    );

    final w = aggregateStats([r1, r2]);
    expect(w.rideCount, 2);
    expect(w.totalKm, closeTo(0.3, 1e-9));
    expect(w.totalDurationSeconds, 7200);
    expect(w.avgSpeedKmh, closeTo(0.15, 1e-9));
  });

  test('a ride without stored values adds its duration and no distance', () {
    final w = aggregateStats([buildRide(startTime: 0, endTime: 1800000)]);
    expect(w.totalKm, 0);
    expect(w.totalDurationSeconds, 1800);
    expect(w.rideCount, 1);
  });

  test('the average leaves out each ride\'s lift time (#196)', () {
    // 10 km in 2 h of which 1 h was on lifts: 10 km/h, not 5 km/h.
    final ski = buildRide(
      distanceMetres: 10000,
      durationMs: 7200000,
      avgSpeedKmh: 10,
      maxSpeedKmh: 40,
      liftMs: 3600000,
    );
    final w = aggregateStats([ski]);
    expect(w.totalDurationSeconds, 7200);
    expect(w.avgSpeedKmh, closeTo(10, 1e-9));
    expect(w.avgSpeedKmh, closeTo(ski.avgSpeedKmh!, 1e-9));
  });
}
