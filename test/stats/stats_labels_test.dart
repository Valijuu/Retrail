import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/stats_buckets.dart';
import 'package:retrail/domain/stats_period.dart';
import 'package:retrail/features/stats/stats_labels.dart';
import 'package:retrail/l10n/app_localizations_en.dart';

void main() {
  setUpAll(() => initializeDateFormatting('de'));
  final l10n = AppLocalizationsEn();

  test('a DST week ends on its Sunday, with the year', () {
    final p = StatsPeriod.containing(
      StatsPeriodKind.week,
      DateTime(2026, 3, 25),
    );
    expect(periodTitle(p, l10n, 'en'), 'Mar 23 – Mar 29, 2026');
  });

  test('German week day labels have no trailing dot', () {
    final b = StatsBucket(DateTime(2026, 12, 7), 0);
    expect(bucketLabel(b, StatsPeriodKind.week, BucketUnit.day, 'de'), 'Mo');
  });

  test('big numbers drop decimals from 100 on, snow shows metres', () {
    expect(figureText(12.34, ActivityGroup.wheels, 'en'), '12.3 km');
    expect(figureText(1234.5, ActivityGroup.wheels, 'en'), '1,235 km');
    expect(figureText(640, ActivityGroup.snow, 'en'), '640 m ↓');
  });

  test('durations of 100 h or more show whole hours', () {
    expect(durationText(100 * 3600 + 59), '100 h');
    expect(durationText(3600), '1:00:00');
  });
}
