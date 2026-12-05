import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Factory;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart';

import '../core/theme/theme_context.dart';
import '../domain/geo_constants.dart';
import '../domain/activity_type.dart';
import '../domain/area_filter.dart';
import '../domain/heading.dart' show LatLng;
import '../domain/ride_outline.dart' show OutlineBounds;
import 'live_map.dart'
    show emptyGeoJson, kLiveMapMaxZoom, kLiveMapMinZoom, liveMapStyle;
import 'map_language.dart';
import 'map_attribution.dart';
import 'overview_layers.dart';
import 'overview_pin.dart';
import 'preview_projection.dart' show RoutePoint;
import 'route_camera.dart';

/// How far beyond the circle the camera looks when it shows a new pin: the
/// circle fills about two thirds of the screen width, so its surroundings are
/// in view and the circle is easy to take in.
const double _areaFitMargin = 1.5;

/// Kilometres per degree of latitude on the Haversine sphere.
const double _kmPerDegreeLat = 111.195;

/// Where the map starts when there is nothing to frame and nothing remembered:
/// a world view over Europe. Not 0/0, where the base map has an object of its
/// own that looks like a stray position dot.
const double _fallbackLat = 30;
const double _fallbackLon = 10;

/// Room kept free at the bottom when the camera moves to one ride or to a new
/// pin: the ride's card, or the pager's first page, opens there (#151, #195).
const double _focusCardInset = 290;

/// The start zoom while the rides' frame is worked out.
const double _framedStartZoom = 10;

/// The overview map of the History map view (#96): every visible ride as
/// lines from one GeoJSON source per activity type, or as one heatmap, plus
/// the area circle and pin, the highlighted ride and the user position. It
/// follows the live map's rules for the style load, disposal and the
/// light/dark switch (#43, #47) and always shows the attribution.
class OverviewMap extends StatefulWidget {
  const OverviewMap({
    super.key,
    required this.linesByType,
    required this.heat,
    required this.bounds,
    required this.frameToken,
    this.frameInsetTop = 0,
    this.highlight,
    this.highlightBeyond,
    this.highlightEnds,
    this.area,
    this.position,
    this.areaFocusToken,
    this.focusBounds,
    this.focusToken,
    this.onTap,
    this.onLongPress,
    this.onPinMoved,
    this.onCameraIdle,
    this.onUserMoved,
    this.restoreCamera,
    this.showAttribution = true,
  });

  /// Line GeoJSON per activity type; a missing type draws nothing.
  final Map<ActivityType, String> linesByType;

  /// Heat GeoJSON, drawn instead of the lines when set.
  final String? heat;

  /// The box around all visible rides, for the framing.
  final OutlineBounds? bounds;

  /// Changes when the filters change: the map frames the visible rides again.
  /// A user gesture stops framing until the next change.
  final Object? frameToken;

  /// Logical px at the top that controls cover: framing keeps the rides and
  /// the pin's circle below them (#118).
  final double frameInsetTop;

  /// GeoJSON of the tapped ride, drawn on top.
  final String? highlight;

  /// GeoJSON of the stretches of the tapped ride beyond the route it followed,
  /// drawn in the accent colour over [highlight] (#190); null draws none.
  final String? highlightBeyond;

  /// Start and finish markers of the tapped ride; null draws none.
  final OverviewEnds? highlightEnds;
  final AreaFilter? area;
  final LatLng? position;

  /// Moves the camera to the area pin and shows the whole circle when this
  /// changes (the my-location button, a place chosen in the search), like a
  /// long press does.
  final Object? areaFocusToken;

  /// A ride the camera moves to when [focusToken] changes (#151): its bounds,
  /// framed like the rides are. A ride that stayed in one place is a point and
  /// gets the close-up zoom.
  final OutlineBounds? focusBounds;
  final Object? focusToken;

  /// A tap on the map, with the zoom it happened at.
  final void Function(LatLng point, double zoom)? onTap;
  final ValueChanged<LatLng>? onLongPress;
  final ValueChanged<LatLng>? onPinMoved;

  /// Reports where the camera came to rest, to be kept for a later visit.
  final void Function(LatLng center, double zoom)? onCameraIdle;

  /// The rider started moving the camera by a gesture.
  final VoidCallback? onUserMoved;

  /// Starts at this camera instead of framing the rides (coming back to the
  /// map after leaving it).
  final ({LatLng center, double zoom})? restoreCamera;

