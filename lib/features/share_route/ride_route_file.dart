import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';

import '../../data/db/app_database.dart' show Ride, Trackpoint;
import '../../data/gpx/gpx_writer.dart';
import '../../domain/activity_type.dart';
import '../../domain/ride_title.dart';
import '../../domain/shared_route.dart';

/// A ride can be shared when its route has at least this many points.
const int minSharePoints = SharedRoute.minPoints;

/// The route of [ride] as a shared route: the whole recorded line, never
/// trimmed (#169).
SharedRoute sharedRouteOf(
  Ride ride,
  List<Trackpoint> trackpoints, {
  String? locale,
}) => SharedRoute(
  title: rideDisplayTitle(ride, locale: locale),
  activityType: ActivityType.fromId(ride.typ),
  points: [for (final tp in trackpoints) (lat: tp.latitude, lng: tp.longitude)],
);

/// The file name of a ride's GPX: made from the ride's date and time only,
/// never from its title.
String routeFileName(Ride ride) {
  final millis = ride.date ?? ride.startTime ?? 0;
  final stamp = DateFormat(
    'yyyyMMdd-HHmm',
  ).format(DateTime.fromMillisecondsSinceEpoch(millis));
  return 'retrail-$stamp.gpx';
}

/// Writes the GPX of [ride] into [directory] and returns the file's path.
Future<String> writeRideRouteFile({
  required Ride ride,
  required List<Trackpoint> trackpoints,
  required Directory directory,
  String? locale,
}) async {
  final file = File('${directory.path}/${routeFileName(ride)}');
  await file.writeAsBytes(
    utf8.encode(writeGpx(sharedRouteOf(ride, trackpoints, locale: locale))),
    flush: true,
  );
  return file.path;
}
