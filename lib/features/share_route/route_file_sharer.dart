import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a file to the system share sheet. A seam so tests need no platform.
abstract interface class RouteFileSharer {
  /// Opens one share sheet for all the files in [paths]; [origin] anchors the
  /// popover on an iPad.
  Future<void> shareFiles(List<String> paths, {Rect? origin});
}

/// The share sheet of the platform (`share_plus`). Nothing is sent by the app
/// itself; the rider picks the target.
class SystemRouteFileSharer implements RouteFileSharer {
  const SystemRouteFileSharer();

  @override
  Future<void> shareFiles(List<String> paths, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [for (final path in paths) XFile(path)],
        sharePositionOrigin: origin,
      ),
    );
  }
}

final routeFileSharerProvider = Provider<RouteFileSharer>(
  (ref) => const SystemRouteFileSharer(),
);
