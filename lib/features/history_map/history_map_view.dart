import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_snack_bar.dart';
import '../../domain/activity_type.dart';
import '../../domain/heading.dart' show LatLng;
import '../../domain/ride_outline.dart' show OutlineBounds;
import '../../domain/route_extension.dart';
import '../../domain/route_markers.dart'
    show RouteEndpointStyle, routeEndpointStyle;
import '../../map/overview_layers.dart' show OverviewEnds;
import '../../l10n/app_localizations.dart';
import '../../map/overview_map.dart';
import '../../map/map_attribution.dart';
import '../history/area_providers.dart';
import '../history/history_filter.dart';
import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../history/history_providers.dart';
import 'history_map_providers.dart';
import '../home/home_providers.dart' show lastActivityTypeProvider;
import '../place_search/photon_client.dart' show PlaceSuggestion;
import '../place_search/place_search_controller.dart';
import '../place_search/widgets/place_search_button.dart';
import '../place_search/widgets/place_search_panel.dart';
import 'map_back.dart';
import 'map_focus.dart';
import 'area_route_pager.dart';
import 'map_area.dart';
import 'map_default_activity.dart';
import 'map_locator.dart';
import 'position_tap.dart';
import 'map_selection.dart';
import 'outline_fill.dart';
import 'overview_geojson.dart';
import 'widgets/map_controls.dart';
import 'widgets/activity_menu.dart';
import 'widgets/map_preview_card.dart';

/// The map view of the History tab (#96): every ride with a route as a line
/// or heat, the legend, the area pin and radius, the position button and the
/// preview card of the tapped ride. The History screen passes the card's
/// [actions].
class HistoryMapView extends ConsumerStatefulWidget {
  const HistoryMapView({super.key, required this.actions});

  final MapCardActions actions;

  @override
  ConsumerState<HistoryMapView> createState() => _HistoryMapViewState();
}

/// Space between the map's edge and the controls laid over it.
const double _edgeInset = 12;
const double _topInset = 8;
const double _panelGap = 6;

/// Height the radius panel takes under the control row.
const double _areaPanelInset = 80;
const double _cardInset = 8;

/// Space between a location hint and the my-location button under it.
const double _hintGap = 8;
const double _progressHeight = 2;

/// Room the search panel leaves at the bottom for the attribution line.
const double _searchBottomInset = 44;

/// What a filter change means for the camera: the rides it selects. Sort and
/// the area do not reframe; the map fits the area circle itself.
Object _framingKey(HistoryFilter f) => Object.hash(
  f.query.trim(),
  f.favoritesOnly,
  f.year,
  f.monthFrom,
  f.monthTo,
  Object.hashAllUnordered(f.routeIds),
);

/// The framing key of the filters the map last saw: a filter changed while
/// the list was open frames the map when it opens again (#118).
class _FramedFilterNotifier extends Notifier<Object?> {
  @override
  Object? build() => null;

  void remember(Object key) => state = key;
}

final _framedFilterProvider = NotifierProvider<_FramedFilterNotifier, Object?>(
  _FramedFilterNotifier.new,
);

class _HistoryMapViewState extends ConsumerState<HistoryMapView> {
  /// The camera frames the visible rides once after the filters changed, when
  /// the new set has arrived; and once when the view opens without data. It
  /// waits however long the new set takes; a camera gesture cancels it.
  bool _framePending = false;
  List<int>? _framedIds;
  int _frameToken = 0;
  int _areaFocusToken = 0;

  /// The camera target of "Show on map" (#151) and the token that moves it.
  OutlineBounds? _focusBounds;
  int _focusToken = 0;

  late final MapFocusFlow _focus = MapFocusFlow(
    ref,
    show: _onFocusShown,
    unavailable: _onFocusUnavailable,
  );

  /// Where the camera was left on the last visit; null on the first one.
  late final RememberedCamera? _restore = ref.read(mapCameraMemoryProvider);

  late final MapVisibleNotifier _visible = ref.read(
    mapVisibleProvider.notifier,
  );

