import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/connectivity/connectivity_providers.dart';
import 'package:retrail/core/theme/app_colors.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/core/theme/app_shapes.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/db/ride_dao.dart';
import 'package:retrail/data/db/trackpoint_dao.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/ride_repository.dart';
import 'package:retrail/data/repositories/trackpoint_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/onboarding/activity_type_ui.dart';
import 'package:retrail/domain/ride_stats.dart';
import 'package:retrail/features/active_ride/active_ride_providers.dart';
import 'package:retrail/features/share_route/route_file_sharer.dart';
import 'package:retrail/features/share_route/saved_route_filter_providers.dart';
import 'package:retrail/features/share_route/saved_routes_providers.dart';
import 'package:retrail/features/history/history_controller.dart';
import 'package:retrail/features/history/edit_ride_sheet.dart';
import 'package:retrail/features/history/filter_sheet.dart';
import 'package:retrail/features/history/history_filter.dart';
import 'package:retrail/features/history/history_items.dart';
import 'package:retrail/features/history/history_providers.dart';
import 'package:retrail/features/history/history_ride_card.dart';
import 'package:retrail/features/history/history_screen.dart';
import 'package:retrail/features/history_map/history_map_providers.dart';
import 'package:retrail/features/history_map/map_focus.dart';
import 'package:retrail/features/history/ride_detail_dialog.dart';
import 'package:retrail/features/history/route_group_providers.dart';
import 'package:retrail/features/history/widgets/route_group_sheet.dart';
import 'package:retrail/domain/route_group.dart';
import 'package:retrail/features/shell/main_shell.dart';
import 'package:retrail/features/home/navigation_launcher.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/map/live_map.dart';
import 'package:retrail/map/map_attribution.dart';
import 'package:retrail/map/preview_projection.dart';
import 'package:retrail/map/preview_snapshot.dart' show PreviewResult;
import 'package:retrail/map/route_preview.dart';
import 'package:retrail/map/route_preview_cache.dart';

class FakeHistoryController extends HistoryController {
  FakeHistoryController(super.repo, super.cache);
  final calls = <String>[];
  @override
  Future<void> deleteRide(int id) async => calls.add('delete:$id');
  @override
  Future<void> deleteRides(Iterable<int> ids) async =>
      calls.add('deleteRides:${ids.toList()}');
  @override
  Future<void> updateRideDetails(
    Ride ride,
    String? d,
    String? c,
    ActivityType? t,
    bool favorite,
  ) async => calls.add('update:${ride.rideId}:fav=$favorite');
  @override
  Future<void> toggleFavorite(Ride ride) async =>
      calls.add('fav:${ride.rideId}');
}

/// Records which rides the screen pre-warms previews for (no real IO).
class WarmSpyCache extends RoutePreviewCache {
  WarmSpyCache()
    : super(
        baseDir: Directory.systemTemp,
        render: (_, _) async => PreviewResult(Uint8List(0), complete: true),
      );

  final warmed = <int>[];
  final warmedVariants = <(int, Brightness)>[];

  @override
  Future<File> ensurePreview(
    int rideId,
    List<RoutePoint> points, {
    required Brightness brightness,
  }) async {
    warmed.add(rideId);
    warmedVariants.add((rideId, brightness));
    return File('${Directory.systemTemp.path}/warm_$rideId.png');
  }
}

class FakeNavigationLauncher implements NavigationLauncher {
  final launches = <(double, double, String)>[];
  @override
  Future<List<NavigationApp>> availableApps() async => const [
    NavigationApp.system,
  ];
  @override
  Future<void> launch(
    NavigationApp app,
    double lat,
    double lng,
    String label,
  ) async => launches.add((lat, lng, label));
}

/// Serves canned trackpoints per ride id, synchronously (`Stream.value`) —
/// a card fetches its own trackpoints lazily now (issue #21), so tests feed
/// them through this instead of the pre-loaded `RideWithTrackpoints` the
/// list used to carry. `super(TrackpointDao(...))` is never actually queried.
class FakeTrackpointRepository extends TrackpointRepository {
  FakeTrackpointRepository(AppDatabase db, this._byRideId)
    : super(TrackpointDao(db));
  final Map<int, List<Trackpoint>> _byRideId;

  @override
  Stream<List<Trackpoint>> getForRide(int rideId) =>
      Stream.value(_byRideId[rideId] ?? const []);
}

/// Answers a ride's trackpoints only when [release] completes — a detail load
/// that is still running while the screen goes away.
class GatedTrackpointRepository extends FakeTrackpointRepository {
  GatedTrackpointRepository(AppDatabase db) : super(db, const {});
  final release = Completer<void>();

  @override
  Stream<List<Trackpoint>> getForRide(int rideId) async* {
    await release.future;
    yield const [];
  }
}

Trackpoint _tp(int rideId, double lat, double lng) => Trackpoint(
  isLift: false,
  trackpointId: 0,
  rideId: rideId,
  latitude: lat,
  longitude: lng,
  timestamp: 0,
);

