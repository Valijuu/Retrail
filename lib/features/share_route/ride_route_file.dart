import 'dart:convert';
import '../../data/db/ride_with_trackpoints.dart';
import 'dart:io';

import 'package:intl/intl.dart';

import '../../data/db/app_database.dart' show Ride, Trackpoint;
import '../../data/gpx/gpx_writer.dart';
import '../../domain/activity_type.dart';
import '../../domain/heading.dart' show LatLng;
import '../../domain/ride_title.dart';
import '../../domain/shared_route.dart';

/// The route of [ride] as a shared route: the whole recorded line, never
/// trimmed (#169).
SharedRoute sharedRouteOf(
  Ride ride,
  List<Trackpoint> trackpoints, {
  String? locale,
}) => sharedRouteFromPoints(ride, [
  for (final tp in trackpoints.runPoints) (lat: tp.latitude, lng: tp.longitude),
], locale: locale);

/// [sharedRouteOf] for points that are already read.
SharedRoute sharedRouteFromPoints(
  Ride ride,
  List<LatLng> points, {
  String? locale,
}) => SharedRoute(
  title: rideDisplayTitle(ride, locale: locale),
  activityType: ActivityType.fromId(ride.typ),
  points: points,
);

/// The longest title part of a file name, in characters.
const int _maxFileStemLength = 40;

/// What a file name uses instead of a character that is not a letter or a digit.
const String _fileNameSeparator = '-';

/// Anything that is not a letter or a digit (in any script).
final RegExp _notLetterOrDigit = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// [title] as a safe file name part: cleaned like any title, then only
/// letters and digits joined by `-`, so no path, dot, separator or control
/// character survives, and cut to [_maxFileStemLength]. Empty when nothing
/// usable is left.
String fileStemOf(String? title) {
  final cleaned = SharedRoute.sanitizeTitle(title ?? '')
      .replaceAll(_notLetterOrDigit, _fileNameSeparator)
      .replaceAll(RegExp('^$_fileNameSeparator+|$_fileNameSeparator+\$'), '');
  final cut = String.fromCharCodes(cleaned.runes.take(_maxFileStemLength));
  return cut.replaceAll(RegExp('$_fileNameSeparator+\$'), '');
}

/// The file name of a ride's GPX: its title, when it has one, and its date
/// and time (`Morning-roll-20260616-0830.gpx`). Without a title it starts
/// with `retrail`. The name never holds more than letters, digits and `-`.
String routeFileName(Ride ride) {
  final millis = ride.date ?? ride.startTime ?? 0;
  final stamp = DateFormat(
    'yyyyMMdd-HHmm',
  ).format(DateTime.fromMillisecondsSinceEpoch(millis));
  final stem = fileStemOf(ride.description);
  return '${stem.isEmpty ? 'retrail' : stem}-$stamp.gpx';
}

/// Writes the GPX of [ride] into a new folder in [directory] and returns the
/// file's path.
Future<String> writeRideRouteFile({
  required Ride ride,
  required List<Trackpoint> trackpoints,
  required Directory directory,
  String? locale,
}) => writeRideRouteFileFromPoints(
  ride: ride,
  points: [
    for (final tp in trackpoints.runPoints)
      (lat: tp.latitude, lng: tp.longitude),
  ],
  directory: directory,
  locale: locale,
);

/// [writeRideRouteFile] for points that are already read.
Future<String> writeRideRouteFileFromPoints({
  required Ride ride,
  required List<LatLng> points,
  required Directory directory,
  String? locale,
}) async {
  // Its own folder per export: two rides with the same title in the same
  // minute never share a path while a share target still reads the first.
  final folder = await Directory(
    '${directory.path}/route_${_exportCounter++}_${DateTime.now().microsecondsSinceEpoch}',
  ).create(recursive: true);
  final file = File('${folder.path}/${routeFileName(ride)}');
  await file.writeAsBytes(
    utf8.encode(writeGpx(sharedRouteFromPoints(ride, points, locale: locale))),
    flush: true,
  );
  return file.path;
}

/// Makes the folders of one batch differ even within one microsecond.
int _exportCounter = 0;
