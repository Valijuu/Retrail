import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/area_route_pages.dart' show AreaRoutePage;
import '../../domain/heading.dart' show LatLng;
import '../../domain/outline_hit.dart';
import '../../domain/route_group.dart' show fastestFirst;
import '../history/area_providers.dart';
import '../history/history_items.dart';
import '../history/route_group_providers.dart' show routeGroupRideOf;
import 'history_map_providers.dart';
import 'map_items.dart';
import 'route_badges.dart';
import 'route_lines.dart';

/// The rides under the last tap, nearest first (#96).
class MapSelection {
  const MapSelection({
    this.rideIds = const [],
    this.distancesM = const [],
    this.exact = false,
    this.paged = false,
  });

  final List<int> rideIds;

  /// How far each of [rideIds] lies from the tap, metres; empty when the
  /// selection did not come from a tap.
  final List<double> distancesM;

  /// The card shows exactly the first of [rideIds], not the route's best ride
  /// (set by "Show on map", #151).
  final bool exact;

  /// The selection belongs to the area pager (#195): it follows the pager's
  /// pages, and a route that leaves the area makes it jump to the first page.
  final bool paged;
}

class MapSelectionNotifier extends Notifier<MapSelection> {
  @override
  MapSelection build() => const MapSelection();

  /// Selects the rides under [tap] at map [zoom]; an empty hit clears it.
  void tap(LatLng tap, double zoom) {
    final overview = ref.read(overviewProvider).value;
    final store = ref.read(outlineStoreProvider);
    final newest = rideTimestamps(ref.read(mapItemsProvider).value ?? const []);
    final hits = OutlineHit.find(
      tap: tap,
      zoom: zoom,
      candidates: [
        for (final id in overview?.rideIds ?? const <int>[])
          if (store.cache[id] case final entry?)
            OutlineCandidate(
              rideId: id,
              timestampMs: newest[id] ?? 0,
              bounds: entry.bounds,
              outline: () => entry.outline,
            ),
      ],
      bestRideIds: ref.read(routeBadgesProvider).value?.bestRideIds ?? const {},
    );
    state = MapSelection(
      rideIds: [for (final h in hits) h.rideId],
      distancesM: [for (final h in hits) h.distanceM],
      paged: hits.isNotEmpty && state.paged,
    );
  }

  /// Selects the route of [page]: its rides in the area, so the card shows the
  /// route's best ride (#195).
  void showPage(AreaRoutePage page) => state = MapSelection(
    rideIds: page.rideIds,
    distancesM: page.distancesM,
    paged: true,
  );

  /// Selects exactly [rideId]: the ride the list asked the map to show (#151).
  void showRide(int rideId) =>
      state = MapSelection(rideIds: [rideId], exact: true);

  void clear() => state = const MapSelection();
}

final mapSelectionProvider =
    NotifierProvider<MapSelectionNotifier, MapSelection>(
      MapSelectionNotifier.new,
    );

/// A tapped ride as the preview card shows it.
class SelectedRide {
  const SelectedRide(
    this.entry, {
    required this.isBest,
    required this.groupSize,
  });

  final RideEntryItem entry;
  final bool isBest;

  /// Rides on this ride's route including itself; `1` outside any group.
  final int groupSize;
}

/// The card of the tap: the nearest route's best ride (the group's best ride
/// when it was hit, else the nearest hit of that group), or null. Rides of
/// one route draw the same line, so the card shows one ride and never pages;
/// the route's other rides open from its count (#96, #109). A ride deleted
/// while its card is open, or hidden by the map's own filters, drops out.
final selectedRideProvider = Provider<SelectedRide?>((ref) {
  final selection = ref.watch(mapSelectionProvider);
  final items = ref.watch(mapItemsProvider).value ?? const [];
  final byId = {
    for (final item in items)
      if (item is RideEntryItem) item.ride.rideId: item,
  };
  final badges =
      ref.watch(routeBadgesProvider).value ?? const RouteBadges({}, {});
  final onMap = ref.watch(overviewProvider.select((o) => o.value?.rideIds));
  final onMapIds = onMap?.toSet();
  final hits = [
    for (final id in selection.rideIds)
      if (byId.containsKey(id) && (onMapIds == null || onMapIds.contains(id)))
        id,
  ];
  if (hits.isEmpty) return null;
  final lines = ref.watch(routeLineKeysProvider).value;
  final key = routeKeyOf(hits.first, lines, badges);
  final sameRoute = [
    for (final id in hits)
      if (routeKeyOf(id, lines, badges) == key) id,
  ];
  // A line can hold several follow groups, each with its own best ride: the
  // card shows the fastest of them, also when only one was under the tap
  // (#124).
  final bests = [
    for (final MapEntry(key: id, value: item) in byId.entries)
      if (badges.bestRideIds.contains(id) &&
          routeKeyOf(id, lines, badges) == key &&
          (onMapIds == null || onMapIds.contains(id)))
        item,
  ]..sort((a, b) => fastestFirst(routeGroupRideOf(a), routeGroupRideOf(b)));
  // The route's best ride when the tap touched it; else the nearest hit, the
  // newest of the equally near ones: a stretch only one follow covers (beyond
  // the route) selects that follow (#190).
  final hitBests = [
    for (final b in bests)
      if (sameRoute.contains(b.ride.rideId)) b,
  ];
  final id = selection.exact
      ? hits.first
      : hitBests.isNotEmpty
      ? hitBests.first.ride.rideId
      : _nearestNewest(selection, sameRoute, byId);
  return SelectedRide(
    byId[id]!,
    isBest: badges.bestRideIds.contains(id),
    groupSize: routeSizeOf(id, lines, badges),
  );
});

/// Hits within this many metres of the nearest one count as equally near.
const double _equallyNearM = 10;

/// The nearest of [ids]; of those within [_equallyNearM] of it, the newest.
int _nearestNewest(
  MapSelection selection,
  List<int> ids,
  Map<int, RideEntryItem> byId,
) {
  final distances = {
    for (var i = 0; i < selection.rideIds.length; i++)
      selection.rideIds[i]: i < selection.distancesM.length
          ? selection.distancesM[i]
          : 0.0,
  };
  final nearest = ids.map((id) => distances[id] ?? 0.0).reduce(math.min);
  final close = [
    for (final id in ids)
      if ((distances[id] ?? 0.0) <= nearest + _equallyNearM) id,
  ];
  int dateOf(int id) {
    final ride = byId[id]!.ride;
    return ride.date ?? ride.startTime ?? 0;
  }

  return close.reduce((a, b) => dateOf(b) > dateOf(a) ? b : a);
}
