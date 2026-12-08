import 'dart:io';

import '../../data/db/ride_with_trackpoints.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/db/app_database.dart' show Ride;
import '../../data/repositories/data_providers.dart';
import '../../domain/activity_type.dart';
import '../../domain/export_selection.dart';
import '../../domain/formatters.dart';
import '../../domain/heading.dart' show LatLng;
import '../../domain/ride_stats.dart';
import '../../domain/ride_title.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/activity_type_ui.dart';
import 'ride_route_file.dart';
import 'ride_routes_zip.dart';
import 'route_file_sharer.dart';
import 'shared_rides_dialogs.dart';

/// A selected ride with its stats, as the History selection holds it.
typedef SelectedRide = ({Ride ride, RideStats stats});

/// Shares the selected rides in one share sheet (#169): one ride as a GPX
/// file, two or more as one ZIP of GPX files. At most [ExportSelection.maxRides] go out; rides that cannot be
/// shared are left out, and when any are, a message lists them with title and
/// details before anything is sent. Returns whether a share sheet was opened.
Future<bool> shareSelectedRides(
  BuildContext context,
  WidgetRef ref, {
  required List<SelectedRide> rides,
  Rect? origin,
  Directory? directory,
}) async {
  // Everything that needs `context` or `ref` is read before the first await.
  final l10n = AppLocalizations.of(context);
  final locale = Localizations.localeOf(context).toLanguageTag();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final trackpoints = ref.read(trackpointRepositoryProvider);
  final sharer = ref.read(routeFileSharerProvider);
  String details(SelectedRide r) => _details(r, l10n, locale);
  String title(SelectedRide r) => rideDisplayTitle(r.ride, locale: locale);

  // Points are loaded only until the limit is reached: the rest is over the
  // limit anyway, and a long selection must not read every ride.
  final loaded = <int, List<LatLng>>{};
  final candidates = <ExportCandidate<SelectedRide>>[];
  try {
    var usable = 0;
    for (final r in rides) {
      var count = 0;
      if (r.ride.hasRoute) {
        if (usable < ExportSelection.maxRides) {
          final points = [
            for (final tp
                in (await trackpoints.getForRide(r.ride.rideId).first)
                    .runPoints)
              (lat: tp.latitude, lng: tp.longitude),
          ];
          loaded[r.ride.rideId] = points;
          count = points.length;
        } else {
          count = ExportSelection.minPoints;
        }
      }
      if (count >= ExportSelection.minPoints) usable++;
      candidates.add((ride: r, pointCount: count));
    }
  } on Object {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.shareRouteFailed)));
    return false;
  }
  final selection = ExportSelection.of(candidates);
  if (!context.mounted) return false;

  if (selection.leavesOut || selection.isEmpty) {
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => ShareSkippedDialog(
        canShare: !selection.isEmpty,
        shareCount: selection.shared.length,
        overLimit: [
          for (final r in selection.overLimit)
            SkippedRide(title(r), details(r)),
        ],
        noRoute: [
          for (final r in selection.noRoute) SkippedRide(title(r), details(r)),
        ],
      ),
    );
    if (go != true || !context.mounted) return false;
  }

  try {
    final folder = directory ?? await getTemporaryDirectory();
    final routes = [
      for (final r in selection.shared)
        (ride: r.ride, points: loaded[r.ride.rideId] ?? const <LatLng>[]),
    ];
    // One ride stays a GPX file; two or more travel as one ZIP.
    final paths = routes.length == 1
        ? [
            await writeRideRouteFileFromPoints(
              ride: routes.single.ride,
              points: routes.single.points,
              directory: folder,
              locale: locale,
            ),
          ]
        : [
            await writeRidesZipFile(
              rides: routes,
              directory: folder,
              locale: locale,
            ),
          ];
    await sharer.shareFiles(paths, origin: origin);
    return true;
  } on Object {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.shareRouteFailed)));
    return false;
  }
}

/// "Longboard · 1,69 km · 27.11.2026": what tells one ride from another.
String _details(SelectedRide r, AppLocalizations l10n, String locale) {
  final type = ActivityType.fromId(r.ride.typ);
  final millis = r.ride.date ?? r.ride.startTime;
  return [
    if (type != null) type.label(l10n),
    formatDistanceKm(r.stats.distanceMetres, locale: locale),
    if (millis != null)
      DateFormat.yMd(
        locale,
      ).format(DateTime.fromMillisecondsSinceEpoch(millis)),
  ].join(' · ');
}
