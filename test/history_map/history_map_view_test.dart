import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/connectivity/connectivity_providers.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/preferences_repository.dart';
import 'package:retrail/domain/ride_outline.dart';
import 'package:retrail/features/active_ride/active_ride_providers.dart';
import 'package:retrail/features/history/history_filter.dart';
import 'package:retrail/features/history/history_providers.dart';
import 'package:retrail/features/history/history_screen.dart';
import 'package:retrail/features/place_search/place_search_controller.dart';
import 'package:retrail/features/place_search/widgets/place_search_button.dart';
import 'package:retrail/features/place_search/widgets/place_search_panel.dart';
import 'package:retrail/features/history_map/route_lines.dart';
import 'package:retrail/features/history_map/history_map_providers.dart'
    show overviewProvider;
import 'package:retrail/features/history_map/map_activities.dart';
import 'package:retrail/features/history_map/map_area.dart';
import 'package:retrail/features/history_map/map_locator.dart';
import 'package:retrail/features/history_map/outline_fill.dart'
    show mapVisibleProvider;
import 'package:retrail/features/history_map/map_selection.dart';
import 'package:retrail/features/history_map/widgets/map_preview_card.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/map/overview_map.dart';
import 'package:retrail/map/preview_snapshot.dart' show PreviewResult;
import 'package:retrail/map/route_preview_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _tap = (lat: 48.0, lng: 11.005);

/// Answers the my-location button with [result] and records the settings
/// it was asked to open.
class _Locator implements MapLocator {
  _Locator(this.result, {this.allowed = false, Stream<LatLng>? positions})
    : _positions = positions ?? const Stream.empty();
  final LocateResult result;
  final bool allowed;
  final Stream<LatLng> _positions;
  final opened = <String>[];

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<LocateResult> locate() async => result;

  @override
  Stream<LatLng> positions() => _positions;

  @override
  Future<void> openAppSettings() async => opened.add('app');

  @override
  Future<void> openLocationSettings() async => opened.add('location');
}