  @override
  void initState() {
    super.initState();
    final framed = ref.read(_framedFilterProvider.notifier);
    Future.microtask(() {
      if (!mounted) return;
      // Reading these in initState would resume paused providers while the
      // tree is building.
      final bounds = ref.read(overviewProvider).value?.bounds;
      if (bounds == null && _restore == null) _framePending = true;
      // A filter changed while the list was open frames the map now (#118).
      final key = _framingKey(ref.read(historyFilterProvider));
      final last = ref.read(_framedFilterProvider);
      if (last != null && last != key && ref.read(mapAreaProvider) == null) {
        _reframe();
      }
      framed.remember(key);
      // A ride the list asked for before the map existed (#151).
      final wanted = ref.read(mapFocusProvider);
      if (wanted != null) _takeFocusRequest(wanted);
    });
    unawaited(_enableLocationIfAllowed());
    Future.microtask(() {
      if (mounted) _back.register(_handleBack);
      _visible.set(_routeCurrent);
      if (mounted) _applyDefaultActivity();
    });
  }

  /// With location already allowed (services on, permission granted) the map
  /// shows where the rider is without the button; it never asks (#135).
  Future<void> _enableLocationIfAllowed() async {
    final enabled = ref.read(locationEnabledProvider.notifier);
    final bool allowed;
    try {
      allowed = await ref.read(mapLocatorProvider).isAllowed();
    } catch (_) {
      return; // A platform failure leaves the button as the way in.
    }
    if (allowed && mounted) enabled.enable();
  }

  /// A tap on the position dot sets the circle there; any other tap picks the
  /// rides under it (#135).
  void _onMapTap(LatLng tap, double zoom) {
    final position = ref.read(mapPositionProvider);
    if (position != null && isTapOnPosition(tap, position, zoom: zoom)) {
      _setPinAt(position);
      return;
    }
    ref.read(mapSelectionProvider.notifier).tap(tap, zoom);
  }

  /// Like a long press: the pin and its whole circle on screen.
  void _setPinAt(LatLng position) {
    ref.read(mapAreaProvider.notifier).setPin(position);
    setState(() => _areaFocusToken++);
  }