  /// Whether the map draws its own attribution. A screen that stacks content
  /// at the bottom turns it off and shows the credit with that content.
  final bool showAttribution;

  /// Test seam: when set, every [OverviewMap] renders this instead of the
  /// native map, which throws under `flutter test`.
  @visibleForTesting
  static Widget Function(BuildContext context)? debugMapBuilderOverride;

  @override
  State<OverviewMap> createState() => _OverviewMapState();
}

class _OverviewMapState extends State<OverviewMap> {
  final GlobalKey _mapKey = GlobalKey();
  MapController? _controller;
  StyleController? _style;
  bool _sourcesReady = false;
  bool _styleReady = false;
  bool _userMoved = false;

  /// Counts every camera move, by the code or the rider. The style setup
  /// compares it before and after: a move made while the style loaded (the
  /// my-location button, a chosen place, a pan) wins over the restore or
  /// frame that would otherwise follow (#107).
  int _cameraMoves = 0;

  /// [_cameraMoves] when the current map was created: any move since then,
  /// also one before its style started loading, wins (#107).
  int _movesAtCreate = 0;

  /// The camera has been put somewhere on purpose (framing, remembered
  /// camera, pin). Rides appearing later (a filter that had hidden them all)
  /// do not frame again by themselves; only a frame request does.
  bool _placed = false;
  Size _viewport = Size.zero;

  /// The map's size without the keyboard (see [fullMapViewport]).
  Size _fullViewport = Size.zero;
  Brightness? _brightness;

  /// The language the current native map's style was built for (#128).
  String? _language;

  /// Where the pin is drawn while the rider drags it, until the new pin
  /// arrives through [OverviewMap.area].
  LatLng? _dragPin;

  /// A long press sets the pin: the camera then moves to it. A drag of the
  /// pin or the location button does not.
  bool _centerOnPin = false;

  /// What each source holds now, so an unchanged payload is not pushed again.
  final Map<String, String> _pushed = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A light/dark or language switch rebuilds the native map (a style is
    // fixed at its creation): cut the old one off now so no update reaches a
    // disposed map (#43, #128).
    final brightness = Theme.of(context).brightness;
    final language = mapLanguageFor(Localizations.localeOf(context));
    if (_brightness != null &&
        (brightness != _brightness || language != _language)) {
      _detach();
    }
    _brightness = brightness;
    _language = language;
  }

  void _detach() {
    _controller = null;
    _style = null;
    _sourcesReady = false;
    _styleReady = false;
    _placed = false;
    _pushed.clear();
  }

  @override
  void initState() {
    super.initState();
    // A focus requested before this map existed is applied once its style has
    // loaded, like one that arrives while the style loads (#151).
    _pendingFocus = widget.focusBounds;
    _pendingFocusMoves = _cameraMoves;
  }

  @override
  void didUpdateWidget(OverviewMap old) {
    super.didUpdateWidget(old);
    final area = widget.area;
    final pinChanged =
        area != null && (old.area == null || area.pin != old.area!.pin);
    if (pinChanged || area == null) _dragPin = null;
    if (_sourcesReady) _pushAll();
    // A new pin by long press moves the camera to it once; a new radius or a
    // dragged pin leaves the camera alone, so the rider can stay zoomed out
    // while the slider moves.
    if (area != null &&
        (old.area == null ||
            (pinChanged && _centerOnPin) ||
            widget.areaFocusToken != old.areaFocusToken)) {
      _centerOnPin = false;
      _fitArea(area);
    }
    if (widget.focusToken != old.focusToken && widget.focusBounds != null) {
      _userMoved = true;
      // Before the style is loaded the first frame would override it: wait.
      if (_sourcesReady) {
        _fitBounds(widget.focusBounds, insetBottom: _focusCardInset);
      } else {
        _pendingFocus = widget.focusBounds;
        _pendingFocusMoves = _cameraMoves;
      }
    }
    if (widget.frameToken != old.frameToken) {
      _userMoved = false;
      _frame();
    } else if (!_userMoved &&
        !_placed &&
        widget.restoreCamera == null &&
        widget.bounds != old.bounds &&
        old.bounds == null) {
      _frame();
    }
  }

  void _push(String id, String data) {
    if (_pushed[id] == data) return;
    _pushed[id] = data;
    // A failed update forgets its payload, so the next push retries it.
    _style?.updateGeoJsonSource(id: id, data: data).catchError((Object _) {
      if (_pushed[id] == data) _pushed.remove(id);
    });
  }

