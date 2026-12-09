import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/history/history_filter.dart';

// 2024-06-12 12:00 (fixed reference, matches history_range_test.dart /
// history_items_test.dart).
const _nowYear = 2024;
const _nowMonth = 6;

void main() {
  group('year field', () {
    test('defaults to null (all years)', () {
      expect(const HistoryFilter().year, isNull);
    });

    test('copyWith without year leaves it unchanged', () {
      const f = HistoryFilter(year: 2023);
      expect(f.copyWith(sort: SortOrder.distance).year, 2023);
    });

    test('equality and hashCode include year', () {
      const a = HistoryFilter(year: 2023);
      const b = HistoryFilter(year: 2023);
      const c = HistoryFilter(year: 2024);
      const d = HistoryFilter();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
      expect(a == d, isFalse);
    });
  });

  group('filter badges with year', () {
    // The app's default is "All years"/unrestricted (see
    // HistoryFilterNotifier) — activeFilterCount treats any
    // set year as a deviation from that default, no "now" reference needed.
    test('activeFilterCount counts a set year', () {
      const f = HistoryFilter(
        year: 2020,
        monthFrom: _nowMonth,
        monthTo: _nowMonth,
      );
      expect(activeFilterCount(f), 2);
    });

    test('activeFilterCount combines a set year with other active filters', () {
      const f = HistoryFilter(
        year: 2020,
        monthFrom: _nowMonth,
        monthTo: _nowMonth,
        favoritesOnly: true,
      );
      expect(activeFilterCount(f), 3);
    });

    test('activeFilterCount is 0 for the unrestricted default (year and '
        'month range both null)', () {
      const f = HistoryFilter();
      expect(activeFilterCount(f), 0);
    });
  });

  group('month range fields', () {
    test('monthFrom and monthTo default to null (no restriction)', () {
      expect(const HistoryFilter().monthFrom, isNull);
      expect(const HistoryFilter().monthTo, isNull);
    });

    test('copyWith without monthFrom/monthTo leaves them unchanged', () {
      const f = HistoryFilter(monthFrom: 6, monthTo: 8);
      final updated = f.copyWith(sort: SortOrder.distance);
      expect(updated.monthFrom, 6);
      expect(updated.monthTo, 8);
    });

    test('equality and hashCode include monthFrom/monthTo', () {
      const a = HistoryFilter(monthFrom: 6, monthTo: 8);
      const b = HistoryFilter(monthFrom: 6, monthTo: 8);
      const c = HistoryFilter(monthFrom: 6, monthTo: 9);
      const d = HistoryFilter();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
      expect(a == d, isFalse);
    });
  });

  group('filter badges with month range', () {
    test('activeFilterCount counts a set month range as active', () {
      const f = HistoryFilter(year: _nowYear, monthFrom: 3, monthTo: 5);
      expect(activeFilterCount(f), 2);
    });

    test('activeFilterCount counts monthFrom alone as active', () {
      const f = HistoryFilter(monthFrom: 3);
      expect(activeFilterCount(f), 1);
    });
  });

  // Issue #74: an empty list under a narrowing filter or search is "no
  // matches", not "no rides yet". Sorting alone hides nothing.
  group('narrowsRides', () {
    test('default filter does not narrow', () {
      expect(narrowsRides(const HistoryFilter()), isFalse);
    });

    test('a different sort order alone does not narrow', () {
      expect(
        narrowsRides(const HistoryFilter(sort: SortOrder.distance)),
        isFalse,
      );
    });

    test('a blank search query does not narrow', () {
      expect(narrowsRides(const HistoryFilter(query: '   ')), isFalse);
    });

    test('each narrowing filter narrows', () {
      for (final f in [
        const HistoryFilter(query: 'roll'),
        const HistoryFilter(favoritesOnly: true),
        const HistoryFilter(activities: {ActivityType.longboard}),
        const HistoryFilter(year: 2020),
        const HistoryFilter(monthFrom: _nowMonth),
        const HistoryFilter(monthTo: _nowMonth),
      ]) {
        expect(narrowsRides(f), isTrue, reason: '$f');
      }
    });
  });
}
