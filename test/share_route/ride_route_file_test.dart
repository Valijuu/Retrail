import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/share_route/ride_route_file.dart';
import 'package:retrail/features/share_route/route_file_sharer.dart';
import 'package:retrail/features/share_route/share_ride_route.dart';
import 'package:retrail/l10n/app_localizations.dart';

Ride _ride({String? description = 'Morning roll', String? typ = 'LONGBOARD'}) =>
    Ride(
      rideId: 7,
      description: description,
      typ: typ,
      startTime: DateTime(2026, 6, 16, 8, 30).millisecondsSinceEpoch,
      endTime: null,
      date: DateTime(2026, 6, 16, 8, 30).millisecondsSinceEpoch,
      comment: null,
      isFavorite: false,
      favoritedAt: null,
      hasRoute: true,
    );

List<Trackpoint> _points(int n) => [
  for (var i = 0; i < n; i++)
    Trackpoint(
      trackpointId: i,
      rideId: 7,
      latitude: 48 + i * 1e-5,
      longitude: 11,
      timestamp: i * 1000,
    ),
];

class _FakeSharer implements RouteFileSharer {
  final shared = <String>[];
  Rect? origin;
  bool fail = false;

  @override
  Future<void> shareFile(String path, {Rect? origin}) async {
    if (fail) throw StateError('no share sheet');
    shared.add(path);
    this.origin = origin;
  }
}

void main() {
  late Directory dir;

  setUpAll(() => initializeDateFormatting('en'));

  setUp(() => dir = Directory.systemTemp.createTempSync('retrail_share_'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('routeFileName', () {
    test('is made from the ride date and time, never from the title', () {
      final name = routeFileName(_ride(description: '../../etc/passwd'));
      expect(name, 'retrail-20260616-0830.gpx');
    });
  });

  group('writeRideRouteFile', () {
    test('writes the whole recorded route, title and activity', () async {
      final path = await writeRideRouteFile(
        ride: _ride(),
        trackpoints: _points(500),
        directory: dir,
        locale: 'en',
      );
      expect(path, '${dir.path}/retrail-20260616-0830.gpx');
      final read = readGpxBytes(File(path).readAsBytesSync());
      expect(read, isA<GpxRoute>());
      final route = (read as GpxRoute).route;
      expect(route.points, hasLength(500));
      expect(route.title, 'Morning roll');
      expect(route.activityType, ActivityType.longboard);
      expect(route.points.first.lat, closeTo(48, 1e-6));
      expect(route.points.last.lat, closeTo(48 + 499 * 1e-5, 1e-6));
    });

    test('a ride without a description is titled by its date', () async {
      final path = await writeRideRouteFile(
        ride: _ride(description: null),
        trackpoints: _points(3),
        directory: dir,
        locale: 'en',
      );
      final xml = utf8.decode(File(path).readAsBytesSync());
      expect(xml, contains('2026'));
    });
  });

  group('shareRideRoute', () {
    Future<void> pumpShare(
      WidgetTester tester,
      _FakeSharer sharer,
      List<Trackpoint> points,
      Rect? origin,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [routeFileSharerProvider.overrideWithValue(sharer)],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => shareRideRoute(
                    context,
                    ref,
                    ride: _ride(),
                    trackpoints: points,
                    origin: origin,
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
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
    }

    testWidgets('hands the written file to the share sheet', (tester) async {
      final sharer = _FakeSharer();
      const origin = Rect.fromLTWH(1, 2, 3, 4);
      await pumpShare(tester, sharer, _points(5), origin);
      expect(sharer.shared, ['${dir.path}/retrail-20260616-0830.gpx']);
      expect(sharer.origin, origin);
      expect(File(sharer.shared.single).existsSync(), isTrue);
    });

    testWidgets('a failing share sheet shows a message', (tester) async {
      final sharer = _FakeSharer()..fail = true;
      await pumpShare(tester, sharer, _points(5), null);
      expect(find.text('The route could not be shared.'), findsOneWidget);
    });
  });
}