  void _pushAll() {
    final heat = widget.heat;
    for (final type in ActivityType.values) {
      _push(
        overviewSourceId(type),
        heat == null ? widget.linesByType[type] ?? emptyGeoJson : emptyGeoJson,
      );
    }
    _push(overviewHeatSource, heat ?? emptyGeoJson);
    _push(overviewHighlightSource, widget.highlight ?? emptyGeoJson);
    _push(
      overviewHighlightBeyondSource,
      widget.highlightBeyond ?? emptyGeoJson,
    );
    final ends = widget.highlightEnds;
    _push(overviewStartSource, overviewPointGeoJson(ends?.start));
    _push(overviewFinishSource, overviewPointGeoJson(ends?.finish));
    _push(overviewLoopSource, overviewPointGeoJson(ends?.loop));
    final area = widget.area;
    _push(
      overviewAreaSource,
      area == null ? emptyGeoJson : areaCircleGeoJson(area.pin, area.radiusKm),
    );
    _push(overviewPositionSource, overviewPointGeoJson(widget.position));
    _push(overviewPinSource, overviewPointGeoJson(_dragPin ?? area?.pin));
  }

  bool _superseded(StyleController style) =>
      !mounted || !identical(_style, style);

  Future<void> _onStyleLoaded(StyleController style) async {
    _style = style;
    _sourcesReady = false;
    _pushed.clear();
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    await addOverviewLayers(
      style,
      colors: colors,
      brightness: brightness,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
      stale: () => _superseded(style),
    );
    if (_superseded(style)) return;
    _sourcesReady = true;
    _pushAll();
    final restore = widget.restoreCamera;
    final focus = _pendingFocus;
    // Only a move made after the focus request wins over it.
    final focusOverruled = _cameraMoves != _pendingFocusMoves;
    _pendingFocus = null;
    if (focus != null) {
      if (!focusOverruled) {
        await _fitBounds(focus, insetBottom: _focusCardInset);
      }
    } else if (_cameraMoves != _movesAtCreate) {
      // Moved meanwhile: leave the camera where that move put it.
    } else if (restore != null) {
      await _jump(restore.center, restore.zoom);
    } else {
      await _frame();
    }
    if (_superseded(style)) return;
    if (!_styleReady) setState(() => _styleReady = true);
  }

  /// A ride to move to once the style is loaded (#151).
  OutlineBounds? _pendingFocus;

  /// [_cameraMoves] when [_pendingFocus] was requested.
  int _pendingFocusMoves = 0;

  Future<void> _frame() => _fitBounds(widget.bounds);

  Future<void> _fitBounds(OutlineBounds? box, {double insetBottom = 0}) async {
    if (box == null || _viewport.isEmpty || _controller == null) return;
    final fit = fitRouteCamera(
      <RoutePoint>[
        (lat: box.south, lng: box.west),
        (lat: box.north, lng: box.east),
      ],
      width: _viewport.width,
      height: _viewport.height,
      insetTop: widget.frameInsetTop,
      insetBottom: insetBottom,
    );
    if (fit == null) return;
    await _jump((lat: fit.lat, lng: fit.lng), fit.zoom);
  }

  /// Moves the camera to a new pin and shows its whole circle.
  Future<void> _fitArea(AreaFilter area) async {
    // A picked place sets the pin while the keyboard still shrinks the map:
    // fitted into that strip the circle would zoom far out. Fit it to the map
    // as it is once the keyboard is gone.
    final viewport = _fullViewport;
    if (viewport.isEmpty) return;
    final dLat = area.radiusKm * _areaFitMargin / _kmPerDegreeLat;
    final dLng =
        dLat / math.max(math.cos(area.pin.lat * radiansPerDegree), 0.01);
    final fit = fitRouteCamera(
      <RoutePoint>[
        (lat: area.pin.lat - dLat, lng: area.pin.lng - dLng),
        (lat: area.pin.lat + dLat, lng: area.pin.lng + dLng),
      ],
      width: viewport.width,
      height: viewport.height,
      insetTop: widget.frameInsetTop,
      // The pager's card opens at the bottom with the pin (#195).
      insetBottom: _focusCardInset,
    );
    if (fit == null) return;
    _userMoved = true;
    await _jump((lat: fit.lat, lng: fit.lng), fit.zoom);
  }

