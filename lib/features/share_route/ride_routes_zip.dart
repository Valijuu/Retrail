import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:intl/intl.dart';

import '../../data/db/app_database.dart' show Ride;
import '../../data/gpx/gpx_reader.dart' show maxGpxBytes;
import '../../data/gpx/gpx_writer.dart';
import '../../data/gpx/zip_reader.dart' show maxZipTotalBytes;
import '../../data/gpx/zip_writer.dart';
import '../../domain/heading.dart' show LatLng;
import 'ride_route_file.dart';

/// A ride with the points of its route, ready to go into a ZIP.
typedef RideRoute = ({Ride ride, List<LatLng> points});

/// Writes the GPX files of [rides] as one ZIP into a new folder in [directory]
/// and returns the archive's path (#169). The GPX text and the compression run
/// in another isolate, so 20 long rides never freeze the screen.
Future<String> writeRidesZipFile({
  required List<RideRoute> rides,
  required Directory directory,
  String? locale,
}) async {
  // Only plain data crosses to the isolate: names and routes.
  final named = [
    for (final r in rides)
      (
        name: routeFileName(r.ride),
        route: sharedRouteFromPoints(r.ride, r.points, locale: locale),
      ),
  ];
  final zip = await Isolate.run(() {
    final files = [
      for (final n in named)
        (name: n.name, bytes: utf8.encode(writeGpx(n.route))),
    ];
    // What the import would refuse is not sent: its limits are the writer's.
    final raw = files.fold<int>(0, (sum, f) => sum + f.bytes.length);
    if (raw > maxZipTotalBytes) throw const _ZipTooLargeToShare();
    final zip = writeZip(files);
    if (zip.length > maxGpxBytes) throw const _ZipTooLargeToShare();
    return zip;
  });
  final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
  final folder = await Directory(
    '${directory.path}/route_${DateTime.now().microsecondsSinceEpoch}',
  ).create(recursive: true);
  final file = File('${folder.path}/retrail-routes-$stamp.zip');
  await file.writeAsBytes(zip, flush: true);
  return file.path;
}

/// The archive would be over what the import accepts.
class _ZipTooLargeToShare implements Exception {
  const _ZipTooLargeToShare();
}