/// A ride with a route (`hasRoute: true`); pass the same [trackpoints] map to
/// `pump(... trackpoints: ...)` so `_Thumbnail`'s/`_warmPreviews`'/the
/// navigate button's lazy fetch (issue #21) resolves real coordinates.
RideEntryItem _routedEntry(int id, {double distanceMetres = 1200}) =>
    RideEntryItem(
      _ride(id, desc: 'Routed ride', hasRoute: true),
      RideStats(
        durationMs: 600000,
        distanceMetres: distanceMetres,
        maxSpeedKmh: 22,
        avgSpeedKmh: 15,
      ),
    );

Ride _ride(
  int id, {
  String? desc,
  String? typ,
  bool fav = false,
  bool hasRoute = false,
  int? followed,
  double? ascentM,
  double? descentM,
}) => Ride(
  rideId: id,
  description: desc,
  typ: typ,
  startTime: 0,
  endTime: 600000, // 10 min
  date: 1718193600000,
  comment: null,
  isFavorite: fav,
  favoritedAt: null,
  hasRoute: hasRoute,
  followedRideId: followed,
  ascentM: ascentM,
  descentM: descentM,
);

RideEntryItem _entry(int id, {String? desc, String? typ, bool fav = false}) =>
    RideEntryItem(
      _ride(id, desc: desc, typ: typ, fav: fav),
      const RideStats(
        durationMs: 600000,
        distanceMetres: 4200,
        maxSpeedKmh: 22,
        avgSpeedKmh: 15,
      ),
    );

class _MockMapController extends Mock implements HistoryMapController {}