  /// Moves first and then zooms at the new centre (#41), north-up.
  Future<void> _jump(LatLng to, double zoom) async {
    final controller = _controller;
    if (controller == null) return;
    final center = Geographic(lon: to.lng, lat: to.lat);
    _placed = true;
    _cameraMoves++;
    try {
      await controller.moveCamera(center: center, bearing: 0);
      await controller.moveCamera(center: center, zoom: zoom);
    } catch (_) {
      // A superseded move is expected while the user drags.
    }
  }

  void _onEvent(MapEvent e) {
    switch (e) {
      case MapEventStartMoveCamera(reason: CameraChangeReason.apiGesture):
        _userMoved = true;
        _cameraMoves++;
        widget.onUserMoved?.call();
      case MapEventClick(:final point):
        widget.onTap?.call((
          lat: point.lat,
          lng: point.lon,
        ), _controller?.camera?.zoom ?? kLiveMapMinZoom);
      case MapEventCameraIdle():
        final camera = _controller?.camera;
        if (camera != null) {
          widget.onCameraIdle?.call((
            lat: camera.center.lat,
            lng: camera.center.lon,
          ), camera.zoom);
        }
      case MapEventLongClick(:final point):
        _centerOnPin = true;
        widget.onLongPress?.call((lat: point.lat, lng: point.lon));
      default:
    }
  }

  @override
  Widget build(BuildContext context) {
    final override = OverviewMap.debugMapBuilderOverride;
    if (override != null) return override(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final language = mapLanguageFor(Localizations.localeOf(context));
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewport = constraints.biggest;
        _fullViewport = fullMapViewport(_fullViewport, _viewport);
        final area = widget.area;
        return Stack(
          key: _mapKey,
          fit: StackFit.expand,
          children: [
            MapLibreMap(
              key: ValueKey((dark, language)),
              options: MapOptions(
                initStyle: liveMapStyle(dark, language),
                initCenter: _initialCenter,
                initZoom: widget.restoreCamera?.zoom ?? _initialZoom,
                minZoom: kLiveMapMinZoom,
                maxZoom: kLiveMapMaxZoom,
                androidTextureMode: true,
                androidMode: AndroidPlatformViewMode.tlhc_vd,
              ),
              // The map lives inside the tab swipe: it must win horizontal
              // drags, or panning it would change the tab.
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  EagerGestureRecognizer.new,
                ),
              },
              onMapCreated: (c) {
                _detach();
                _controller = c;
                _movesAtCreate = _cameraMoves;
              },
              onStyleLoaded: _onStyleLoaded,
              onEvent: _onEvent,
              children: [
                if (widget.onPinMoved != null)
                  OverviewPin(
                    pin: area?.pin,
                    mapKey: _mapKey,
                    onMoved: widget.onPinMoved!,
                    onDragged: (p) {
                      _dragPin = p;
                      _push(
                        overviewPinSource,
                        overviewPointGeoJson(p ?? widget.area?.pin),
                      );
                    },
                  ),
              ],
            ),
            // The terrain colour covers the map until the style has loaded and
            // the camera is placed, then fades out.
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _styleReady ? 0 : 1,
                duration: const Duration(milliseconds: 350),
                child: ColoredBox(color: colors.mapTerrain),
              ),
            ),
            if (widget.showAttribution)
              Positioned(
                left: kMapAttributionInset,
                bottom: kMapAttributionInset,
                child: MapAttribution(onOpen: openMapCopyright),
              ),
          ],
        );
      },
    );
  }

  Geographic get _initialCenter {
    final restore = widget.restoreCamera;
    if (restore != null) {
      return Geographic(lon: restore.center.lng, lat: restore.center.lat);
    }
    final box = widget.bounds;
    return box == null
        ? Geographic(lon: _fallbackLon, lat: _fallbackLat)
        : Geographic(
            lon: (box.west + box.east) / 2,
            lat: (box.south + box.north) / 2,
          );
  }

  /// Nothing to frame: the widest view the map allows, never below its
  /// minimum zoom (#122).
  double get _initialZoom =>
      widget.bounds == null ? kLiveMapMinZoom : _framedStartZoom;
}

/// The map's size without the keyboard: the tallest height seen at the
/// current width. The keyboard only shortens the map; a new width (rotation,
/// split screen) starts over.
@visibleForTesting
Size fullMapViewport(Size was, Size now) =>
    now.width != was.width || now.height >= was.height
    ? now
    : Size(now.width, was.height);
