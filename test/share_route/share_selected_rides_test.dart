import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/db/trackpoint_dao.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/data/gpx/zip_reader.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/trackpoint_repository.dart';
import 'package:retrail/domain/ride_stats.dart';
import 'package:retrail/features/share_route/route_file_sharer.dart';
import 'package:retrail/features/share_route/share_selected_rides.dart';
import 'package:retrail/l10n/app_localizations.dart';

class _Points extends TrackpointRepository {
  _Points(AppDatabase db, this.byRide) : super(TrackpointDao(db));
  final Map<int, int> byRide;
  final loaded = <int>[];

  @override
  Stream<List<Trackpoint>> getForRide(int rideId) {
    loaded.add(rideId);
    return Stream.value([
      for (var i = 0; i < (byRide[rideId] ?? 0); i++)
        Trackpoint(
          isLift: false,
          trackpointId: i,
          rideId: rideId,
          latitude: 48 + i * 1e-4,
          longitude: 11,
          timestamp: i,
        ),
    ]);
  }
}

class _Sharer implements RouteFileSharer {
  final calls = <List<String>>[];

  @override
  Future<void> shareFiles(List<String> paths, {Rect? origin}) async =>
      calls.add(paths);
}

SelectedRide _ride(int id, {String? title, bool route = true}) => (
  ride: Ride(
    rideId: id,
    description: title ?? 'Ride $id',
    typ: 'LONGBOARD',
    startTime: DateTime(2026, 6, 16, 8, id % 60).millisecondsSinceEpoch,
    endTime: null,
    date: DateTime(2026, 6, 16, 8, id % 60).millisecondsSinceEpoch,
    comment: null,
    isFavorite: false,
    favoritedAt: null,
    hasRoute: route,
  ),
  stats: const RideStats(
    durationMs: 1,
    distanceMetres: 1500,
    maxSpeedKmh: 1,
    avgSpeedKmh: 1,
  ),
);

void main() {
  late Directory dir;
  late AppDatabase db;
  late _Sharer sharer;

  setUpAll(() => initializeDateFormatting('en'));
  setUp(() {
    dir = Directory.systemTemp.createTempSync('retrail_multi_');
    db = AppDatabase.memory();
    sharer = _Sharer();
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<bool?> run(
    WidgetTester tester,
    List<SelectedRide> rides,
    Map<int, int> points, {
    void Function(_Points repo)? onRepo,
    Future<void> Function()? whileDialog,
  }) async {
    final repo = _Points(db, points);
    onRepo?.call(repo);
    bool? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackpointRepositoryProvider.overrideWithValue(repo),
          routeFileSharerProvider.overrideWithValue(sharer),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => result = await shareSelectedRides(
                  context,
                  ref,
                  rides: rides,
                  directory: dir,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('go'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump();
    if (whileDialog != null) await whileDialog();
    return result;
  }

  testWidgets('several rides go as one ZIP that the import reads again', (
    tester,
  ) async {
    final result = await run(
      tester,
      [_ride(1), _ride(2), _ride(3)],
      {1: 5, 2: 6, 3: 7},
    );
    expect(result, isTrue);
    expect(sharer.calls, hasLength(1));
    final path = sharer.calls.single.single;
    expect(path, endsWith('.zip'));
    expect(path, contains('retrail-routes-'));
    final reads = readZipRoutes(File(path).readAsBytesSync());
    expect(reads, hasLength(3));
    expect(reads, everyElement(isA<GpxRoute>()));
    expect(
      [for (final r in reads) (r as GpxRoute).route.points.length],
      [5, 6, 7],
    );
    expect(find.text('Not all rides can be shared'), findsNothing);
  });

  testWidgets('one ride that can go stays a GPX file', (tester) async {
    await run(tester, [_ride(1), _ride(2, route: false)], {1: 5});
    await tester.tap(find.text('Share 1 ride'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    final path = sharer.calls.single.single;
    expect(path, endsWith('.gpx'));
    expect(readGpxBytes(File(path).readAsBytesSync()), isA<GpxRoute>());
  });

  testWidgets('rides with one point or no route are listed and left out', (
    tester,
  ) async {
    await run(
      tester,
      [
        _ride(1),
        _ride(2, title: 'One point'),
        _ride(3, title: 'Idle', route: false),
      ],
      {1: 5, 2: 1},
    );
    expect(find.text('Not all rides can be shared'), findsOneWidget);
    expect(
      find.textContaining('only one point or no route data'),
      findsOneWidget,
    );
    expect(find.text('One point'), findsOneWidget);
    expect(find.text('Idle'), findsOneWidget);
    expect(
      find.textContaining('Longboard · 1.50 km · 6/16/2026'),
      findsNWidgets(2),
    );
    expect(find.text('Share 1 ride'), findsOneWidget);
    expect(sharer.calls, isEmpty);
    await tester.tap(find.text('Share 1 ride'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    expect(sharer.calls.single, hasLength(1));
  });

  testWidgets('Cancel sends nothing', (tester) async {
    final result = await run(
      tester,
      [_ride(1), _ride(2, route: false)],
      {1: 5},
    );
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(sharer.calls, isEmpty);
    expect(result, isNull); // still waiting for the dialog result
  });

  testWidgets('23 rides: the first 20 go, 3 are listed as over the limit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _Points? repo;
    await run(
      tester,
      [for (var i = 1; i <= 23; i++) _ride(i)],
      {for (var i = 1; i <= 23; i++) i: 5},
      onRepo: (r) => repo = r,
    );
    expect(find.textContaining('More than 20 rides'), findsOneWidget);
    for (final id in [21, 22, 23]) {
      expect(find.text('Ride $id'), findsOneWidget);
    }
    expect(find.text('Share 20 rides'), findsOneWidget);
    // Only the 20 that go are read; the rest are over the limit anyway.
    expect(repo!.loaded, hasLength(20));
    await tester.tap(find.text('Share 20 rides'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await tester.pump();
    // Twenty rides, one archive.
    expect(sharer.calls.single.single, endsWith('.zip'));
    final zip = File(sharer.calls.single.single).readAsBytesSync();
    expect(readZipRoutes(zip), hasLength(20));
  });

  testWidgets('nothing that can go: it explains and sends nothing', (
    tester,
  ) async {
    await run(tester, [_ride(1, route: false), _ride(2)], {2: 1});
    expect(find.textContaining("can't be exported"), findsOneWidget);
    expect(find.text('Share 0 rides'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pump();
    expect(sharer.calls, isEmpty);
  });
}
