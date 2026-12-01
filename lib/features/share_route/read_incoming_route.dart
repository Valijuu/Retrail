import 'dart:io';

import '../../data/gpx/gpx_reader.dart';
import 'incoming_route_file.dart' show IncomingRouteFile;

/// Reads the route in [file], then deletes it when it is a copy in the cache.
/// An unreadable file reads as not a GPX file. Never throws (#169).
Future<GpxRead> readIncomingRoute(IncomingRouteFile file) async {
  final io = File(file.path);
  try {
    return await readGpxStream(io.openRead());
  } on FileSystemException {
    return const GpxRejected(GpxFailure.notGpx);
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
