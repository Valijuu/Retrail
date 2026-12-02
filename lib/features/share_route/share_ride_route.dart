import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/db/app_database.dart' show Ride, Trackpoint;
import '../../l10n/app_localizations.dart';
import 'ride_route_file.dart';
import 'route_file_sharer.dart';

/// Writes [ride]'s route as a GPX file and opens the system share sheet
/// (#169). A failure shows a message; nothing is sent by the app itself.
Future<void> shareRideRoute(
  BuildContext context,
  WidgetRef ref, {
  required Ride ride,
  required List<Trackpoint> trackpoints,
  Rect? origin,
  Directory? directory,
}) async {
  // Everything that needs `context` or `ref` is read before the first await.
  final l10n = AppLocalizations.of(context);
  final locale = Localizations.localeOf(context).toLanguageTag();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final sharer = ref.read(routeFileSharerProvider);
  try {
    final path = await writeRideRouteFile(
      ride: ride,
      trackpoints: trackpoints,
      directory: directory ?? await getTemporaryDirectory(),
      locale: locale,
    );
    await sharer.shareFiles([path], origin: origin);
  } on Object {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.shareRouteFailed)));
  }
}
