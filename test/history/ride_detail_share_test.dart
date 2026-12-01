import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/db/ride_with_trackpoints.dart';
import 'package:retrail/domain/ride_stats.dart';
import 'package:retrail/features/history/ride_detail_dialog.dart';
import 'package:retrail/l10n/app_localizations.dart';

import '../support/live_map_stub.dart';

const _ride = Ride(
  rideId: 1,
  description: 'Morning roll',
  typ: 'LONGBOARD',
  startTime: 0,
  endTime: 600000,
  date: 1718193600000,
  comment: null,
  isFavorite: false,
  favoritedAt: null,
  hasRoute: true,
);

List<Trackpoint> _points(int n) => [
  for (var i = 0; i < n; i++)
    Trackpoint(
      trackpointId: i,
      rideId: 1,
      latitude: 48 + i * 0.001,
      longitude: 11,
      timestamp: i,
    ),
];

Widget _dialog(int points, ValueChanged<Rect?>? onShare) => MaterialApp(
  theme: buildTheme(Brightness.light),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: RideDetailDialog(
      rwt: RideWithTrackpoints(ride: _ride, trackpoints: _points(points)),
      stats: const RideStats(
        durationMs: 1,
        distanceMetres: 1,
        maxSpeedKmh: 1,
        avgSpeedKmh: 1,
      ),
      onDismiss: () {},
      onShareRoute: onShare,
    ),
  ),
);

void main() {
  useStubLiveMap();

  void narrowView(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Share route shows with a route and fires with its place', (
    tester,
  ) async {
    narrowView(tester);
    Rect? origin;
    var calls = 0;
    await tester.pumpWidget(
      _dialog(2, (r) {
        calls++;
        origin = r;
      }),
    );
    await tester.tap(find.text('Share route'));
    expect(calls, 1);
    expect(origin, isNotNull);
    expect(origin!.isEmpty, isFalse);
  });

  for (final (name, points, callback) in [
    ('no callback', 2, false),
    ('no points', 0, true),
    ('one point', 1, true),
  ]) {
    testWidgets('no Share route button: $name', (tester) async {
      narrowView(tester);
      await tester.pumpWidget(_dialog(points, callback ? (_) {} : null));
      expect(find.text('Share route'), findsNothing);
    });
  }
}
