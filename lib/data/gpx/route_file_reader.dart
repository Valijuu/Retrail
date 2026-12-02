import 'dart:isolate';
import 'dart:typed_data';

import 'gpx_reader.dart';
import 'zip_reader.dart';

/// Reads a file of routes from [chunks] (#169): one GPX file, or a ZIP archive
/// of them (the bytes decide, never a name). Stops at [maxGpxBytes] before
/// anything is parsed. The parsing and inflating run in another isolate, so a
/// large or hostile file never freezes the screen. One result per route file;
/// never throws.
Future<List<GpxRead>> readRouteFile(Stream<List<int>> chunks) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in chunks) {
    bytes.add(chunk);
    if (bytes.length > maxGpxBytes) {
      return const [GpxRejected(GpxFailure.tooLarge)];
    }
  }
  final data = bytes.takeBytes();
  return Isolate.run(
    () => looksLikeZip(data) ? readZipRoutes(data) : [readGpxBytes(data)],
  );
}
