import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/area_filter.dart';
import '../../domain/area_route_pages.dart';
import 'history_map_providers.dart';
import 'map_area.dart';
import 'map_items.dart';
import 'map_selection.dart';
import 'route_lines.dart';
import '../history/area_providers.dart';

/// The routes inside the map's area, nearest to the pin first (#195), and the
/// area they were ranked for.
class AreaPages {
  const AreaPages(this.area, this.pages, {this.truncated = false});

  static const none = AreaPages(null, []);

  final AreaFilter? area;
  final List<AreaRoutePage> pages;

  /// More routes lie in the area than [pages] holds (#195).
  final bool truncated;
}

/// The pager's pages: one per route among the rides the map draws while an
/// area is set; empty without an area.
final areaPagesProvider = Provider<AreaPages>((ref) {
  final area = ref.watch(settledMapAreaProvider);
  if (area == null) return AreaPages.none;
  final ids = ref.watch(overviewProvider.select((o) => o.value?.rideIds));
  final lines = ref.watch(routeLineKeysProvider).value;
  final badges = ref.watch(routeBadgesProvider).value;
  final stamps = rideTimestamps(ref.watch(mapItemsProvider).value ?? const []);
  final store = ref.read(outlineStoreProvider);
  final rides = <AreaRide>[];
  for (final id in ids ?? const <int>[]) {
    final entry = store.cache[id];
    if (entry == null || entry.isEmpty) continue;
    final metres = area.nearestM(entry.outline);
    if (metres == null) continue;
    rides.add(
      AreaRide(
        rideId: id,
        routeKey: routeKeyOf(id, lines, badges),
        distanceM: metres,
        timestampMs: stamps[id] ?? 0,
      ),
    );
  }
  final routeCount = {for (final r in rides) r.routeKey}.length;
  return AreaPages(
    area,
    areaRoutePages(rides),
    truncated: routeCount > maxAreaRoutePages,
  );
});

/// The page the card shows: the index of the selected ride's route among the
/// pages, or null when there is no card or its route is not a page.
final areaPageIndexProvider = Provider<int?>((ref) {
  final shown = ref.watch(selectedRideProvider);
  if (shown == null) return null;
  final pages = ref.watch(areaPagesProvider).pages;
  final key = routeKeyOf(
    shown.entry.ride.rideId,
    ref.watch(routeLineKeysProvider).value,
    ref.watch(routeBadgesProvider).value,
  );
  final index = pages.indexWhere((p) => p.routeKey == key);
  return index < 0 ? null : index;
});

/// Keeps the card on the pager (#195): a new area opens the first page, and a
/// card of the pager whose route left the set jumps to the first page. Watch
/// it from the map view.
final areaPagerSyncProvider = Provider<void>((ref) {
  // The area whose first page was opened (or is about to be). Kept here, not
  // in the selection, so a closed card stays closed until the area changes.
  AreaFilter? openedFor;

  // After the frame's rebuilds: a selection set while the pages and the card
  // are still being rebuilt would rebuild the card twice in one frame.
  void showFirst(List<AreaRoutePage> pages) {
    if (pages.isEmpty) return;
    final first = pages.first;
    Future.microtask(() {
      if (!ref.mounted) return;
      final selection = ref.read(mapSelectionProvider);
      if (selection.paged &&
          selection.rideIds.firstOrNull == first.rideIds.first) {
        return;
      }
      ref.read(mapSelectionProvider.notifier).showPage(first);
    });
  }

  ref.listen(areaPagesProvider, (was, now) {
    if (now.area == null) return;
    // A new area opens its first page as soon as there are pages: the pages
    // may still be empty when the area is set (rides not loaded yet).
    if (now.area != openedFor && now.pages.isNotEmpty) {
      openedFor = now.area;
      showFirst(now.pages);
      return;
    }
    final selection = ref.read(mapSelectionProvider);
    if (selection.paged && ref.read(selectedRideProvider) == null) {
      showFirst(now.pages);
    }
  });
});