void main() {
  late AppDatabase db;
  late FakeHistoryController controller;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.memory();
    controller = FakeHistoryController(
      RideRepository(RideDao(db)),
      RoutePreviewCache(
        baseDir: Directory.systemTemp,
        render: (_, _) async => PreviewResult(Uint8List(0), complete: true),
      ),
    );
  });
  tearDown(() {
    container.dispose();
    db.close();
  });

  Future<void> pump(
    WidgetTester tester,
    List<HistoryItem> items, {
    NavigationLauncher? navLauncher,
    int? presetTarget,
    RoutePreviewCache? previewCache,
    Map<int, List<Trackpoint>> trackpoints = const {},
    Stream<bool>? online,
    Locale? locale,
    RouteGroupView? routeGroup,
    Map<int, int> followCounts = const {},
    bool anyRide = true,
    TrackpointRepository? trackpointRepository,
    HistoryMapController? mapController,
    HistoryView? view,
    RouteFileSharer? sharer,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    container = ProviderContainer(
      overrides: [
        previewCacheDirProvider.overrideWithValue(Directory.systemTemp),
        // A card fetches its own trackpoints lazily now (issue #21).
        trackpointRepositoryProvider.overrideWithValue(
          trackpointRepository ?? FakeTrackpointRepository(db, trackpoints),
        ),
        historyItemsProvider.overrideWith((ref) => Stream.value(items)),
        historyHasRidesProvider.overrideWith(
          (ref) => Stream.value(anyRide || items.isNotEmpty),
        ),
        historyControllerProvider.overrideWithValue(controller),
        if (mapController != null)
          historyMapControllerProvider.overrideWithValue(mapController),
        if (view != null)
          historyViewProvider.overrideWith((ref) => Stream.value(view)),
        savedRoutesProvider.overrideWith((ref) => Stream.value(const [])),
        if (previewCache != null)
          routePreviewCacheProvider.overrideWithValue(previewCache),
        if (navLauncher != null)
          navigationLauncherProvider.overrideWithValue(navLauncher),
        if (sharer != null) routeFileSharerProvider.overrideWithValue(sharer),
        isOnlineProvider.overrideWith((ref) => online ?? Stream.value(true)),
        rideRepositoryProvider.overrideWithValue(RideRepository(RideDao(db))),
        followCountsProvider.overrideWith((ref) => Stream.value(followCounts)),
        if (routeGroup != null)
          routeGroupProvider.overrideWith((ref, _) => Stream.value(routeGroup)),
      ],
    );
    // Simulate Home parking a jump target *before* the History screen mounts
    // (the PageView builds it lazily on navigation).
    if (presetTarget != null) {
      container.read(historyTargetRideProvider.notifier).set(presetTarget);
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: locale,
          theme: buildTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: HistoryScreen()),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders ride cards with title, distance, meta and chips', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'Morning roll', typ: 'SCOOTER')]);
    expect(find.text('Morning roll'), findsOneWidget);
    expect(find.text('4.2 km'), findsOneWidget);
    // The "Great pace" chip is gone.
    expect(find.text('Great pace'), findsNothing);
    // Shown both in the thumbnail overlay and as a chip below it.
    expect(find.text('No route'), findsNWidgets(2)); // empty trackpoints
    expect(find.text('Scooter'), findsOneWidget);
  });

  testWidgets(
    'date headers stand out as section titles: titleSmall in full-strength '
    'onSurface, not dimmed uppercase labelSmall',
    (tester) async {
      // An unparseable day key is shown verbatim by formatDateLabel, so the
      // rendered text is fixed regardless of today's date.
      await pump(tester, [const DateHeaderItem('Some day'), _entry(1)]);

      final header = tester.widget<Text>(find.text('Some day'));
      final context = tester.element(find.text('Some day'));
      final theme = Theme.of(context);
      expect(header.style?.fontSize, theme.textTheme.titleSmall?.fontSize);
      expect(header.style?.fontWeight, theme.textTheme.titleSmall?.fontWeight);
      expect(header.style?.color, theme.extension<AppColors>()!.onSurface);
      // …followed by a rule running out to the edge, like a chapter divider.
      final row = find
          .ancestor(of: find.text('Some day'), matching: find.byType(Row))
          .first;
      expect(
        find.descendant(of: row, matching: find.byType(Divider)),
        findsOneWidget,
      );
    },
  );

  testWidgets('a ride card shows the label of every activity type (#94)', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    for (final type in ActivityType.values) {
      await pump(tester, [_entry(1, desc: 'Ride', typ: type.id)]);
      expect(find.text(type.label(l10n)), findsOneWidget, reason: type.id);
    }
  });

  group('elevation on the card (#97)', () {
    RideEntryItem entry(String? typ, {double? up, double? down}) =>
        RideEntryItem(
          _ride(1, desc: 'Ride', typ: typ, ascentM: up, descentM: down),
          const RideStats(
            durationMs: 600000,
            distanceMetres: 4200,
            maxSpeedKmh: 22,
            avgSpeedKmh: 15,
          ),
        );

    testWidgets('a skate type shows the ascent', (tester) async {
      await pump(tester, [entry('LONGBOARD', up: 120.2, down: 80)]);
      expect(find.text('↑ 120 m'), findsOneWidget);
      expect(find.textContaining('80 m'), findsNothing);
    });

    testWidgets('snowboard and ski show the descent', (tester) async {
      for (final id in ['SNOWBOARD', 'SKI']) {
        await pump(tester, [entry(id, up: 120, down: 480.4)]);
        expect(find.text('↓ 480 m'), findsOneWidget, reason: id);
        expect(find.textContaining('120 m'), findsNothing, reason: id);
      }
    });

    testWidgets('a ride without elevation shows neither, never 0 m', (
      tester,
    ) async {
      await pump(tester, [entry('LONGBOARD')]);
      expect(find.textContaining('↑'), findsNothing);
      expect(find.textContaining('↓'), findsNothing);
      expect(find.textContaining('0 m'), findsNothing);
    });

    testWidgets('a ride without a type shows the ascent', (tester) async {
      await pump(tester, [entry(null, up: 30, down: 5)]);
      expect(find.text('↑ 30 m'), findsOneWidget);
    });
  });

  testWidgets('empty state when there are no rides', (tester) async {
    await pump(tester, const [], anyRide: false);
    expect(find.text('No rides yet'), findsOneWidget);
    expect(find.text('Reset filters'), findsNothing);
  });

  // Issue #74: the badge said "1" while the list claimed there were no rides.
  testWidgets('no matches under an active filter says so and offers a reset', (
    tester,
  ) async {
    await pump(tester, const []);
    container.read(historyFilterProvider.notifier).setFavoritesOnly(true);
    await tester.pump();

    expect(find.text('No rides yet'), findsNothing);
    expect(find.text('No rides match your filters'), findsOneWidget);
    await tester.tap(find.text('Reset filters'));
    await tester.pump();
    expect(container.read(historyFilterProvider), const HistoryFilter());
  });

  testWidgets('a search without matches shows the no-matches state', (
    tester,
  ) async {
    await pump(tester, const []);
    container.read(historyFilterProvider.notifier).setQuery('xyz');
    await tester.pump();
    expect(find.text('No rides match your filters'), findsOneWidget);
  });

  testWidgets('sorting alone keeps the plain empty state', (tester) async {
    await pump(tester, const []);
    container.read(historyFilterProvider.notifier).setSort(SortOrder.distance);
    await tester.pump();
    expect(find.text('No rides yet'), findsOneWidget);
  });

  testWidgets('the filter sheet never grows above the top safe area, even once '
      'selecting several ACTIVITY TYPE chips wraps that section onto '
      'another line (regression: showModalBottomSheet needs useSafeArea)', (
    tester,
  ) async {
    await pump(tester, [_entry(1)]);

    // Simulate a phone status bar / notch after the initial pump (which
    // hard-codes its own physicalSize) — a real device always has this.
    tester.view.padding = const FakeViewPadding(top: 40);
    addTearDown(tester.view.resetPadding);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();

    // Selecting several activity chips grows a checkmark on each (widening
    // them) until the ACTIVITY TYPE Wrap spills onto a second line — the
    // same layout-growth mechanism the period chips used to trigger before
    // they were removed. Chip order in the sheet: 4 SORT BY + 1 ACTIVITY
    // "All" + 7 ActivityType chips — tap 4 of the 7 real activity types
    // (skip "All", which clears instead of adding). As each tap grows the
    // sheet, tapping further down the list risks the target scrolling just
    // outside the pumped viewport, so this stays conservative.
    final chips = find.byType(FilterChip);
    for (var i = 5; i <= 8; i++) {
      await tester.tap(chips.at(i));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final sheetTop = tester.getTopLeft(find.text('Filter')).dy;
    expect(sheetTop, greaterThanOrEqualTo(40));
  });

  testWidgets(
    'coming back online re-warms previews so stale offline sketches get '
    're-rendered as real maps (issue #31)',
    (tester) async {
      final spy = WarmSpyCache();
      final online = StreamController<bool>.broadcast();
      // Don't await close(): a paused (unlistened) subscription never delivers
      // the done event, so an awaited close hangs the whole test run.
      addTearDown(() => unawaited(online.close()));
      await pump(
        tester,
        [_routedEntry(1)],
        previewCache: spy,
        trackpoints: {
          1: [_tp(1, 52.0, 13.0), _tp(1, 52.01, 13.0)],
        },
        online: online.stream,
      );
      online.add(false);
      await tester.pump();
      await tester.pump();
      spy.warmed.clear();

      online.add(true);
      await tester.pump();
      await tester.pump();
      expect(spy.warmed.toSet(), {1});
    },
  );

  testWidgets(
    'pre-warms BOTH theme variants, the active one first — so a light/dark '
    'switch finds its previews already rendered',
    (tester) async {
      final spy = WarmSpyCache();
      await pump(
        tester,
        [_routedEntry(1)],
        previewCache: spy,
        trackpoints: {
          1: [_tp(1, 52.0, 13.0), _tp(1, 52.01, 13.0)],
        },
      );
      await tester.pump(); // post-frame warm pass
      await tester.pump(); // lazy per-ride trackpoints fetch lands
      await tester.pump(); // the other variant follows the active one
      final variants = spy.warmedVariants;
      expect(variants, contains((1, Brightness.dark)));
      expect(
        variants.indexOf((1, Brightness.light)),
        lessThan(variants.indexOf((1, Brightness.dark))),
      );
    },
  );

  testWidgets('pre-warms previews for listed rides as soon as items load — '
      'not only when their card scrolls into view', (tester) async {
    final spy = WarmSpyCache();
    await pump(
      tester,
      [_routedEntry(1), _routedEntry(2), _entry(3)], // 3 has no route
      previewCache: spy,
      trackpoints: {
        1: [_tp(1, 52.0, 13.0), _tp(1, 52.01, 13.0)],
        2: [_tp(2, 52.0, 13.0), _tp(2, 52.01, 13.0)],
      },
    );
    await tester.pump(); // post-frame warm pass
    await tester.pump(); // lazy per-ride trackpoints fetch (issue #21) lands
    expect(spy.warmed, containsAll([1, 2]));
    expect(spy.warmed, isNot(contains(3))); // nothing to render for no-route
  });

  testWidgets(
    'a route preview credits its map tiles as plain text (the card is the '
    'tap target); a card without a route has no credit',
    (tester) async {
      await pump(
        tester,
        [_routedEntry(1), _entry(2)],
        trackpoints: {
          1: [_tp(1, 52.0, 13.0), _tp(1, 52.01, 13.0)],
        },
      );
      final credits = tester.widgetList<MapAttribution>(
        find.byType(MapAttribution),
      );
      expect(credits, hasLength(1));
      expect(credits.single.onOpen, isNull);
    },
  );

  testWidgets('thumbnail top corners are clipped to the card radius '
      '(so the highlight border fits the corners)', (tester) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is ClipRRect &&
            w.borderRadius is BorderRadius &&
            (w.borderRadius as BorderRadius).topLeft ==
                const Radius.circular(14) &&
            (w.borderRadius as BorderRadius).bottomLeft == Radius.zero,
      ),
      findsOneWidget,
    );
  });

  testWidgets('search toggle reveals the field and drives the query filter', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'sunset');
    await tester.pump();
    expect(container.read(historyFilterProvider).query, 'sunset');
  });

  testWidgets('filter sheet chip updates the filter and the badge', (
    tester,
  ) async {
    await pump(tester, [_entry(1)]);
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Longest distance'));
    await tester.pumpAndSettle();
    expect(container.read(historyFilterProvider).sort, SortOrder.distance);
  });

  group('filter sheet on a small iPhone (iPhone 8, iOS scroll physics)', () {
    Future<void> openSheetOnIPhone8(WidgetTester tester) async {
      await pump(tester, [_entry(1)]);
      tester.view.physicalSize = const Size(375, 667);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.filter_list));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryFilterSheet), findsOneWidget);
    }

    testWidgets(
      'dragging down on the sheet content closes it',
      (tester) async {
        await openSheetOnIPhone8(tester);

        // Drag on the content (the title), not on a dedicated handle: on iOS
        // the scrollable content used to swallow the drag and just bounce.
        await tester.fling(find.text('Filter'), const Offset(0, 600), 2000);
        await tester.pumpAndSettle();

        expect(find.byType(HistoryFilterSheet), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'the sheet leaves the top of the screen free',
      (tester) async {
        await openSheetOnIPhone8(tester);

        final sheetTop = tester.getTopLeft(find.byType(HistoryFilterSheet)).dy;
        expect(sheetTop, greaterThanOrEqualTo(667 * 0.1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  testWidgets('Reset clears the search query and the visible field', (
    tester,
  ) async {
    await pump(tester, [_entry(1)]);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'foo');
    await tester.pump();
    expect(container.read(historyFilterProvider).query, 'foo');

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(container.read(historyFilterProvider).query, '');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets(
    'batch delete is disabled while nothing is selected (issue #30)',
    (tester) async {
      await pump(tester, [_entry(1), _entry(2)]);
      await tester.longPress(find.byType(HistoryRideCard).first);
      await tester.pump();
      await tester.tap(find.byType(HistoryRideCard).first); // deselect again
      await tester.pump();
      expect(find.text('0 selected'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      expect(find.text('Delete 0 rides'), findsNothing);
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.delete),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
    },
  );

  testWidgets('the selected card\'s check mark is announced as "Selected"', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, [_entry(1), _entry(2)]);
    expect(find.bySemanticsLabel(RegExp(r'\bSelected\b')), findsNothing);
    await tester.longPress(find.byType(HistoryRideCard).first);
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(r'\bSelected\b')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the selection bar has a share button next to delete (#169)', (
    tester,
  ) async {
    await pump(tester, [_entry(1), _entry(2)]);
    expect(find.byIcon(Icons.ios_share), findsNothing);
    await tester.longPress(find.byType(HistoryRideCard).first);
    await tester.pump();
    expect(find.byIcon(Icons.ios_share), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsOneWidget);
    expect(find.byTooltip('Share routes'), findsOneWidget);
  });

  testWidgets('long-press enters selection; batch delete confirms', (
    tester,
  ) async {
    await pump(tester, [_entry(1), _entry(2)]);
    await tester.longPress(find.byType(HistoryRideCard).first);
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    expect(find.text('Delete ride'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(controller.calls, contains('deleteRides:[1]'));
  });

  testWidgets(
    '"select all" selects every visible ride; confirming delete removes '
    'exactly those',
    (tester) async {
      await pump(tester, [_entry(1), _entry(2), _entry(3)]);
      await tester.longPress(find.byType(HistoryRideCard).first);
      await tester.pump();
      expect(find.text('1 selected'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.select_all));
      await tester.pump();
      expect(find.text('3 selected'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(controller.calls, contains('deleteRides:[1, 2, 3]'));
    },
  );

  testWidgets('3-dot menu uses the Surface token without M3 tint, not the '
      'seed-generated pink surfaceContainer', (tester) async {
    await pump(tester, [_entry(1)]);
    final button = tester.widget<PopupMenuButton<Object?>>(
      find.byWidgetPredicate((w) => w is PopupMenuButton),
    );
    final colors = Theme.of(
      tester.element(find.byIcon(Icons.more_vert)),
    ).extension<AppColors>()!;
    expect(button.color, colors.surface);
    expect(button.surfaceTintColor, Colors.transparent);
    expect(
      button.shape,
      const RoundedRectangleBorder(borderRadius: AppShapes.card),
    );
  });

  testWidgets('3-dot menu Edit opens the edit dialog', (tester) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit ride'), findsOneWidget);
  });

  testWidgets('Edit sheet saves the favorite flag for that ride (#76)', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'Morning roll', fav: true)]);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final sheet = find.byType(EditRideSheet);
    await tester.tap(
      find.descendant(of: sheet, matching: find.byIcon(Icons.favorite)),
    );
    await tester.pump();
    final save = find.descendant(of: sheet, matching: find.text('Save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(controller.calls, contains('update:1:fav=false'));
  });

  testWidgets(
    'with the keyboard up the edit sheet stays capped below the top',
    (tester) async {
      await pump(tester, [_entry(1, desc: 'Morning roll')]);
      tester.view.viewInsets = const FakeViewPadding(bottom: 350);
      addTearDown(tester.view.resetViewInsets);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      // A clear strip stays free above the sheet (drag handle included).
      expect(
        tester.getTopLeft(find.byType(BottomSheet)).dy,
        greaterThanOrEqualTo(900 * 0.08),
      );
    },
  );

  testWidgets(
    'the edit view is a bottom sheet with a drag handle that closes when '
    'dragged down',
    (tester) async {
      await pump(tester, [_entry(1, desc: 'Morning roll')]);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<BottomSheet>(find.byType(BottomSheet)).showDragHandle,
        isTrue,
      );
      await tester.drag(find.text('Edit ride'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Edit ride'), findsNothing);
    },
  );

  testWidgets('3-dot menu Delete confirms and calls the controller', (
    tester,
  ) async {
    await pump(tester, [_entry(7, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete')); // confirm
    await tester.pumpAndSettle();
    expect(controller.calls, contains('delete:7'));
  });

  testWidgets('routed card mounts a RoutePreview and navigates to start', (
    tester,
  ) async {
    final launcher = FakeNavigationLauncher();
    await pump(
      tester,
      [_routedEntry(5)],
      navLauncher: launcher,
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
    );

    final preview = tester.widget<RoutePreview>(find.byType(RoutePreview));
    expect(preview.rideId, 5);
    expect(preview.hasRoute, isTrue);

    // The preview slot is pinned to the render aspect so BoxFit.cover shows the
    // whole route (no top/bottom crop). Same constant the renderer uses.
    expect(
      find.byWidgetPredicate(
        (w) => w is AspectRatio && w.aspectRatio == previewAspectRatio,
      ),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.directions));
    await tester.pump();
    expect(launcher.launches, isNotEmpty);
    // Fetched lazily now (issue #21), not carried on the entry itself.
    expect(launcher.launches.first.$1, 52.0); // start latitude
  });

  testWidgets('tapping a card\'s map opens the detail dialog', (tester) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    await tester.tap(find.byKey(const ValueKey('ride_map_1')));
    await tester.pumpAndSettle();
    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('Avg speed'), findsOneWidget);
  });

  // Review 2026-11-22: `ref` was read after the await, and History is disposed
  // when the tab changes while the detail loads.
  testWidgets('leaving the screen while the detail loads does not throw', (
    tester,
  ) async {
    final gated = GatedTrackpointRepository(db);
    await pump(tester, [_entry(1)], trackpointRepository: gated);
    await tester.tap(find.byKey(const ValueKey('ride_map_1')));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    gated.release.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(RideDetailDialog), findsNothing);
  });

  testWidgets(
    'tapping the rest of a card no longer opens the detail dialog — only '
    'the map does',
    (tester) async {
      await pump(tester, [_entry(1, desc: 'Morning roll')]);
      await tester.tap(find.text('Morning roll'));
      await tester.pumpAndSettle();
      expect(find.text('Avg speed'), findsNothing);
    },
  );

  testWidgets('in selection mode tapping the map toggles the selection', (
    tester,
  ) async {
    await pump(tester, [_entry(1), _entry(2)]);
    await tester.longPress(find.byType(HistoryRideCard).first);
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ride_map_2')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Avg speed'), findsNothing);
  });

  testWidgets('favorite heart toggles via the controller', (tester) async {
    await pump(tester, [_entry(3, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    expect(controller.calls, contains('fav:3'));
  });

  testWidgets('jump-to-ride highlights the target card and clears the target', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'A'), _entry(2, desc: 'B')]);
    container.read(historyTargetRideProvider.notifier).set(2);
    await tester.pump();
    await tester.pump();

    expect(container.read(historyTargetRideProvider), isNull);
    final target = tester
        .widgetList<HistoryRideCard>(find.byType(HistoryRideCard))
        .firstWhere((c) => c.entry.ride.rideId == 2);
    expect(target.highlighted, isTrue);
    await tester.pump(const Duration(seconds: 2)); // drain the highlight timer
  });

  testWidgets('the highlighted card keeps its state when the highlight ends', (
    tester,
  ) async {
    // The card used to swap to a GlobalKey while highlighted, which recreated
    // it (and its pulse controller) twice per jump.
    await pump(tester, [_entry(1, desc: 'A'), _entry(2, desc: 'B')]);
    final card2 = find.byWidgetPredicate(
      (w) => w is HistoryRideCard && w.entry.ride.rideId == 2,
    );
    final before = tester.state(card2);

    container.read(historyTargetRideProvider.notifier).set(2);
    await tester.pump();
    await tester.pump();
    final highlighted = tester.state(card2);
    await tester.pump(const Duration(seconds: 2)); // the highlight ends
    final after = tester.state(card2);

    expect(identical(before, highlighted), isTrue);
    expect(identical(highlighted, after), isTrue);
  });

  // #169: a jump from Home leaves the saved routes for the list, as from the map.
  testWidgets('a jump target switches from the saved routes to the list', (
    tester,
  ) async {
    final mapController = _MockMapController();
    registerFallbackValue(HistoryView.list);
    when(() => mapController.setView(any())).thenAnswer((_) async {});
    await pump(
      tester,
      [_entry(1, desc: 'A')],
      mapController: mapController,
      view: HistoryView.routes,
    );
    await tester.pump();
    expect(find.text('No saved routes yet.'), findsOneWidget);
    container.read(historyTargetRideProvider.notifier).set(1);
    await tester.pump();
    verify(() => mapController.setView(HistoryView.list)).called(1);
  });

  // #169: the saved routes have a search and a filter of their own.
  testWidgets('the Routes view has the search and the routes filter sheet', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'A')], view: HistoryView.routes);
    await tester.pump();
    expect(find.byIcon(Icons.search), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    expect(find.text('Search routes…'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'loop');
    expect(container.read(savedRouteFilterProvider).query, 'loop');
    expect(container.read(historyFilterProvider).query, isEmpty);
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.text('Longest distance'), findsOneWidget);
    // Only what saved routes have: no favourites, no followed routes.
    expect(find.text('Favorites only'), findsNothing);
  });

  testWidgets('honours a jump target parked before the screen mounts', (
    tester,
  ) async {
    // Home sets the target, then the PageView lazily builds History — so the
    // target is already non-null on first mount and the change-only ref.listen
    // would miss it. The card must still highlight.
    await pump(tester, [
      _entry(1, desc: 'A'),
      _entry(2, desc: 'B'),
    ], presetTarget: 2);
    await tester.pump();
    await tester.pump();

    expect(container.read(historyTargetRideProvider), isNull);
    final target = tester
        .widgetList<HistoryRideCard>(find.byType(HistoryRideCard))
        .firstWhere((c) => c.entry.ride.rideId == 2);
    expect(target.highlighted, isTrue);
    await tester.pump(const Duration(seconds: 2)); // drain the highlight timer
  });

  testWidgets(
    'jumps to a target far DOWN the list — beyond the built window, where '
    'ensureVisible alone cannot reach (the "jump sometimes does nothing" bug)',
    (tester) async {
      // 25 cards ≈ 5750px of list in a 900px viewport: the last ride is far
      // outside viewport + cacheExtent, so its card is not built at mount.
      final items = [for (var i = 1; i <= 25; i++) _entry(i, desc: 'Ride $i')];
      await pump(tester, items, presetTarget: 25);
      await tester.pump(); // initState post-frame → estimate jump
      await tester.pump(); // card built → ensureVisible fine-tune
      await tester.pump(); // settle

      expect(container.read(historyTargetRideProvider), isNull); // consumed
      // The list actually scrolled…
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.pixels, greaterThan(0));
      // …and the target card is built + highlighted + on screen.
      final target = tester
          .widgetList<HistoryRideCard>(find.byType(HistoryRideCard))
          .firstWhere((c) => c.entry.ride.rideId == 25);
      expect(target.highlighted, isTrue);
      expect(find.text('Ride 25'), findsOneWidget);
      final rect = tester.getRect(find.text('Ride 25'));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(900));
      await tester.pump(
        const Duration(seconds: 2),
      ); // drain the highlight timer
    },
  );

  testWidgets('German cards use the decimal comma for the distance', (
    tester,
  ) async {
    await pump(tester, [_entry(1)], locale: const Locale('de'));
    expect(find.text('4,2 km'), findsOneWidget);
  });

  testWidgets('3-dot menu Follow route opens the record question', (
    tester,
  ) async {
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    final items = tester
        .widgetList(find.byWidgetPredicate((w) => w is PopupMenuItem))
        .toList();
    expect(items.length, 5); // Follow, Share, Show on map, Edit, Delete
    await tester.tap(find.text('Follow route'));
    await tester.pumpAndSettle();
    expect(find.text('Record this ride?'), findsOneWidget);
  });

  // #151: the list's menu jumps to the ride on the map.
  testWidgets('3-dot menu Show on map asks the map for that ride', (
    tester,
  ) async {
    final mapController = _MockMapController();
    registerFallbackValue(HistoryView.list);
    when(() => mapController.setView(any())).thenAnswer((_) async {});
    await pump(tester, [
      _entry(7, desc: 'Morning roll'),
    ], mapController: mapController);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show on map'));
    await tester.pumpAndSettle();
    expect(container.read(mapFocusProvider), 7);
    verify(() => mapController.setView(HistoryView.map)).called(1);
  });

  // #184: Share route moved from the detail dialog into the list's menu.
  testWidgets('3-dot menu has no Share route for a ride without a route', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Share route'), findsNothing);
  });

  testWidgets('3-dot menu Share route shows it for a ride with a route', (
    tester,
  ) async {
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Share route'), findsOneWidget);
  });

  testWidgets('3-dot menu Share route loads the points and shares them', (
    tester,
  ) async {
    final tmp = Directory.systemTemp.createTempSync('retrail_share_menu_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tmp.path,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        null,
      ),
    );
    final sharer = _RecordingSharer();
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
      sharer: sharer,
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share route'));
    // The points load in fake time, the file is written in real time.
    for (var i = 0; i < 50 && sharer.paths.isEmpty; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('The route could not be shared.'), findsNothing);
    expect(sharer.paths, hasLength(1));
    expect(sharer.paths.single, endsWith('.gpx'));
    expect(File(sharer.paths.single).readAsStringSync(), contains('52.01'));
    expect(sharer.origin, isNotNull);
    expect(sharer.origin!.isEmpty, isFalse);
  });

  testWidgets('3-dot menu Share route explains a route with one point', (
    tester,
  ) async {
    await pump(
      tester,
      [_routedEntry(5, distanceMetres: 0)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0)],
      },
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share route'));
    await tester.pumpAndSettle();
    expect(
      find.text("This ride has only one point, so its route can't be shared."),
      findsOneWidget,
    );
  });

  testWidgets('a ride that is all lift has no route to share (#196)', (
    tester,
  ) async {
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [
          _tp(5, 47.0, 11.0).copyWith(isLift: true),
          _tp(5, 47.01, 11.0).copyWith(isLift: true),
          _tp(5, 47.02, 11.0).copyWith(isLift: true),
        ],
      },
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share route'));
    await tester.pumpAndSettle();
    expect(
      find.text("This ride has only one point, so its route can't be shared."),
      findsOneWidget,
    );
  });

  testWidgets('ride detail has no Share route button', (tester) async {
    LiveMap.debugMapBuilderOverride = (_) =>
        const SizedBox(key: ValueKey('stub-map'));
    addTearDown(() => LiveMap.debugMapBuilderOverride = null);
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
    );
    await tester.tap(find.byKey(const ValueKey('ride_map_5')));
    await tester.pumpAndSettle();
    expect(find.byType(RideDetailDialog), findsOneWidget);
    expect(find.text('Share route'), findsNothing);
  });

  testWidgets('3-dot menu has no Follow route for a ride without a route', (
    tester,
  ) async {
    await pump(tester, [_entry(1, desc: 'Morning roll')]);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Follow route'), findsNothing);
  });

  testWidgets(
    '3-dot menu shows Follow route for a route without length and explains',
    (tester) async {
      await pump(
        tester,
        [_routedEntry(5, distanceMetres: 0)],
        trackpoints: {
          5: [_tp(5, 52.0, 13.0)],
        },
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow route'));
      await tester.pumpAndSettle();
      expect(find.text("Route can't be followed"), findsOneWidget);
    },
  );

  testWidgets('detail dialog Follow route closes it and asks to record', (
    tester,
  ) async {
    LiveMap.debugMapBuilderOverride = (_) =>
        const SizedBox(key: ValueKey('stub-map'));
    addTearDown(() => LiveMap.debugMapBuilderOverride = null);
    await pump(
      tester,
      [_routedEntry(5)],
      trackpoints: {
        5: [_tp(5, 52.0, 13.0), _tp(5, 52.01, 13.0)],
      },
    );
    await tester.tap(find.byKey(const ValueKey('ride_map_5')));
    await tester.pumpAndSettle();
    expect(find.byType(RideDetailDialog), findsOneWidget);
    await tester.tap(find.text('Follow route'));
    await tester.pumpAndSettle();
    expect(find.byType(RideDetailDialog), findsNothing);
    expect(find.text('Record this ride?'), findsOneWidget);
  });

  group('followed rides (Spec 20)', () {
    RideEntryItem followEntry(int id, {int? followed}) => RideEntryItem(
      _ride(id, desc: 'Ride $id', followed: followed),
      const RideStats(
        durationMs: 600000,
        distanceMetres: 4200,
        maxSpeedKmh: 22,
        avgSpeedKmh: 15,
      ),
    );

    RouteGroupView view() {
      final original = followEntry(1);
      final follow = followEntry(2, followed: 1);
      RouteGroupRide r(RideEntryItem e) => RouteGroupRide(
        rideId: e.ride.rideId,
        timestampMs: e.ride.date!,
        durationMs: e.stats.durationMs,
        coverage: 1,
      );
      return RouteGroupView(buildRouteGroup(r(original), [r(follow)]), {
        1: original,
        2: follow,
      });
    }

    Future<void> pumpFollowed(WidgetTester tester) => pump(
      tester,
      [followEntry(1), followEntry(2, followed: 1)],
      routeGroup: view(),
      followCounts: const {1: 1},
    );

    testWidgets('a follow shows "Followed", its original the count', (
      tester,
    ) async {
      await pump(
        tester,
        [followEntry(1), followEntry(2, followed: 1), followEntry(3)],
        followCounts: const {1: 2},
      );
      await tester.pump(); // the counts stream
      expect(find.text('Followed'), findsOneWidget);
      expect(find.text('Original · 2×'), findsOneWidget);
      // Told apart by their icon, and marked tappable by a trailing arrow.
      expect(find.byIcon(Icons.replay), findsOneWidget);
      expect(find.byIcon(Icons.flag), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
    });

    testWidgets('tapping either chip opens the group, the tapped ride '
        'selected', (tester) async {
      await pumpFollowed(tester);
      await tester.tap(find.text('Followed'));
      await tester.pumpAndSettle();
      final sheet = tester.widget<RouteGroupSheet>(
        find.byType(RouteGroupSheet),
      );
      expect(sheet.rootId, 1);
      expect(sheet.highlightRideId, 2);
      Navigator.of(tester.element(find.byType(RouteGroupSheet))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Original · 1×'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<RouteGroupSheet>(find.byType(RouteGroupSheet))
            .highlightRideId,
        1,
      );
    });

    testWidgets('in selection mode a chip tap does not open the group', (
      tester,
    ) async {
      await pumpFollowed(tester);
      await tester.longPress(find.text('Ride 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Followed'));
      await tester.pumpAndSettle();
      expect(find.byType(RouteGroupSheet), findsNothing);
    });

    testWidgets('a follow\'s detail links to its original and opens it', (
      tester,
    ) async {
      LiveMap.debugMapBuilderOverride = (_) =>
          const SizedBox(key: ValueKey('stub-map'));
      addTearDown(() => LiveMap.debugMapBuilderOverride = null);
      final originalId = await db.rideDao.insert(
        RidesCompanion.insert(
          description: const Value('Hausrunde'),
          date: const Value(1718193600000),
        ),
      );
      await pump(tester, [
        RideEntryItem(
          _ride(2, desc: 'Ride 2', hasRoute: true, followed: originalId),
          const RideStats(
            durationMs: 600000,
            distanceMetres: 4200,
            maxSpeedKmh: 22,
            avgSpeedKmh: 15,
          ),
        ),
      ]);
      await tester.tap(find.byKey(const ValueKey('ride_map_2')));
      await tester.pumpAndSettle();
      final link = find.text('Followed from “Hausrunde” · 12.06.2024');
      expect(link, findsOneWidget);

      await tester.tap(link);
      await tester.pumpAndSettle();
      final dialog = tester.widget<RideDetailDialog>(
        find.byType(RideDetailDialog),
      );
      expect(dialog.rwt.ride.rideId, originalId);
    });

    testWidgets('deleting a chosen route\'s original leaves the filter', (
      tester,
    ) async {
      await pump(tester, [followEntry(1)]);
      container.read(historyFilterProvider.notifier).setRouteIds({1, 99});
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last); // confirm
      await tester.pumpAndSettle();
      expect(controller.calls, contains('delete:1'));
      expect(container.read(historyFilterProvider).routeIds, {99});
    });
  });
}

class _RecordingSharer implements RouteFileSharer {
  final paths = <String>[];
  Rect? origin;

  @override
  Future<void> shareFiles(List<String> paths, {Rect? origin}) async {
    this.paths.addAll(paths);
    this.origin = origin;
  }
}
