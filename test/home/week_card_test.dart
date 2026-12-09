import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/stats_period.dart';
import 'package:retrail/features/home/week_card.dart';
import 'package:retrail/features/stats/stats_model.dart';
import 'package:retrail/l10n/app_localizations.dart';

import '../domain/domain_test_helpers.dart';

Future<void> _pump(
  WidgetTester tester,
  StatsModel model,
  String lang, {
  VoidCallback? onSwitch,
}) => tester.pumpWidget(
  MaterialApp(
    locale: Locale(lang),
    theme: buildTheme(Brightness.light),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: WeekCard(model: model, onTap: () {}, onSwitch: onSwitch ?? () {}),
    ),
  ),
);

void main() {
  final now = DateTime(2026, 12, 9, 12);

  testWidgets('a week without rides still names its days', (tester) async {
    await _pump(tester, buildStatsModel(const [], null, now), 'de');
    for (final day in ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('Skate'), findsOneWidget);
    expect(find.text('diese Woche'), findsOneWidget);
  });

  testWidgets('the card names the single sport of the newest ride', (
    tester,
  ) async {
    final at = DateTime(2026, 12, 8, 10);
    final ride = buildRide(
      rideId: 1,
      typ: 'SKI',
      startTime: at.millisecondsSinceEpoch,
      endTime: at.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      date: at.millisecondsSinceEpoch,
      distanceMetres: 5000,
      durationMs: 3600000,
      avgSpeedKmh: 5,
      maxSpeedKmh: 10,
      descentM: 640,
    );
    await _pump(tester, buildStatsModel([ride], null, now), 'en');
    expect(find.text('Ski'), findsOneWidget);
    expect(find.text('this week'), findsOneWidget);
    expect(find.text('640 m ↓'), findsOneWidget);
  });

  testWidgets('the pill shows it can be switched and calls onSwitch', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var switched = 0;
    await _pump(
      tester,
      buildStatsModel(const [], null, now),
      'en',
      onSwitch: () => switched++,
    );
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
    expect(
      tester.getSemantics(find.byIcon(Icons.swap_horiz)).label,
      'Switch to Snow',
    );
    await tester.tap(find.byIcon(Icons.swap_horiz));
    expect(switched, 1);
    semantics.dispose();
  });

  test('a view with a group defaults to that group', () {
    final at = DateTime(2026, 12, 8, 10);
    final ride = buildRide(
      rideId: 1,
      typ: 'LONGBOARD',
      startTime: at.millisecondsSinceEpoch,
      endTime: at.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      date: at.millisecondsSinceEpoch,
      distanceMetres: 5000,
      durationMs: 3600000,
      avgSpeedKmh: 5,
      maxSpeedKmh: 10,
    );
    final model = buildStatsModel(
      [ride],
      StatsView(
        period: StatsPeriod.containing(StatsPeriodKind.week, now),
        selection: const ActivitySelection.group(ActivityGroup.snow),
      ),
      now,
    );
    expect(model.selection, const ActivitySelection.group(ActivityGroup.snow));
    expect(model.data.total, 0);
  });
}
