import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/connectivity/connectivity_providers.dart';
import '../../core/theme/app_shapes.dart';
import '../../l10n/app_localizations.dart';
import '../history_map/history_map_providers.dart';
import '../history_map/map_back.dart';
import '../history_map/map_focus.dart';
import '../history_map/map_items.dart';
import '../history_map/outline_fill.dart';
import '../history_map/history_map_view.dart';
import '../history_map/widgets/history_view_switch.dart';
import '../history_map/widgets/map_preview_card.dart';
import '../share_route/share_selected_rides.dart';
import '../share_route/widgets/saved_routes_view.dart';
import '../shell/main_shell.dart';
import 'confirm_delete_dialog.dart';
import 'filter_sheet.dart';
import 'history_items.dart';
import 'history_ride_actions.dart';
import 'history_providers.dart';
import 'history_ride_card.dart';
import 'open_edit_ride_sheet.dart';
import 'widgets/history_empty_state.dart';
import '../../data/repositories/data_providers.dart';
import '../../map/preview_projection.dart';
import '../active_ride/active_ride_providers.dart';
import '../../core/theme/theme_context.dart';
import '../../core/widgets/app_bottom_sheet.dart';

/// The history tab: filtered/sorted/date-grouped list of ride cards with search,
/// a filter sheet, multi-select + batch delete, per-row edit/delete, a detail
/// dialog, and jump-to-ride from Home. Ports `RideHistoryPage`.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.onRegisterBackHandler});

  /// Hands the shell this screen's back handler while mounted (null once
  /// disposed). The handler returns true when it consumed the back press —
  /// leaving selection mode — so the shell's single back handler can ask the
  /// tab first and only then fall back to switching to Home (issue #32).
  final ValueSetter<bool Function()?>? onRegisterBackHandler;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen>
    with HistoryRideActions {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  bool _showSearch = false;
  Set<int> _selectedIds = {};
  bool _selectionModeActive = false;
  int? _highlightRideId;
  Timer? _highlightTimer;
  bool _warmedInitialItems = false;

  /// Selection mode stays active — even with zero rides selected — until the
  /// user explicitly closes it via the X, rather than exiting automatically
  /// when the last selection is deselected.
  bool get _selectionMode => _selectionModeActive;

  @override
  void initState() {
    super.initState();
    // Consume a jump target parked BEFORE this screen mounted. Home sets the
    // target and then switches tabs; the PageView builds this screen fresh on
    // most visits, so the `ref.listen`s in build never see that change — they
    // only fire on LATER emissions (which is why the jump used to work once,
    // then only after something re-emitted the items, e.g. a favorite toggle).
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeJumpToTarget();
    });
    widget.onRegisterBackHandler?.call(_handleBack);
  }

  /// Back leaves selection mode first, then closes what is open on the map
  /// (#115); otherwise it isn't ours to handle.
  bool _handleBack() {
    if (_selectionMode) {
      _exitSelection();
      return true;
    }
    return ref.read(mapBackProvider)?.call() ?? false;
  }

  @override
  void dispose() {
    widget.onRegisterBackHandler?.call(null);
    _highlightTimer?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _exitSelection() => setState(() {
    _selectedIds = {};
    _selectionModeActive = false;
  });

  void _toggleSelected(int rideId) => setState(() {
    _selectionModeActive = true;
    _selectedIds = {..._selectedIds};
    if (!_selectedIds.remove(rideId)) _selectedIds.add(rideId);
  });

  /// Shares the selected rides (#169): one GPX file each, at most 20; the
  /// ones that cannot go are listed first. The selection ends once shared.
  Future<void> _shareSelected(Rect? origin) async {
    final items = ref.read(historyItemsProvider).asData?.value ?? const [];
    // In list order, whatever order the rides were ticked in.
    final rides = <SelectedRide>[
      for (final item in items)
        if (item is RideEntryItem && _selectedIds.contains(item.ride.rideId))
          (ride: item.ride, stats: item.stats),
    ];
    final shared = await shareSelectedRides(
      context,
      ref,
      rides: rides,
      origin: origin,
    );
    if (shared && mounted) _exitSelection();
  }

  /// Selects every currently visible (i.e. already filtered) ride, or — if
  /// all of them are already selected — deselects everything (toggle).
  void _selectAll() {
    final items = ref.read(historyItemsProvider).asData?.value ?? const [];
    final visibleIds = {
      for (final item in items)
        if (item is RideEntryItem) item.ride.rideId,
    };
    setState(() {
      _selectedIds = _selectedIds.containsAll(visibleIds) ? {} : visibleIds;
    });
  }

  /// Jump to the ride requested from Home: reset filters if it's hidden, scroll
  /// to it and highlight it briefly. Mirrors the original `LaunchedEffect`.
  void _maybeJumpToTarget() {
    final target = ref.read(historyTargetRideProvider);
    if (target == null) return;
    // The jump lands in the list, whichever view was stored (#96).
    // The jump waits for the list: it resumes when the view has changed.
    // From the map and from the saved routes alike (#169).
    final view = ref.read(historyViewProvider).value ?? HistoryView.list;
    if (view != HistoryView.list) {
      ref.read(historyMapControllerProvider).setView(HistoryView.list);
      return;
    }
    final items = ref.read(historyItemsProvider).asData?.value ?? [];
    final found = items.any(
      (i) => i is RideEntryItem && i.ride.rideId == target,
    );
    if (!found) {
      ref.read(historyFilterProvider.notifier).reset();
      return; // re-runs on the next items emission
    }
    ref.read(historyTargetRideProvider.notifier).set(null);
    setState(() => _highlightRideId = target);
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _revealTarget(items, target),
    );
    _highlightTimer?.cancel();
    _highlightTimer = Timer(_highlightDuration, () {
      if (mounted) setState(() => _highlightRideId = null);
    });
  }

  /// The context of ride [rideId]'s card, or null while the lazy list has not
  /// built it. Found by its stable key, so the highlighted card keeps its
  /// state instead of swapping to a `GlobalKey` (which recreated it).
  BuildContext? _builtCardContext(int rideId) {
    final key = ValueKey('ride_$rideId');
    Element? found;
    void visit(Element element) {
      if (found != null) return;
      if (element.widget.key == key) {
        found = element;
        return;
      }
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    return found;
  }

  /// Scrolls the target card into view. `ensureVisible` only works when the
  /// card is BUILT (viewport + cache extent) — for rides further down the
  /// list its key has no context and the jump used to silently no-op. Jump
  /// near the card's estimated offset first so the lazy list builds it, then
  /// fine-tune; bounded retries cover estimate error.
  void _revealTarget(List<HistoryItem> items, int target, {int attempt = 0}) {
    if (!mounted) return;
    final ctx = _builtCardContext(target);
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.2);
      return;
    }
    if (attempt >= 3 || !_scrollController.hasClients) return;
    final estimate = estimatedOffsetOf(
      items,
      target,
    ).clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.jumpTo(estimate);
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _revealTarget(items, target, attempt: attempt + 1),
    );
  }

  /// Pre-warms ride previews as soon as the list data arrives, instead of when
  /// each card scrolls into view: ensures the PNG exists on disk + fills the
  /// cache's sync memo (so cards build their image on the first frame), and
  /// pre-decodes the first [_precacheDecodes] into the framework [ImageCache].
  /// Scrolling then never waits on file checks, renders, or decodes.
  /// Re-running on every items emission is cheap — warmed rides hit the memo.
  /// 60 decoded thumbnails ≈ 34 MB — comfortably inside the framework
  /// ImageCache's 100 MB default; beyond that the enlarged cache extent
  /// decode-ahead covers it.
  static const _precacheDecodes = 60;

  /// How long a ride opened from Home stays highlighted.
  static const _highlightDuration = Duration(milliseconds: 1500);

  static Brightness _other(Brightness b) =>
      b == Brightness.light ? Brightness.dark : Brightness.light;

  void _warmPreviews(List<HistoryItem> items) {
    final cache = ref.read(routePreviewCacheProvider);
    final trackpoints = ref.read(trackpointRepositoryProvider);
    final brightness = Theme.of(context).brightness;
    var decodesLeft = _precacheDecodes;
    for (final item in items) {
      if (item is! RideEntryItem || !item.ride.hasRoute) continue;
      final rideId = item.ride.rideId;
      final precache = decodesLeft-- > 0;
      unawaited(
        trackpoints
            .getForRide(rideId)
            .first
            .then((tps) async {
              if (tps.isEmpty) return;
              final points = <RoutePoint>[
                for (final tp in tps) (lat: tp.latitude, lng: tp.longitude),
              ];
              final file = await cache.ensurePreview(
                rideId,
                points,
                brightness: brightness,
              );
              // Then the other theme's variant, behind the active one, so a
              // light/dark switch finds its previews already rendered instead of
              // re-rendering every card (tiles + PNG) on the spot.
              unawaited(
                cache
                    .ensurePreview(
                      rideId,
                      points,
                      brightness: _other(brightness),
                    )
                    .then((_) {}, onError: (Object _) {}),
              );
              if (!mounted || !precache) return;
              // Same provider shape as the card's Image.file(cacheWidth: ...) so the
              // decoded frame is an exact ImageCache hit when the card builds.
              precacheImage(
                ResizeImage(FileImage(file), width: previewImageCacheWidth),
                context,
              );
            })
            .catchError((Object _) {}),
      );
    }
  }

  Future<void> _openFilters() {
    // Closing the sheet would hand the focus (and the keyboard) back to the
    // header search (#117).
    FocusManager.instance.primaryFocus?.unfocus();
    final forMap =
        (ref.read(historyViewProvider).value ?? HistoryView.list) ==
        HistoryView.map;
    return showAppScrollableSheet<void>(
      context: context,
      builder: (_, scrollController) => HistoryFilterSheet(
        scrollController: scrollController,
        forMap: forMap,
      ),
    );
  }

  Future<void> _confirmDelete({int? single, bool batch = false}) async {
    final ids = batch ? _selectedIds.toList() : [single!];
    await showDialog<void>(
      context: context,
      builder: (_) => ConfirmDeleteDialog(
        count: ids.length,
        onDismiss: () => Navigator.of(context).pop(),
        onConfirm: () {
          Navigator.of(context).pop();
          final controller = ref.read(historyControllerProvider);
          ref.read(historyFilterProvider.notifier).dropRoutes(ids);
          if (batch) {
            controller.deleteRides(ids);
            _exitSelection();
          } else {
            controller.deleteRide(single!);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(historyTargetRideProvider, (_, _) => _maybeJumpToTarget());
    ref.listen(historyViewProvider, (_, next) {
      if (next.value == HistoryView.list) _maybeJumpToTarget();
    });
    ref.listen(historyItemsProvider, (_, next) {
      _maybeJumpToTarget();
      final items = next.asData?.value;
      if (items != null) _warmPreviews(items);
    });
    // Back online: re-warm so previews rendered offline (stale flat sketches)
    // re-render as real maps now; the cards swap them in via the cache's
    // upgrade events instead of waiting for an app restart (issue #31).
    ref.listen(isOnlineProvider, (prev, next) {
      if (prev?.asData?.value == false && next.asData?.value == true) {
        _warmPreviews(ref.read(historyItemsProvider).asData?.value ?? const []);
      }
    });

    // Drives the background outline fill while an area is set (#96).
    ref.watch(outlineFillProvider);
    final colors = context.colors;
    final items = ref.watch(historyItemsProvider).asData?.value ?? const [];
    final hasRides = items.any((i) => i is RideEntryItem);
    // The switch and the map show with an empty history too, so the rider sees
    // there is a map before the first ride is tracked.
    final view = ref.watch(historyViewProvider).value ?? HistoryView.list;
    final showMap = view == HistoryView.map && !_selectionMode;
    // Saved routes are not rides: no ride filters, no selection (#169).
    final showRoutes = view == HistoryView.routes && !_selectionMode;

    // The listen above only fires on *changes* — when the tab mounts with data
    // already loaded, warm the previews once from here (post-frame, so the
    // first layout isn't delayed).
    if (!_warmedInitialItems && hasRides) {
      _warmedInitialItems = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _warmPreviews(items);
      });
    }

    // Keep the search field in sync with the filter (e.g. Reset clears query).
    final query = ref.watch(historyFilterProvider).query;
    if (_searchController.text != query) {
      _searchController.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
    }

    return ColoredBox(
      color: colors.surface,
      child: SafeArea(
        child: Column(
          children: [
            if (_selectionMode)
              _SelectionBar(
                count: _selectedIds.length,
                onClose: _exitSelection,
                onSelectAll: _selectAll,
                onShare: _shareSelected,
                onDelete: () => _confirmDelete(batch: true),
              )
            else if (!showRoutes)
              _FilterBar(
                searchController: _searchController,
                showSearch: _showSearch,
                activeFilterCount: showMap
                    ? ref.watch(activeMapFilterCountProvider)
                    : ref.watch(activeFilterCountProvider),
                onToggleSearch: () =>
                    setState(() => _showSearch = !_showSearch),
                onSearchChange: (q) =>
                    ref.read(historyFilterProvider.notifier).setQuery(q),
                onOpenFilters: _openFilters,
              ),
            if (!_selectionMode) const HistoryViewSwitch(),
            Expanded(
              child: showRoutes
                  ? const SavedRoutesView()
                  : showMap
                  ? HistoryMapView(actions: _mapCardActions())
                  : hasRides
                  ? ListView.separated(
                      controller: _scrollController,
                      // Build ~4-5 cards ahead of the viewport so preview
                      // PNGs resolve/decode + upload well before their card
                      // scrolls in — at slow scroll speeds nothing is ever
                      // built at the viewport edge (visible as a hitch).
                      scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, i) => _buildItem(items[i]),
                    )
                  : const HistoryEmptyState(),
            ),
          ],
        ),
      ),
    );
  }

  /// "Show on map" (#151): the map view opens on this ride.
  void _showOnMap(int rideId) {
    ref.read(mapFocusProvider.notifier).request(rideId);
    // If the view cannot be switched, the request must not wait for later.
    unawaited(
      ref
          .read(historyMapControllerProvider)
          .setView(HistoryView.map)
          .catchError(
            (Object _) => ref.read(mapFocusProvider.notifier).clear(),
          ),
    );
  }

  /// What the map's preview card does: the same as the list's card.
  MapCardActions _mapCardActions() => MapCardActions(
    onOpenDetail: (r) => openDetail(r.entry),
    onEdit: (r) => showEditRideSheet(context, ref, r.entry.ride),
    onDelete: (r) => _confirmDelete(single: r.entry.ride.rideId),
    onFollowRoute: (r) => followRoute(r.entry.ride),
    onOpenRouteGroup: (r) => openRouteGroup(r.entry),
    onToggleFavorite: (r) =>
        ref.read(historyControllerProvider).toggleFavorite(r.entry.ride),
  );

  Widget _buildItem(HistoryItem item) {
    switch (item) {
      case DateHeaderItem(:final dayKey):
        final l10n = AppLocalizations.of(context);
        final colors = context.colors;
        final label = formatDateLabel(
          dayKey,
          todayLabel: l10n.dateToday,
          yesterdayLabel: l10n.dateYesterday,
          locale: Localizations.localeOf(context).toString(),
        );
        // A section title, not a dimmed label: in labelSmall/onSurfaceVariant
        // it matched the cards' own metadata line and got lost between them.
        return Padding(
          padding: const EdgeInsets.only(left: 4, top: 12, bottom: 4),
          child: Row(
            children: [
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: colors.onSurface),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.3),
                ),
              ),
            ],
          ),
        );
      case RideEntryItem():
        final rideId = item.ride.rideId;
        return HistoryRideCard(
          key: ValueKey('ride_$rideId'),
          entry: item,
          selectionMode: _selectionMode,
          selected: _selectedIds.contains(rideId),
          highlighted: rideId == _highlightRideId,
          onTap: () => _toggleSelected(rideId),
          onOpenMap: () => openDetail(item),
          onLongPress: () => _toggleSelected(rideId),
          onEdit: () => showEditRideSheet(context, ref, item.ride),
          onDelete: () => _confirmDelete(single: rideId),
          onFollowRoute: () => followRoute(item.ride),
          onShowOnMap: () => _showOnMap(rideId),
          onOpenRouteGroup: () => openRouteGroup(item),
          onToggleFavorite: () =>
              ref.read(historyControllerProvider).toggleFavorite(item.ride),
        );
    }
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.searchController,
    required this.showSearch,
    required this.activeFilterCount,
    required this.onToggleSearch,
    required this.onSearchChange,
    required this.onOpenFilters,
  });

  final TextEditingController searchController;
  final bool showSearch;
  final int activeFilterCount;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onSearchChange;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.historyTitle,
                  style: text.titleLarge?.copyWith(color: colors.onSurface),
                ),
              ),
              IconButton(
                onPressed: onToggleSearch,
                icon: Icon(Icons.search, color: colors.primary),
                tooltip: l10n.historySearchCd,
              ),
              Badge.count(
                count: activeFilterCount,
                isLabelVisible: activeFilterCount > 0,
                backgroundColor: colors.primary,
                textColor: colors.onPrimary,
                child: IconButton(
                  onPressed: onOpenFilters,
                  icon: Icon(Icons.filter_list, color: colors.primary),
                  tooltip: l10n.historyFilterCd,
                ),
              ),
            ],
          ),
        ),
        if (showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: TextField(
              controller: searchController,
              onChanged: onSearchChange,
              decoration: InputDecoration(
                hintText: l10n.historySearchPlaceholder,
                isDense: true,
                border: const OutlineInputBorder(borderRadius: AppShapes.card),
                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          searchController.clear();
                          onSearchChange('');
                        },
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onShare,
    required this.onDelete,
  });
  final int count;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;

  /// Shares the selected rides as GPX files (#169).
  final ValueChanged<Rect?> onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Container(
      color: colors.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close, color: colors.onSurface),
            tooltip: l10n.a11yExitSelection,
          ),
          Expanded(
            child: Text(
              l10n.selectionCount(count),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: colors.onSurface),
            ),
          ),
          IconButton(
            onPressed: onSelectAll,
            icon: Icon(Icons.select_all, color: colors.primary),
            tooltip: l10n.selectAll,
          ),
          Builder(
            builder: (buttonContext) => IconButton(
              onPressed: count > 0
                  ? () => onShare(_originOf(buttonContext))
                  : null,
              icon: Icon(
                Icons.ios_share,
                color: count > 0
                    ? colors.primary
                    : colors.onSurfaceVariant.withValues(alpha: 0.38),
              ),
              tooltip: l10n.shareSelectedTooltip,
            ),
          ),
          IconButton(
            // Nothing to delete with an empty selection (issue #30).
            onPressed: count > 0 ? onDelete : null,
            icon: Icon(
              Icons.delete,
              color: count > 0
                  ? colors.primary
                  : colors.onSurfaceVariant.withValues(alpha: 0.38),
            ),
            tooltip: l10n.actionDelete,
          ),
        ],
      ),
    );
  }
}

/// The screen rectangle of the widget at [context], for an iPad share popover.
Rect? _originOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
