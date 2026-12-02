import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/data/gpx/zip_reader.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/features/share_route/ride_routes_zip.dart';

Ride _ride(int id, {String title = 'Same title'}) => Ride(
  rideId: id,
  description: title,
  typ: 'LONGBOARD',
  startTime: DateTime(2026, 6, 16, 8, 30).millisecondsSinceEpoch,
  endTime: null,
  date: DateTime(2026, 6, 16, 8, 30).millisecondsSinceEpoch,
  comment: null,
  isFavorite: false,
  favoritedAt: null,
  hasRoute: true,
);

List<LatLng> _line(int n) => [
  for (var i = 0; i < n; i++) (lat: 48 + i * 1e-6, lng: 11 + i * 1e-6),
];

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('retrail_rz_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'rides with the same title and minute all end up in the archive',
    () async {
      final path = await writeRidesZipFile(
        rides: [
          (ride: _ride(1), points: _line(10)),
          (ride: _ride(2), points: _line(20)),
        ],
        directory: dir,
      );
      final reads = readZipRoutes(File(path).readAsBytesSync());
      expect(
        [for (final r in reads) (r as GpxRoute).route.points.length],
        [10, 20],
      );
      expect(path, endsWith('.zip'));
    },
  );

  test('a set the import would refuse is not written', () async {
    // Two rides of about 32 MB of GPX each are over the 60 MB the import takes.
    await expectLater(
      writeRidesZipFile(
        rides: [
          (ride: _ride(1), points: _line(800000)),
          (ride: _ride(2), points: _line(800000)),
        ],
        directory: dir,
      ),
      throwsA(anything),
    );
    expect(dir.listSync(), isEmpty);
  });
}
