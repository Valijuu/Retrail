import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart' show Ride, Trackpoint;
import '../../data/db/followed_route.dart' show RouteRoot;
import '../../data/db/ride_with_trackpoints.dart';
import '../../data/repositories/data_providers.dart';
import '../../domain/export_selection.dart';
import '../../domain/ride_stats.dart';
import '../../l10n/app_localizations.dart';
import '../follow/follow_route_launcher.dart';
import '../share_route/share_ride_route.dart';
import 'history_items.dart';
import 'history_providers.dart';
import 'history_screen.dart';
import 'ride_detail_dialog.dart';
import 'route_group_providers.dart';
import 'widgets/route_group_sheet.dart';

/// What a History ride opens: its detail, its route group's comparison and
/// "Follow route" (Specs 17, 20).
mixin HistoryRideActions on ConsumerState<HistoryScreen> {
  /// Fetches this ride's trackpoints on demand — the list itself doesn't have
  /// them (issue #21) — then opens the read-only detail dialog.
  Future<void> openDetail(RideEntryItem entry) async {
    final ride = entry.ride;
    // The repositories are read before the first await: History is disposed
    // when the tab changes during the load, and `ref` is unsafe after that.
    final trackpoints = ref.read(trackpointRepositoryProvider);
    final rides = ref.read(rideRepositoryProvider);
    final tps = await trackpoints.getForRide(ride.rideId).first;
    // Spec 20: a follow links to its original, an original to its group.
    final originalId = ride.followedRideId;
    final original = originalId == null
        ? null
        : await rides.findById(originalId);
    if (!mounted) return;
    final followCount = ref.read(followCountsProvider).value?[ride.rideId] ?? 0;
    await showDialog<void>(
      context: context,
      // Faster than the Material default (150ms): the dialog opens from a
      // direct tap on the preview, so it should feel instant.
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 90),
      ),
      builder: (_) => RideDetailDialog(
        rwt: RideWithTrackpoints(ride: entry.ride, trackpoints: tps),
        stats: entry.stats,
        onDismiss: () => Navigator.of(context).pop(),
        onFollowRoute: () {
          Navigator.of(context).pop();
          followRoute(entry.ride, tps);
        },
        followedFrom: original,
        onOpenOriginal: original == null
            ? null
            : () {
                Navigator.of(context).pop();
                openDetail(
                  RideEntryItem(
                    original,
                    storedRideStats(original) ??
                        statsWithoutTrackpoints(original),
                  ),
                );
              },
        followCount: followCount,
        onOpenGroup: () {
          Navigator.of(context).pop();
          openRouteGroup(entry);
        },
      ),
    );
  }

  /// The comparison of [entry]'s route group, [entry] selected (Spec 20).
  Future<void> openRouteGroup(RideEntryItem entry) {
    // Closing the sheet would bring the header search's keyboard back (#117).
    FocusManager.instance.primaryFocus?.unfocus();
    return showRouteGroupSheet(
      context,
      rootId: entry.ride.routeRootId,
      highlightRideId: entry.ride.rideId,
      onOpenRide: openDetail,
    );
  }

  /// Shares [ride]'s whole route as a GPX file (#169). From the list's menu
  /// (#184) [trackpoints] are not at hand and are loaded here; a route with
  /// fewer than two points is explained instead of shared.
  Future<void> shareRoute(
    Ride ride, {
    List<Trackpoint>? trackpoints,
    Rect? origin,
  }) async {
    // `context` and `ref` are read before the first await, as in [openDetail].
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final repository = ref.read(trackpointRepositoryProvider);
    final List<Trackpoint> tps;
    try {
      tps = trackpoints ?? await repository.getForRide(ride.rideId).first;
    } on Object {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.shareRouteFailed)));
      return;
    }
    if (!mounted) return;
    // Lift points are not shared (#196), so they don't count either.
    if (tps.runPoints.length < ExportSelection.minPoints) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.shareRouteTooShort)));
      return;
    }
    await shareRideRoute(
      context,
      ref,
      ride: ride,
      trackpoints: tps,
      origin: origin,
    );
  }

  /// Loads [ride]'s route and starts "Follow route" for it (Spec 17). A
  /// repeat is followed along its original (Spec 20); [trackpoints], when
  /// given, are [ride]'s own.
  Future<void> followRoute(Ride ride, [List<Trackpoint>? trackpoints]) async {
    // `ref` is read before the first await, as in [openDetail].
    final controller = ref.read(historyControllerProvider);
    final trackpointRepository = ref.read(trackpointRepositoryProvider);
    final source = await controller.followSource(ride);
    final tps = source.rideId == ride.rideId && trackpoints != null
        ? trackpoints
        : await trackpointRepository.getForRide(source.rideId).first;
    if (!mounted) return;
    await launchFollowRoute(
      context,
      ref,
      reference: [
        for (final tp in tps.runPoints) (lat: tp.latitude, lng: tp.longitude),
      ],
      rideTitle: source.description,
      sourceRideId: source.rideId,
    );
  }
}
