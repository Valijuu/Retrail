import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/features/home/week_card.dart';
import 'package:retrail/features/stats/stats_model.dart';
import 'package:retrail/l10n/app_localizations.dart';

import '../domain/domain_test_helpers.dart';

Future<void> _pump(WidgetTester tester, StatsModel model, String lang) =>
    tester.pumpWidget(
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
          body: WeekCard(model: model, onTap: () {}),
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
    expect(find.text('Rollsport · diese Woche'), findsOneWidget);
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
    expect(find.text('Ski · this week'), findsOneWidget);
    expect(find.text('640 m ↓'), findsOneWidget);
  });
}