Future<int> _ride(
  AppDatabase db, {
  String title = 'Ride',
  int? followed,
  int durationMs = 1000,
  double? coverage,
  int date = 1,
  String? type,
  double? lat,
  double lngEnd = 11.01,
}) async {
  final id = await db.rideDao.insert(
    RidesCompanion.insert(
      description: Value(title),
      typ: Value(type),
      startTime: Value(date),
      endTime: Value(date + durationMs),
      date: Value(date),
      hasRoute: const Value(true),
      durationMs: Value(durationMs),
      distanceMetres: const Value(1000),
      avgSpeedKmh: const Value(10),
      maxSpeedKmh: const Value(20),
      followedRideId: Value(followed),
      followCoverage: Value(coverage),
    ),
  );
  // Rides on the same line count as one route (#114): by default every ride
  // gets a line of its own, one date step (0.1°) further north.
  final y = lat ?? 48 + (date - 1) * 0.1;
  final o = RideOutline([(lat: y, lng: 11.0), (lat: y, lng: lngEnd)]);
  final b = o.bounds!;
  await db.outlineDao.upsert(
    RideOutlinesCompanion.insert(
      rideId: Value(id),
      polyline: o.encode(),
      south: b.south,
      west: b.west,
      north: b.north,
      east: b.east,
    ),
  );
  return id;
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  bool Function()? backHandler;
  late Widget Function({bool screen}) appOf;

  setUp(() {
    backHandler = null;
    db = AppDatabase.memory();
    OverviewMap.debugMapBuilderOverride = (_) => const Text('native map');
  });
  tearDown(() async {
    OverviewMap.debugMapBuilderOverride = null;
    container.dispose();
    await db.close();
  });

  Future<void> pump(
    WidgetTester tester, {
    String? view,
    String? own,
    MapLocator? locator,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'history_view': ?view,
      // An activity that never occurs in these rides: the map starts on all.
      'last_activity_type': own ?? 'MOUNTAINBOARD',
    });
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        routeLinesDebounceProvider.overrideWithValue(Duration.zero),
        preferencesRepositoryProvider.overrideWithValue(
          PreferencesRepository(prefs),
        ),
        previewCacheDirProvider.overrideWithValue(Directory.systemTemp),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        if (locator != null) mapLocatorProvider.overrideWithValue(locator),
        routePreviewCacheProvider.overrideWithValue(
          RoutePreviewCache(
            baseDir: Directory.systemTemp,
            render: (_, _) async => PreviewResult(Uint8List(0), complete: true),
          ),
        ),
      ],
    );
    appOf = ({bool screen = true}) => UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: screen
              ? HistoryScreen(onRegisterBackHandler: (h) => backHandler = h)
              : const SizedBox(),
        ),
      ),
    );
    await tester.pumpWidget(appOf());
    await tester.pump();
  }

  /// Unmounts the screen and lets the debounce and Drift timers run out.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  /// Lets timers, isolates and streams settle in real time.
  Future<void> settle(WidgetTester tester) async {
    // Debounce timers run on the fake clock, isolates and queries in real
    // time: alternate between the two until the map data is through.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
    }
    await tester.pump();
  }

  group('focus of the header search (#116, #117)', () {
    bool hasFocus(WidgetTester tester, Finder editable) =>
        tester.widget<EditableText>(editable).focusNode.hasFocus;

    Future<void> focusHeaderSearch(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Search').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, find.byType(EditableText)), isTrue);
    }

    testWidgets('the place search gets the focus from the header search', (
      tester,
    ) async {
      await _ride(db, title: 'Board ride');
      await pump(tester, view: 'map');
      await settle(tester);
      await focusHeaderSearch(tester);

      await tester.tap(find.byType(PlaceSearchButton));
      await tester.pumpAndSettle();
      final panel = find.descendant(
        of: find.byType(PlaceSearchPanel),
        matching: find.byType(EditableText),
      );
      expect(hasFocus(tester, panel), isTrue);
      await finish(tester);
    });

    testWidgets('closing the filter sheet does not bring the keyboard back', (
      tester,
    ) async {
      await _ride(db, title: 'Board ride');
      await pump(tester, view: 'map');
      await settle(tester);
      await focusHeaderSearch(tester);

      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(hasFocus(tester, find.byType(EditableText)), isFalse);
      await finish(tester);
    });
  });

  group('back on the map (#115)', () {
    testWidgets('back closes the open activity menu first', (tester) async {
      await _ride(db, title: 'Board ride', type: 'LONGBOARD');
      await pump(tester, view: 'map');
      await settle(tester);
      await tester.tap(find.byTooltip('Activities'));
      await tester.pumpAndSettle();
      expect(find.text('All activities'), findsOneWidget);

      expect(backHandler!(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('All activities'), findsNothing);
      expect(backHandler!(), isFalse);
      await finish(tester);
    });

    testWidgets('back closes the place search first', (tester) async {
      await _ride(db, title: 'Board ride');
      await pump(tester, view: 'map');
      await settle(tester);
      container.read(placeSearchProvider.notifier).open();
      await tester.pump();

      expect(backHandler!(), isTrue);
      expect(container.read(placeSearchProvider).open, isFalse);
      expect(backHandler!(), isFalse);
      await finish(tester);
    });

    testWidgets('back closes the ride card first', (tester) async {
      await _ride(db, title: 'Board ride');
      await pump(tester, view: 'map');
      await settle(tester);
      container.read(mapSelectionProvider.notifier).tap(_tap, 14);
      await settle(tester);
      expect(find.text('Board ride'), findsOneWidget);

      expect(backHandler!(), isTrue);
      await settle(tester);
      expect(find.text('Board ride'), findsNothing);
      expect(backHandler!(), isFalse);
      await finish(tester);
    });

    testWidgets('with nothing open back is not the map\'s', (tester) async {
      await _ride(db, title: 'Board ride');
      await pump(tester, view: 'map');
      await settle(tester);
      expect(backHandler!(), isFalse);
      await finish(tester);
    });
  });

  testWidgets('the list is the default and the switch opens the map', (
    tester,
  ) async {
    await _ride(db, title: 'Evening roll');
    await pump(tester);
    await settle(tester);
    expect(find.text('Evening roll'), findsOneWidget);
    expect(find.text('native map'), findsNothing);

    await tester.tap(find.text('Map'));
    await settle(tester);
    expect(find.text('native map'), findsOneWidget);
    expect(find.text('Evening roll'), findsNothing);
    await finish(tester);
  });

  testWidgets('a stored map choice comes back when the screen is rebuilt', (
    tester,
  ) async {
    await _ride(db);
    await pump(tester, view: 'map');
    await settle(tester);
    expect(find.text('native map'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a page over the map makes it invisible until it closes (#101)', (
    tester,
  ) async {
    await _ride(db);
    await pump(tester, view: 'map');
    await settle(tester);
    expect(container.read(mapVisibleProvider), isTrue);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('detail')),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(mapVisibleProvider), isFalse);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(container.read(mapVisibleProvider), isTrue);
    await finish(tester);
  });

  group('location hints (#120)', () {
    Future<void> locate(WidgetTester tester, _Locator locator) async {
      await _ride(db);
      await pump(tester, view: 'map', locator: locator);
      await settle(tester);
      await tester.tap(find.byTooltip('My location'));
      await tester.pumpAndSettle();
    }

    testWidgets('services off offer the location settings', (tester) async {
      final locator = _Locator(const LocateServicesOff());
      await locate(tester, locator);
      expect(find.text('Location services are off.'), findsOneWidget);
      await tester.tap(find.widgetWithText(SnackBarAction, 'Settings'));
      expect(locator.opened, ['location']);
      await finish(tester);
    });

    testWidgets('no fix in time says so, not "not allowed"', (tester) async {
      await locate(tester, _Locator(const LocateNoFix()));
      expect(
        find.text('No position found. Try again in the open.'),
        findsOneWidget,
      );
      await finish(tester);
    });

    testWidgets('the hint leaves the location button free', (tester) async {
      await locate(tester, _Locator(const LocateDenied()));
      final hint = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      final button = tester.getRect(find.byTooltip('My location'));
      expect(hint.bottom, lessThanOrEqualTo(button.top));
      await finish(tester);
    });
  });

  // #135: with location already allowed the map shows where the rider is, and
  // a tap on that dot sets the circle, like the button.
  group('own position on the map (#135)', () {
    const here = (lat: 48.0, lng: 11.0);
    OverviewMap map(WidgetTester tester) =>
        tester.widget<OverviewMap>(find.byType(OverviewMap));

    testWidgets('allowed location shows the position without the button', (
      tester,
    ) async {
      await _ride(db);
      final locator = _Locator(
        const LocateDenied(),
        allowed: true,
        positions: Stream.value(here),
      );
      await pump(tester, view: 'map', locator: locator);
      await settle(tester);
      expect(map(tester).position, here);
      expect(map(tester).area, isNull); // no circle, no jump until a tap
      await finish(tester);
    });

    testWidgets('location not allowed yet shows no position', (tester) async {
      await _ride(db);
      final locator = _Locator(
        const LocateDenied(),
        positions: Stream.value(here),
      );
      await pump(tester, view: 'map', locator: locator);
      await settle(tester);
      expect(map(tester).position, isNull);
      await finish(tester);
    });

    testWidgets('a tap on the position dot sets the circle', (tester) async {
      await _ride(db);
      final locator = _Locator(
        const LocateDenied(),
        allowed: true,
        positions: Stream.value(here),
      );
      await pump(tester, view: 'map', locator: locator);
      await settle(tester);
      // A few metres off the dot at a city zoom: still the dot.
      map(tester).onTap!((lat: 48.00003, lng: 11.0), 15);
      await tester.pump();
      expect(map(tester).area?.pin, here);
      await finish(tester);
    });

    testWidgets('a tap far from the dot leaves the circle alone', (
      tester,
    ) async {
      await _ride(db);
      final locator = _Locator(
        const LocateDenied(),
        allowed: true,
        positions: Stream.value(here),
      );
      await pump(tester, view: 'map', locator: locator);
      await settle(tester);
      map(tester).onTap!((lat: 48.01, lng: 11.0), 15);
      await tester.pump();
      expect(map(tester).area, isNull);
      await finish(tester);
    });
  });

  // #190: the part of a follow beyond its route is drawn in a second colour.
  group('a follow beyond its route (#190)', () {
    OverviewMap map(WidgetTester tester) =>
        tester.widget<OverviewMap>(find.byType(OverviewMap));

    Future<void> twoRides(WidgetTester tester) async {
      final original = await _ride(db, lat: 48.0, durationMs: 800);
      await _ride(
        db,
        lat: 48.0,
        date: 2,
        followed: original,
        coverage: 1,
        durationMs: 1000,
        lngEnd: 11.02,
      );
      await pump(tester, view: 'map');
      await settle(tester);
    }

    testWidgets('a tap on the stretch beyond marks it in the second layer', (
      tester,
    ) async {
      await twoRides(tester);

      map(tester).onTap!((lat: 48.0, lng: 11.015), 14);
      await tester.pump();

      final beyond = map(tester).highlightBeyond;
      expect(beyond, isNotNull);
      expect(beyond, contains('11.02'));
      expect(beyond, isNot(contains('[[[11.0,48.0]')));
      await finish(tester);
    });

    testWidgets('a tap on the shared stretch marks no extension', (
      tester,
    ) async {
      await twoRides(tester);

      map(tester).onTap!((lat: 48.0, lng: 11.005), 14);
      await tester.pump();

      expect(map(tester).highlight, isNotNull);
      expect(map(tester).highlightBeyond, isNull);
      await finish(tester);
    });

    testWidgets('a follow that stayed on its route marks no extension', (
      tester,
    ) async {
      final original = await _ride(db, lat: 48.0, durationMs: 800);
      await _ride(
        db,
        lat: 48.0,
        date: 2,
        followed: original,
        coverage: 1,
        durationMs: 1000,
      );
      await pump(tester, view: 'map');
      await settle(tester);

      map(tester).onTap!((lat: 48.0, lng: 11.005), 14);
      await tester.pump();

      expect(map(tester).highlightBeyond, isNull);
      await finish(tester);
    });
  });

  testWidgets('a lost position stream shows the location hint (#110)', (
    tester,
  ) async {
    await _ride(db);
    await pump(tester, view: 'map', locator: _Locator(const LocateDenied()));
    await settle(tester);
    container.read(locationEnabledProvider.notifier).enable();
    await tester.pump();
    container.read(locationEnabledProvider.notifier).lose();
    await tester.pump();
    expect(find.text('Location is no longer available.'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an empty history under a search keeps the note and offers no '
      'reset (#122)', (tester) async {
    await pump(tester, view: 'map');
    container.read(historyFilterProvider.notifier).setQuery('loop');
    await settle(tester);
    expect(find.text('No rides yet'), findsOneWidget);
    expect(find.text('Reset filters'), findsNothing);
    expect(find.text('No rides match your filters'), findsNothing);
    await finish(tester);
  });

  testWidgets('opening the map after a filter changed in the list builds '
      'cleanly (#126)', (tester) async {
    await _ride(db, title: 'Loop');
    await _ride(db, title: 'Other', date: 2);
    await pump(tester, view: 'map');
    await settle(tester);
    // Back to the list: the overview is paused there.
    await tester.tap(find.text('List'));
    await settle(tester);
    container.read(historyFilterProvider.notifier).setQuery('Loop');
    await settle(tester);
    await tester.tap(find.text('Map'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('native map'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('coming back to a stored map after rides changed builds '
      'cleanly (#126)', (tester) async {
    await _ride(db, title: 'Loop');
    await pump(tester, view: 'map');
    await settle(tester);
    // Away from the History tab: the overview pauses.
    await tester.pumpWidget(appOf(screen: false));
    await settle(tester);
    await _ride(db, title: 'New', date: 2);
    await settle(tester);
    await tester.pumpWidget(appOf());
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('native map'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an empty history still offers the switch: the map shows with '
      'a note that there are no rides', (tester) async {
    await pump(tester, view: 'map');
    await settle(tester);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('List'), findsOneWidget);
    expect(find.text('native map'), findsOneWidget);
    expect(find.text('No rides yet'), findsOneWidget);
    // No activity to pick: no activity menu.
    expect(find.text('All activities'), findsNothing);
    await finish(tester);
  });

  testWidgets('an empty history lists "No rides yet" with the switch on top', (
    tester,
  ) async {
    await pump(tester);
    await settle(tester);
    expect(find.text('No rides yet'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('native map'), findsNothing);
    await tester.tap(find.text('Map'));
    await settle(tester);
    expect(find.text('native map'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the rides of one route share one card with the best ride', (
    tester,
  ) async {
    final original = await _ride(db, title: 'Original', durationMs: 900);
    await _ride(
      db,
      title: 'Faster follow',
      followed: original,
      durationMs: 800,
      coverage: 1,
      date: 2,
      lat: 48,
    );
    await pump(tester, view: 'map');
    await settle(tester);

    container.read(mapSelectionProvider.notifier).tap(_tap, 14);
    await settle(tester);
    // One route, one card: no pager, the best ride, a count that opens the group.
    expect(find.text('1 of 2 routes'), findsNothing);
    expect(find.text('Faster follow'), findsOneWidget);
    expect(find.text('Original'), findsNothing);
    expect(find.text('Best time'), findsOneWidget);
    expect(find.text('2 rides'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(find.text('2 rides'), findsNothing);
    await finish(tester);
  });

  testWidgets('a ride the map filter hides loses its card', (tester) async {
    await _ride(db, title: 'Board ride', type: 'LONGBOARD');
    await _ride(db, title: 'Powder day', type: 'SKI', date: 2, lat: 48);
    await pump(tester, view: 'map');
    await settle(tester);
    container.read(mapSelectionProvider.notifier).tap(_tap, 14);
    await settle(tester);
    expect(find.text('Powder day'), findsOneWidget);

    container.read(mapActivitiesProvider.notifier).set({
      ActivityType.longboard,
    });
    await settle(tester);
    expect(find.text('Powder day'), findsNothing);
    expect(find.text('Board ride'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('overlapping routes under the tap give one card, no paging', (
    tester,
  ) async {
    await _ride(db, title: 'Alpha', date: 2, lat: 48);
    await _ride(db, title: 'Beta', date: 1, lat: 48);
    await pump(tester, view: 'map');
    await settle(tester);

    container.read(mapSelectionProvider.notifier).tap(_tap, 14);
    await settle(tester);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    expect(find.byTooltip('Next route'), findsNothing);

    await tester.fling(
      find.byType(MapPreviewCard),
      const Offset(-300, 0),
      1000,
    );
    await tester.pump();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    await finish(tester);
  });

  group('area pager (#195)', () {
    Future<void> setUpRides(WidgetTester tester) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'Near', date: 1, lat: 48.0);
      await _ride(db, title: 'Far', date: 2, lat: 48.05);
      await pump(tester, view: 'map');
      await settle(tester);
      container.read(mapAreaProvider.notifier).setPin((lat: 48.0, lng: 11.0));
      container.read(mapAreaProvider.notifier).setRadius(10);
      await settle(tester);
    }

    testWidgets('a pin opens the nearest route first', (tester) async {
      await setUpRides(tester);
      expect(find.text('Near'), findsOneWidget);
      expect(find.text('Far'), findsNothing);
      expect(find.textContaining('1 of 2'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('a sideways swipe moves between the routes', (tester) async {
      await setUpRides(tester);
      await tester.fling(
        find.byType(MapPreviewCard),
        const Offset(-300, 0),
        1000,
      );
      await settle(tester);
      expect(find.text('Far'), findsOneWidget);
      expect(find.textContaining('2 of 2'), findsOneWidget);
      await tester.fling(
        find.byType(MapPreviewCard),
        const Offset(300, 0),
        1000,
      );
      await settle(tester);
      expect(find.text('Near'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('the card closes and stays closed until the pin changes', (
      tester,
    ) async {
      await setUpRides(tester);
      await tester.tap(find.byTooltip('Close'));
      await settle(tester);
      expect(find.byType(MapPreviewCard), findsNothing);
      container.read(historyFilterProvider.notifier).setQuery('Far');
      await settle(tester);
      expect(find.byType(MapPreviewCard), findsNothing);
      container.read(mapAreaProvider.notifier).setRadius(20);
      await settle(tester);
      expect(find.byType(MapPreviewCard), findsOneWidget);
      await finish(tester);
    });

    testWidgets('without a pin there is no pager', (tester) async {
      await setUpRides(tester);
      container.read(mapAreaProvider.notifier).clear();
      await settle(tester);
      container.read(mapSelectionProvider.notifier).tap(_tap, 14);
      await settle(tester);
      expect(find.textContaining(' of '), findsNothing);
      await finish(tester);
    });
  });

  testWidgets(
    'unticking a type in the activity menu leaves the list as it is',
    (tester) async {
      await _ride(db, title: 'Board ride', type: 'LONGBOARD');
      await _ride(db, title: 'Powder day', type: 'SKI', date: 2);
      await pump(tester, view: 'map');
      await settle(tester);

      expect(find.text('2 routes'), findsOneWidget);
      await tester.tap(find.byTooltip('Activities'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ski'));
      await tester.pumpAndSettle();
      // The menu stays open while ticking; the button shows the new count.
      expect(find.text('Ski'), findsOneWidget);
      expect(find.text('1 of 2 routes'), findsOneWidget);
      expect(
        container.read(mapActivitiesProvider),
        ActivityType.values.toSet()..remove(ActivityType.ski),
      );
      await tester.tap(find.byTooltip('Activities'));
      await tester.pumpAndSettle();
      await settle(tester);
      await tester.tap(find.text('List'));
      await settle(tester);

      // The History list has its own activity filter, untouched.
      expect(container.read(historyFilterProvider).activities, isEmpty);
      expect(find.text('Board ride'), findsOneWidget);
      expect(find.text('Powder day'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets('followed rides are not counted, only unique routes', (
    tester,
  ) async {
    final original = await _ride(db, title: 'Hill run');
    await _ride(db, title: 'Hill run again', followed: original, date: 2);
    await _ride(db, title: 'Zeta', date: 3);
    await pump(tester, view: 'map');
    await settle(tester);

    container.read(historyFilterProvider.notifier).setQuery('Hill');
    await settle(tester);
    expect(find.text('1 of 2 routes'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('rides on one line without a follow link count as one route', (
    tester,
  ) async {
    await _ride(db, title: 'Run one', lat: 48);
    await _ride(db, title: 'Run two', date: 2, lat: 48.0002);
    await _ride(db, title: 'Elsewhere', date: 3, lat: 49);
    await pump(tester, view: 'map');
    await settle(tester);

    // Three rides, two lines: the two runs are 22 m apart.
    expect(find.text('2 routes'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a cleared search brings the shown set back without a rebuild', (
    tester,
  ) async {
    await _ride(db, title: 'Alpha ride');
    await _ride(db, title: 'Beta ride', date: 2);
    await pump(tester, view: 'map');
    await settle(tester);
    final before = container.read(overviewProvider).value!.data;
    expect(before, isNotNull);

    container.read(historyFilterProvider.notifier).setQuery('Nowhere');
    await settle(tester);
    container.read(historyFilterProvider.notifier).setQuery('');
    await settle(tester);
    // The same built data: nothing blinks while it is computed again (#127).
    expect(
      identical(container.read(overviewProvider).value!.data, before),
      isTrue,
    );
    await finish(tester);
  });

  testWidgets('a header search that hides rides shows "n of m rides"', (
    tester,
  ) async {
    await _ride(db, title: 'Alpha ride');
    await _ride(db, title: 'Beta ride', date: 2);
    await pump(tester, view: 'map');
    await settle(tester);
    expect(find.text('1 of 2 routes'), findsNothing);

    container.read(historyFilterProvider.notifier).setQuery('Alpha');
    await settle(tester);
    expect(find.text('1 of 2 routes'), findsOneWidget);

    container.read(historyFilterProvider.notifier).setQuery('');
    await settle(tester);
    expect(find.text('1 of 2 routes'), findsNothing);
    await finish(tester);
  });

  testWidgets('the header activity filter does not hide rides on the map', (
    tester,
  ) async {
    await _ride(db, title: 'Board ride', type: 'LONGBOARD');
    await _ride(db, title: 'Powder day', type: 'SKI', date: 2);
    await pump(tester, view: 'map');
    await settle(tester);
    container
        .read(historyFilterProvider.notifier)
        .toggleActivity(ActivityType.ski);
    await settle(tester);
    // The header's activity filter is not one the map uses: no "n of m".
    expect(find.textContaining(' of 2 routes'), findsNothing);
    expect(find.text('2 routes'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the map opens on the rider\'s own activity, still changeable', (
    tester,
  ) async {
    await _ride(db, title: 'Board ride', type: 'LONGBOARD');
    await _ride(db, title: 'Powder day', type: 'SKI', date: 2);
    await pump(tester, view: 'map', own: 'SKI');
    await settle(tester);

    expect(find.text('1 of 2 routes'), findsOneWidget);
    expect(container.read(mapActivitiesProvider), {ActivityType.ski});
    // The list is not narrowed by it.
    expect(container.read(historyFilterProvider).activities, isEmpty);

    // Tick the other one on, then the own one off: the rider decides.
    await tester.tap(find.byTooltip('Activities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Longboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ski'));
    await tester.pumpAndSettle();
    expect(container.read(mapActivitiesProvider), {ActivityType.longboard});
    await finish(tester);
  });

  testWidgets('the all row ticks every type or none, the last one can go too', (
    tester,
  ) async {
    await _ride(db, title: 'Board ride', type: 'LONGBOARD');
    await _ride(db, title: 'Powder day', type: 'SKI', date: 2);
    await pump(tester, view: 'map');
    await settle(tester);

    await tester.tap(find.byTooltip('Activities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All activities'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 routes'), findsOneWidget);
    expect(container.read(mapActivitiesProvider), isEmpty);
    await tester.tap(find.text('All activities'));
    await tester.pumpAndSettle();
    expect(find.text('2 routes'), findsOneWidget);
    expect(container.read(mapActivitiesProvider), isNull);

    // One type on, then off again: nothing is switched back on behind it.
    await tester.tap(find.text('Ski'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Longboard'));
    await tester.pumpAndSettle();
    expect(
      container.read(mapActivitiesProvider),
      ActivityType.values.toSet()
        ..remove(ActivityType.ski)
        ..remove(ActivityType.longboard),
    );
    await finish(tester);
  });

  group('camera framing', () {
    OverviewMap map(WidgetTester tester) =>
        tester.widget<OverviewMap>(find.byType(OverviewMap));

    testWidgets('a header filter change frames the new set, once', (
      tester,
    ) async {
      // The native map is replaced, but the OverviewMap widget stays in the
      // tree: its inputs are what the camera follows.
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 52, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      final first = map(tester).frameToken;
      expect(map(tester).bounds!.south, 48);

      container.read(historyFilterProvider.notifier).setQuery('North');
      await settle(tester);
      expect(map(tester).frameToken, isNot(first));
      expect(map(tester).bounds!.south, 52);
      final framed = map(tester).frameToken;

      // Not filters that select rides: sort, a favourite, a radius.
      container
          .read(historyFilterProvider.notifier)
          .setSort(SortOrder.distance);
      await settle(tester);
      expect(map(tester).frameToken, framed);
      await finish(tester);
    });

    testWidgets('with an area set a header search leaves the camera alone', (
      tester,
    ) async {
      // The camera belongs to the area (#121): typing a search after a place
      // search must not zoom away from the circle, found rides or not.
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 48.01, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      container.read(mapAreaProvider.notifier).setPin((lat: 48.0, lng: 11.0));
      await settle(tester);
      final before = map(tester).frameToken;

      container.read(historyFilterProvider.notifier).setQuery('North');
      await settle(tester);
      container.read(historyFilterProvider.notifier).setQuery('Nowhere');
      await settle(tester);
      expect(map(tester).frameToken, before);
      await finish(tester);
    });

    testWidgets('framing keeps clear of the controls on top (#118)', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', lat: 48);
      await pump(tester, view: 'map');
      await settle(tester);
      final plain = map(tester).frameInsetTop;
      expect(plain, greaterThan(0));

      container.read(mapAreaProvider.notifier).setPin((lat: 48.0, lng: 11.0));
      await settle(tester);
      expect(map(tester).frameInsetTop, greaterThan(plain));
      await finish(tester);
    });

    testWidgets('removing the pin frames the rides again (#118)', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', lat: 48);
      await _ride(db, title: 'North', lat: 48.01, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      // The pin keeps both rides: the set is the same before and after, yet
      // the camera moved to the circle in between.
      container.read(mapAreaProvider.notifier).setPin((lat: 48.0, lng: 11.0));
      await settle(tester);
      final withPin = map(tester).frameToken;

      container.read(mapAreaProvider.notifier).clear();
      await settle(tester);
      expect(map(tester).frameToken, isNot(withPin));
      await finish(tester);
    });

    testWidgets('a gesture before the new set arrives cancels the frame', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 52, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      final first = map(tester).frameToken;

      container.read(historyFilterProvider.notifier).setQuery('North');
      map(tester).onUserMoved!();
      await settle(tester);
      expect(map(tester).bounds!.south, 52);
      expect(map(tester).frameToken, first);
      await finish(tester);
    });

    testWidgets('a filter change that keeps the set leaves no frame waiting', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 52, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      final first = map(tester).frameToken;

      // Both titles contain "th": the same rides stay.
      container.read(historyFilterProvider.notifier).setQuery('th');
      await settle(tester);
      expect(map(tester).frameToken, first);
      // A later change of the set by the activity menu does not frame.
      container.read(mapActivitiesProvider.notifier).set({ActivityType.ski});
      await settle(tester);
      expect(map(tester).bounds!.south, 52);
      expect(map(tester).frameToken, first);
      await finish(tester);
    });

    testWidgets('ticking activities never moves the camera', (tester) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 52, date: 2);
      await pump(tester, view: 'map');
      await settle(tester);
      final first = map(tester).frameToken;

      final n = container.read(mapActivitiesProvider.notifier);
      for (final types in <Set<ActivityType>?>[
        {ActivityType.ski},
        {ActivityType.longboard},
        <ActivityType>{},
        null,
      ]) {
        n.set(types);
        await settle(tester);
        expect(map(tester).frameToken, first, reason: '$types');
      }
      await finish(tester);
    });

    testWidgets('the start on my own activity frames its rides once', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db, title: 'South', type: 'LONGBOARD', lat: 48);
      await _ride(db, title: 'North', type: 'SKI', lat: 52, date: 2);
      await pump(tester, view: 'map', own: 'SKI');
      await settle(tester);
      expect(container.read(mapActivitiesProvider), {ActivityType.ski});
      expect(map(tester).bounds!.south, 52);
      expect(map(tester).frameToken, greaterThan(0));
      await finish(tester);
    });

    testWidgets('moving the radius does not move the camera', (tester) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db);
      await pump(tester, view: 'map');
      await settle(tester);
      container.read(mapAreaProvider.notifier).setPin((lat: 48.0, lng: 11.0));
      await settle(tester);
      final framed = map(tester).frameToken;
      container.read(mapAreaProvider.notifier).setRadius(20);
      await settle(tester);
      expect(map(tester).frameToken, framed);
      await finish(tester);
    });
  });

  group('camera memory', () {
    OverviewMap map(WidgetTester tester) =>
        tester.widget<OverviewMap>(find.byType(OverviewMap));

    testWidgets('leaving the map and coming back restores the camera', (
      tester,
    ) async {
      OverviewMap.debugMapBuilderOverride = (_) => const SizedBox();
      await _ride(db);
      await pump(tester, view: 'map');
      await settle(tester);
      expect(map(tester).restoreCamera, isNull);

      map(tester).onCameraIdle!((lat: 48.5, lng: 11.7), 12.5);
      await tester.tap(find.text('List'));
      await settle(tester);
      expect(find.byType(OverviewMap), findsNothing);

      await tester.tap(find.text('Map'));
      await settle(tester);
      expect(map(tester).restoreCamera, (
        center: (lat: 48.5, lng: 11.7),
        zoom: 12.5,
      ));
      await finish(tester);
    });
  });
}
