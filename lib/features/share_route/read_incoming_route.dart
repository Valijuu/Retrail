import 'dart:io';

import '../../data/gpx/gpx_reader.dart';
import '../../data/gpx/route_file_reader.dart';
import 'incoming_route_file.dart' show IncomingRouteFile;

/// Reads the routes in [file] (one, or several from a ZIP), then deletes it
/// when it is a copy in the cache. Anything that goes wrong while reading
/// reads as not a GPX file. Never throws (#169).
Future<List<GpxRead>> readIncomingRoute(IncomingRouteFile file) async {
  final io = File(file.path);
  try {
    return await readRouteFile(io.openRead());
  } on Object {
    // Unreadable (gone, no access, a broken stream): never a crash, and the
    // files behind it still get their turn.
    return const [GpxRejected(GpxFailure.notGpx)];
  } finally {
    await deleteCopy(file);
  }
}

/// Deletes [file] when it is a copy in the cache; a file opened in place is
/// never touched.
Future<void> deleteCopy(IncomingRouteFile file) async {
  if (!file.isLocalCopy) return;
  try {
    await File(file.path).delete();
  } on FileSystemException {
    // Already gone, or the system cleans the cache anyway.
  }
}