  /// False while a page or dialog covers the map, so the position stream and
  /// the background fill pause there (#101).
  bool _routeCurrent = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current == _routeCurrent) return;
    _routeCurrent = current;
    // Not during the build: the change resumes or pauses providers.
    Future.microtask(() {
      if (mounted) _visible.set(_routeCurrent);
    });
  }

  final _activityMenu = MenuController();
  late final _back = ref.read(mapBackProvider.notifier);

  /// Back closes the activity menu, the place search or the ride card, in
  /// that order; false when none is open (#115).
  bool _handleBack() {
    if (_activityMenu.isOpen) {
      _activityMenu.close();
      return true;
    }
    final search = ref.read(placeSearchProvider.notifier);
    if (ref.read(placeSearchProvider).open) {
      search.close();
      return true;
    }
    final selection = ref.read(mapSelectionProvider.notifier);
    if (ref.read(selectedRideProvider) != null) {
      selection.clear();
      return true;
    }
    return false;
  }

  void _takeFocusRequest(int rideId) {
    ref.read(mapFocusProvider.notifier).clear();
    _framePending = false; // the ride's own frame wins over the rides' frame
    _focus.start(rideId);
  }

  void _onFocusShown(int rideId, OutlineBounds? bounds) {
    ref.read(mapSelectionProvider.notifier).showRide(rideId);
    if (!mounted) return;
    setState(() {
      _framePending = false;
      _focusBounds = bounds;
      _focusToken++;
    });
  }

  void _onFocusUnavailable() {
    if (mounted) _hint(AppLocalizations.of(context).historyMapRideNotOnMap);
  }

  @override
  void dispose() {
    _focus.dispose();
    Future.microtask(() => _visible.set(false));
    Future.microtask(() => _back.register(null));
    super.dispose();
  }

  /// Opening the search closes an open ride card: map and search panel do not
  /// compete (#108).
  void _openPlaceSearch() {
    // The header search may hold the focus: the panel's field must get it
    // (#116), and nothing takes it back afterwards (#117).
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(mapSelectionProvider.notifier).clear();
    ref.read(placeSearchProvider.notifier).open();
  }

  /// A chosen place sets the pin like a long press and moves the camera to it.
  void _onPlacePicked(PlaceSuggestion place) {
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(mapAreaProvider.notifier).setPin(place.point);
    ref.read(placeSearchProvider.notifier).close();
    setState(() => _areaFocusToken++);
  }

  void _onFilterChanged(HistoryFilter? previous, HistoryFilter next) {
    if (previous == null || _framingKey(previous) == _framingKey(next)) return;
    ref.read(_framedFilterProvider.notifier).remember(_framingKey(next));
    // The camera belongs to the pin's circle: a search or filter typed there
    // narrows the rides inside it and never zooms away (#121).
    if (ref.read(mapAreaProvider) != null) return;
    _reframe();
  }

  /// The rider's own activity as the map's start: the camera frames that set
  /// once. The rider's own ticks in the activity menu never move the camera.
  void _applyDefaultActivity() {
    // A requested ride must not be hidden by the default activity (#151).
    if (_focus.pending) return;
    if (applyMapDefaultActivity(ref)) _reframe();
  }

  /// The camera frames the new set of rides once when it arrives.
  void _reframe() => _framePending = true;

  /// A gesture of the rider is never overridden by a frame still waiting.
  void _onUserMoved() => _framePending = false;

  void _onOverview(
    AsyncValue<OverviewState>? previous,
    AsyncValue<OverviewState> next,
  ) {
    final state = next.value;
    // A reload still carries the old rides: wait for the new ones. While old
    // rides are still being given their outline the set is not complete yet.
    _focus.advance();
    if (next.isLoading || state == null || state.bounds == null) return;
    if (ref.read(outlineFillProvider)) return;
    if (!_framePending) return;
    // The new set is through: frame it once, unless the camera shows it
    // already. Either way nothing is left waiting for a later change.
    if (_framedIds != null && _sameIds(_framedIds!, state.rideIds)) {
      _framePending = false;
      return;
    }
    setState(() {
      _framePending = false;
      _framedIds = state.rideIds;
      _frameToken++;
    });
  }

  bool _sameIds(List<int> a, List<int> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  void _hint(
    String message, {
    SnackBarAction? action,
    ScaffoldMessengerState? messenger,
  }) => (messenger ?? ScaffoldMessenger.of(context)).showSnackBar(
    appSnackBar(
      icon: Icons.location_off,
      message: message,
      action: action,
      margin: _hintMargin(),
    ),
  );

  final _locateButton = GlobalKey();

  /// Lifts a hint above the my-location button, which a hint at the bottom
  /// would cover (#120); null (the theme's margin) when the button is gone.
  EdgeInsets? _hintMargin() {
    final view = context.findRenderObject() as RenderBox?;
    final button =
        _locateButton.currentContext?.findRenderObject() as RenderBox?;
    if (view == null || button == null || !button.attached) return null;
    final buttonTop = button.localToGlobal(Offset.zero, ancestor: view).dy;
    return EdgeInsets.fromLTRB(
      _cardInset,
      0,
      _cardInset,
      view.size.height - buttonTop + _hintGap,
    );
  }

  Future<void> _locate() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final locator = ref.read(mapLocatorProvider);
    final result = await locator.locate();
    if (!mounted) return;
    void hint(String message, {SnackBarAction? action}) =>
        _hint(message, action: action, messenger: messenger);
    switch (result) {
      case Located(:final position):
        ref.read(locationEnabledProvider.notifier).enable();
        ref.read(mapPositionProvider.notifier).set(position);
        _setPinAt(position);
      case LocateDenied():
        hint(l10n.historyMapLocationDenied);
      case LocateBlocked():
        hint(
          l10n.historyMapLocationBlocked,
          action: SnackBarAction(
            label: l10n.historyMapOpenSettings,
            onPressed: locator.openAppSettings,
          ),
        );
      case LocateServicesOff():
        hint(
          l10n.historyMapLocationOff,
          action: SnackBarAction(
            label: l10n.historyMapOpenSettings,
            onPressed: locator.openLocationSettings,
          ),
        );
      case LocateNoFix():
        hint(l10n.historyMapLocationNoFix);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<HistoryFilter>(historyFilterProvider, _onFilterChanged);
    ref.listen(mapAreaProvider, (was, now) {
      // Without the pin the rides are all there is: frame them again (#118).
      if (was != null && now == null) {
        // The camera went to the circle: the old frame no longer shows them.
        _framedIds = null;
        _reframe();
      }
    });
    ref.listen(legendTypesProvider, (_, _) => _applyDefaultActivity());
    ref.listen(lastActivityTypeProvider, (_, _) => _applyDefaultActivity());
    ref.listen(overviewProvider, _onOverview);
    ref.listen(mapFocusProvider, (_, id) {
      if (id != null) _takeFocusRequest(id);
    });
    ref.listen(outlineFillProvider, (was, filling) {
      if (was == true && !filling) {
        _onOverview(null, ref.read(overviewProvider));
      }
    });
    ref.listen(locationEnabledProvider, (was, now) {
      // The position stream failed while the map was open (#110).
      if (was == true && !now) {
        _hint(AppLocalizations.of(context).historyMapLocationLost);
      }
    });
    ref.watch(positionFeedProvider);
    ref.watch(areaPagerSyncProvider);
    ref.watch(areaPageIndexProvider);
    final filling = ref.watch(outlineFillProvider);

    final l10n = AppLocalizations.of(context);
    final overview = ref.watch(overviewProvider).value ?? OverviewState.empty;
    final mode =
        ref.watch(historyMapModeProvider).value ?? HistoryMapMode.lines;
    final area = ref.watch(mapAreaProvider);
    final shown = ref.watch(selectedRideProvider);
    final searching = ref.watch(placeSearchProvider.select((s) => s.open));
    final position = ref.watch(mapPositionProvider);
    // No note until the answer is in, so a full history never flashes it.
    final anyRide = ref.watch(historyHasRidesProvider).value ?? true;
    final areaNotifier = ref.read(mapAreaProvider.notifier);
    final selection = ref.read(mapSelectionProvider.notifier);
    final data = overview.data;
    final highlight = shown == null
        ? null
        : _highlightOf(ref.read(outlineStoreProvider), shown);
    final highlightBeyond = shown == null
        ? null
        : _beyondOf(
            ref.read(outlineStoreProvider),
            shown,
            ref.read(overviewProvider).value?.rideIds.toSet(),
          );
    final ends = shown == null
        ? null
        : _endsOf(ref.read(outlineStoreProvider), shown);

    return Stack(
      fit: StackFit.expand,
      children: [
        OverviewMap(
          linesByType: {
            for (final e
                in (data?.linesByType ?? const <String, String>{}).entries)
              ActivityType.fromId(e.key) ?? ActivityType.other: e.value,
          },
          heat: mode == HistoryMapMode.heat ? data?.heat : null,
          bounds: overview.bounds,
          frameToken: _frameToken,
          // The control row, and the radius panel while a pin is set.
          frameInsetTop:
              _topInset +
              kMapControlHeight +
              _panelGap +
              (area == null ? 0 : _areaPanelInset),
          highlight: highlight,
          highlightBeyond: highlightBeyond,
          highlightEnds: ends,
          area: area,
          position: position,
          areaFocusToken: _areaFocusToken,
          focusBounds: _focusBounds,
          focusToken: _focusToken,
          onTap: _onMapTap,
          onLongPress: areaNotifier.setPin,
          onPinMoved: areaNotifier.setPin,
          restoreCamera: _restore,
          onCameraIdle: ref.read(mapCameraMemoryProvider.notifier).remember,
          onUserMoved: _onUserMoved,
          showAttribution: false,
        ),
        Positioned(
          top: _topInset,
          left: _edgeInset,
          right: _edgeInset,
          // While searching, the column is bounded below so the panel can
          // scroll its suggestions instead of growing under the keyboard.
          bottom: searching ? _searchBottomInset : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (searching)
                Flexible(child: PlaceSearchPanel(onPick: _onPlacePicked))
              else
                Row(
                  children: [
                    MapModeSwitch(
                      mode: mode,
                      onChanged: ref.read(historyMapControllerProvider).setMode,
                    ),
                    const SizedBox(width: _panelGap),
                    // Takes the room left of the search button; its label
                    // shortens on a narrow screen.
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ActivityMenu(controller: _activityMenu),
                      ),
                    ),
                    PlaceSearchButton(onPressed: _openPlaceSearch),
                  ],
                ),
              if (!anyRide) ...[
                const SizedBox(height: _panelGap),
                // The note takes no touch: the map below stays draggable.
                IgnorePointer(
                  child: _EmptyHistoryNote(text: l10n.historyEmpty),
                ),
              ],
              if (area != null) ...[
                const SizedBox(height: _panelGap),
                AreaPanel(
                  area: area,
                  onRadius: areaNotifier.setRadius,
                  onRemove: areaNotifier.clear,
                ),
              ],
            ],
          ),
        ),
        if (filling)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              minHeight: _progressHeight,
              semanticsLabel: l10n.historyMapPreparing,
            ),
          ),
        Positioned(
          left: _cardInset,
          right: _cardInset,
          bottom: kMapAttributionInset,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shown == null)
                Align(
                  alignment: Alignment.centerRight,
                  child: MyLocationButton(
                    key: _locateButton,
                    onPressed: _locate,
                  ),
                )
              else
                MapPreviewCard(
                  ride: shown,
                  actions: widget.actions,
                  onClose: selection.clear,
                  pager: _pagerInfo(),
                ),
              const SizedBox(height: kMapAttributionInset),
              MapAttribution(onOpen: openMapCopyright),
            ],
          ),
        ),
      ],
    );
  }

  /// The card's place in the area pager (#195), or null for a lone card.
  AreaPagerInfo? _pagerInfo() {
    final index = ref.read(areaPageIndexProvider);
    final pages = ref.read(areaPagesProvider).pages;
    if (index == null || pages.length < 2) return null;
    return AreaPagerInfo(
      index: index,
      count: pages.length,
      distanceM: pages[index].distanceM,
      capped: ref.read(areaPagesProvider).truncated,
      onPage: (delta) {
        final target = index + delta;
        if (target < 0 || target >= pages.length) return;
        ref.read(mapSelectionProvider.notifier).showPage(pages[target]);
      },
    );
  }

  /// Where the tapped ride starts and finishes: one combined marker for a
  /// loop, a start and a finish otherwise (the preview's rule).
  OverviewEnds? _endsOf(OutlineStore store, SelectedRide ride) {
    final entry = store.cache[ride.entry.ride.rideId];
    if (entry == null || entry.isEmpty) return null;
    final points = entry.outline.points;
    switch (routeEndpointStyle(points)) {
      case RouteEndpointStyle.none:
        return null;
      case RouteEndpointStyle.startOnly:
        return OverviewEnds(start: points.first);
      case RouteEndpointStyle.loop:
        return OverviewEnds(loop: points.first);
      case RouteEndpointStyle.open:
        return OverviewEnds(start: points.first, finish: points.last);
    }
  }

  /// The part of the tapped follow's line beyond the route it followed, as
  /// GeoJSON (#190); null for a ride that followed nothing, whose route is not
  /// on the map, or that stayed on the route. Computed once per pair.
  String? _beyondOf(OutlineStore store, SelectedRide ride, Set<int>? onMap) {
    final followedId = ride.entry.ride.followedRideId;
    if (followedId != null && onMap != null && !onMap.contains(followedId)) {
      return null;
    }
    final entry = store.cache[ride.entry.ride.rideId];
    final followed = followedId == null ? null : store.cache[followedId];
    if (entry == null ||
        entry.isEmpty ||
        followed == null ||
        followed.isEmpty) {
      return null;
    }
    final known = entry.beyond;
    if (known != null && known.against == followed.row) return known.geoJson;
    final geoJson = runsGeoJson(
      splitOnRoute(entry.outline.points, followed.outline.points).beyond,
    );
    entry.beyond = (against: followed.row, geoJson: geoJson);
    return geoJson;
  }

  /// The tapped ride's line, built once and kept with its cached outline.
  String? _highlightOf(OutlineStore store, SelectedRide ride) {
    final entry = store.cache[ride.entry.ride.rideId];
    if (entry == null || entry.isEmpty) return null;
    final fragment = entry.lineFragment ??= lineFragment(entry.row.polyline);
    return linesGeoJson([fragment]);
  }
}

/// The note over an empty map: no ride is stored yet, so the map has nothing to
/// show; it also tells the rider the map is there for later.
class _EmptyHistoryNote extends StatelessWidget {
  const _EmptyHistoryNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: _noteAlpha),
        borderRadius: AppShapes.card,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Opacity of the note, enough to read over busy tiles.
const double _noteAlpha = 0.92;
