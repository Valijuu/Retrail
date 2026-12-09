import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/core/widgets/wheel_picker.dart';
import 'package:retrail/data/db/app_database.dart' show Ride;
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/home/home_providers.dart' show nowMsProvider;
import 'package:retrail/features/shell/history_request.dart';
import 'package:retrail/features/stats/stats_providers.dart';
import 'package:retrail/features/stats/stats_screen.dart';
import 'package:retrail/features/stats/widgets/stats_chart.dart';
import 'package:retrail/l10n/app_localizations.dart';

import '../domain/domain_test_helpers.dart';

final _now = DateTime(2026, 12, 9, 12);

Ride _ride(
  DateTime at, {
  String typ = 'LONGBOARD',
  double km = 5,
  double? descent,
  int id = 1,
}) => buildRide(
  rideId: id,
  typ: typ,
  startTime: at.millisecondsSinceEpoch,
  endTime: at.add(const Duration(hours: 1)).millisecondsSinceEpoch,
  date: at.millisecondsSinceEpoch,
  distanceMetres: km * 1000,
  durationMs: 3600000,
  avgSpeedKmh: km,
  maxSpeedKmh: 10,
  descentM: descent,
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  List<Ride> rides, {
  ActivitySelection? homeSelection,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/stats', builder: (_, _) => const StatsScreen()),
    ],
  );
  final container = ProviderContainer(
    overrides: [
      statsRidesProvider.overrideWith((ref) => Stream.value(rides)),
      nowMsProvider.overrideWithValue(() => _now.millisecondsSinceEpoch),
      if (homeSelection != null)
        homeSelectionProvider.overrideWith(
          () => _FixedSelection(homeSelection),
        ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('en'),
        theme: buildTheme(Brightness.light),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  router.push('/stats');
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return container;
}

class _FixedSelection extends HomeSelectionNotifier {
  _FixedSelection(this.selection);
  final ActivitySelection selection;
  @override
  ActivitySelection? build() => selection;
}

void main() {
  testWidgets('opens on the group of the newest ride: Snow, week, descent', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10), typ: 'SKI', descent: 640),
      _ride(DateTime(2026, 12, 2, 10), id: 2),
    ]);
    expect(find.text('Ski'), findsOneWidget); // chip names the only snow type
    expect(find.text('Descent'), findsOneWidget);
    expect(find.text('640 m ↓'), findsWidgets);
  });

  testWidgets('opens on the group the Home card was switched to', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10)),
    ], homeSelection: const ActivitySelection.group(ActivityGroup.snow));
    expect(find.text('Descent'), findsOneWidget);
    expect(find.text('0 m ↓'), findsWidgets);
  });

  testWidgets('the activity sheet lists both groups with every type', (
    tester,
  ) async {
    await _pump(tester, [_ride(DateTime(2026, 12, 8, 10))]);
    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    expect(find.text('Skate'), findsOneWidget);
    expect(find.text('Snow'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BottomSheet), matching: find.text('All')),
      findsNWidgets(2),
    );
    expect(find.text('Other'), findsOneWidget);
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(find.text('0.0 km'), findsWidgets);
  });

  testWidgets('a pick in the statistics becomes the Home card selection', (
    tester,
  ) async {
    final container = await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10)),
      _ride(DateTime(2026, 12, 2, 10), typ: 'SKI', descent: 300, id: 2),
    ]);
    expect(container.read(homeSelectionProvider), isNull);

    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ski'));
    await tester.pumpAndSettle();

    expect(
      container.read(homeSelectionProvider),
      ActivitySelection.type(ActivityType.ski),
    );
  });

  testWidgets('opens on the selection the Home card shows', (tester) async {
    await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10)),
      _ride(DateTime(2026, 12, 2, 10), typ: 'SKI', descent: 300, id: 2),
      _ride(DateTime(2026, 12, 3, 10), typ: 'SNOWBOARD', descent: 200, id: 3),
    ], homeSelection: ActivitySelection.type(ActivityType.snowboard));
    expect(find.text('Snowboard'), findsOneWidget);
  });

  Future<void> turn(WidgetTester tester, int column, int rows) async {
    await tester.drag(
      find.byKey(WheelPicker.columnKey(column)),
      Offset(0, -WheelPicker.itemExtent * rows),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the week wheel picks an earlier week on Confirm', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2026, 11, 18, 10)),
      _ride(DateTime(2026, 12, 8, 10), id: 2),
    ]);
    await tester.tap(find.text('Dec 7 – Dec 13, 2026'));
    await tester.pumpAndSettle();
    expect(find.text('W50 · Dec 7 – Dec 13'), findsOneWidget);
    expect(find.text('W46 · Nov 9 – Nov 15'), findsNothing); // before the rides

    await turn(tester, 0, -3);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Nov 16 – Nov 22, 2026'), findsOneWidget);
  });

  testWidgets('Cancel keeps the shown week', (tester) async {
    await _pump(tester, [
      _ride(DateTime(2026, 11, 18, 10)),
      _ride(DateTime(2026, 12, 8, 10), id: 2),
    ]);
    await tester.tap(find.text('Dec 7 – Dec 13, 2026'));
    await tester.pumpAndSettle();
    await turn(tester, 0, -3);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 7 – Dec 13, 2026'), findsOneWidget);
  });

  testWidgets('a week around the new year belongs to its ISO year', (
    tester,
  ) async {
    await _pump(tester, [_ride(DateTime(2025, 12, 30, 10))]);
    await tester.tap(find.text('Dec 7 – Dec 13, 2026'));
    await tester.pumpAndSettle();
    await turn(tester, 0, -49);
    expect(find.text('W1 · Dec 29 – Jan 4'), findsOneWidget);
    expect(find.text('2025'), findsNothing);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 29 – Jan 4, 2026'), findsOneWidget);
  });

  testWidgets('the month wheel lists only months with rides up to now', (
    tester,
  ) async {
    await _pump(tester, [_ride(DateTime(2026, 10, 8, 10))]);
    await tester.tap(find.text('M'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();
    expect(find.text('September'), findsNothing);

    await turn(tester, 0, -2);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
  });

  testWidgets('turning the year keeps the month, also in a shorter year', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2024, 6, 8, 10)),
      _ride(DateTime(2026, 11, 8, 10), id: 2),
    ]);
    await tester.tap(find.text('M'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('December 2026'));
    await tester.pumpAndSettle();
    await turn(tester, 0, -1); // November 2026
    await turn(tester, 1, -2); // 2024: June to December only
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('November 2024'), findsOneWidget);
  });

  testWidgets('turning the year shows that year\'s dates for the same week', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2025, 1, 8, 10)),
      _ride(DateTime(2026, 12, 8, 10), id: 2),
    ]);
    await tester.tap(find.text('Dec 7 – Dec 13, 2026'));
    await tester.pumpAndSettle();
    await turn(tester, 0, -38); // W50 back to W12 of 2026
    expect(find.text('W12 · Mar 16 – Mar 22'), findsOneWidget);

    await turn(tester, 1, -1); // 2025
    expect(find.text('W12 · Mar 17 – Mar 23'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Mar 17 – Mar 23, 2025'), findsOneWidget);
  });

  testWidgets('the year wheel picks a year alone', (tester) async {
    await _pump(tester, [_ride(DateTime(2024, 6, 8, 10))]);
    await tester.tap(find.text('Y'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    expect(find.byKey(WheelPicker.columnKey(1)), findsNothing);
    await turn(tester, 0, -2);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('2024'), findsOneWidget);
  });

  testWidgets('switching the kind keeps the period: week to year', (
    tester,
  ) async {
    await _pump(tester, [_ride(DateTime(2026, 12, 8, 10))]);
    await tester.tap(find.text('Y'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2026'), findsOneWidget);
  });

  testWidgets('the back arrow is disabled at the earliest period', (
    tester,
  ) async {
    await _pump(tester, [_ride(DateTime(2026, 12, 8, 10))]);
    final back = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left),
    );
    final forward = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(back.onPressed, isNull);
    expect(forward.onPressed, isNull);
  });

  testWidgets('paging back shows the earlier week and its rides', (
    tester,
  ) async {
    await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10)),
      _ride(DateTime(2026, 11, 25, 10), km: 7, id: 2),
    ]);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('7.0 km'), findsWidgets);
  });

  testWidgets('an empty period shows 0 and no error', (tester) async {
    await _pump(tester, [_ride(DateTime(2026, 11, 25, 10))]);
    expect(find.text('0.0 km'), findsOneWidget);
    expect(find.byType(StatsChart), findsOneWidget);
  });

  testWidgets('snow rides without descent are flagged', (tester) async {
    await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10), typ: 'SKI'),
      _ride(DateTime(2026, 12, 7, 10), typ: 'SKI', id: 2),
    ]);
    expect(find.text('2 rides without elevation'), findsOneWidget);
  });

  testWidgets('tapping a bar shows its label and value', (tester) async {
    await _pump(tester, [_ride(DateTime(2026, 12, 9, 10), km: 4)]);
    // Wednesday is the third of seven bars.
    final chart = tester.getRect(find.byType(StatsChart));
    await tester.tapAt(
      Offset(chart.left + chart.width * 2.5 / 7, chart.center.dy),
    );
    await tester.pump();
    expect(find.text('Wed · 4.0 km'), findsOneWidget);

    await tester.tapAt(const Offset(200, 120)); // the header, outside the chart
    await tester.pump();
    expect(find.text('Wed · 4.0 km'), findsNothing);
  });

  testWidgets('Show in History hands the period and the types to the shell', (
    tester,
  ) async {
    final c = await _pump(tester, [
      _ride(DateTime(2026, 12, 8, 10)),
      _ride(DateTime(2026, 12, 7, 10), typ: 'SKI', id: 2, descent: 100),
    ]);
    await tester.tap(find.text('Show in History'));
    await tester.pumpAndSettle();
    final request = c.read(historyFilterRequestProvider)!;
    expect(request.range, isNotNull);
    expect(
      DateTime.fromMillisecondsSinceEpoch(request.range!.$1),
      DateTime(2026, 12, 7),
    );
    expect(request.activities.map((a) => a.id), contains('LONGBOARD'));
    expect(request.activities.map((a) => a.id), isNot(contains('SKI')));
  });
}
