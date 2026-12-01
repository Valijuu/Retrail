import 'dart:io';

import '../../data/gpx/gpx_reader.dart';
import 'incoming_route_file.dart';

/// Reads the route in [file], then cleans up: a copy in the cache is deleted
/// and [source] is told the file is done. An unreadable file reads as not a
/// GPX file. Never throws (#169).
Future<GpxRead> readIncomingRoute(
  IncomingRouteFile file,
  IncomingFileSource source,
) async {
  final io = File(file.path);
  try {
    return await readGpxStream(io.openRead());
  } on FileSystemException {
    return const GpxRejected(GpxFailure.notGpx);
  } finally {
    if (file.isLocalCopy) {
      try {
        await io.delete();
      } on FileSystemException {
        // The cache is cleaned by the system anyway.
      }
    }
    await source.release();
  }
}
