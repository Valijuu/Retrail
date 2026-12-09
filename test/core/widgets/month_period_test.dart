import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/core/widgets/month_period_sheet.dart';
import 'package:retrail/l10n/app_localizations_de.dart';
import 'package:retrail/l10n/app_localizations_en.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  group('MonthPeriod', () {
    test('a filter without months covers the whole year', () {
      final p = MonthPeriod.ofFilter(year: 2026);
      expect((p.from, p.to, p.coversWholeYear), (1, 12, true));
      expect((p.monthFrom, p.monthTo), (null, null));
    });

    test('a start after the end carries the end along', () {
      final p = const MonthPeriod(from: 3, to: 8).withFrom(10);
      expect((p.from, p.to), (10, 10));
    });

    test('an end before the start carries the start along', () {
      final p = const MonthPeriod(from: 6, to: 8).withTo(4);
      expect((p.from, p.to), (4, 4));
    });

    test('turning inside the range moves one side only', () {
      expect(const MonthPeriod(from: 3, to: 8).withFrom(5).to, 8);
      expect(const MonthPeriod(from: 3, to: 8).withTo(5).from, 3);
    });

    test('a filter with To before From is read as one month', () {
      final p = MonthPeriod.ofFilter(monthFrom: 6, monthTo: 4);
      expect((p.from, p.to), (6, 6));
    });
  });

  group('monthPeriodLabel', () {
    final en = AppLocalizationsEn();
    final de = AppLocalizationsDe();

    test('names years and months', () {
      expect(monthPeriodLabel(const MonthPeriod(), en, 'en'), 'All years');
      expect(monthPeriodLabel(const MonthPeriod(year: 2026), en, 'en'), '2026');
      expect(
        monthPeriodLabel(
          const MonthPeriod(year: 2026, from: 3, to: 8),
          en,
          'en',
        ),
        'March – August 2026',
      );
      expect(
        monthPeriodLabel(const MonthPeriod(from: 6, to: 6), en, 'en'),
        'June, every year',
      );
    });

    test('German', () {
      expect(
        monthPeriodLabel(const MonthPeriod(from: 3, to: 8), de, 'de'),
        'März – August, jedes Jahr',
      );
    });
  });
}
