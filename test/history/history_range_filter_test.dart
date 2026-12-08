import 'package:retrail/domain/activity_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/features/history/history_filter.dart';
import 'package:retrail/features/history/history_providers.dart';
import 'package:retrail/features/history/history_range.dart';

import '../domain/domain_test_helpers.dart';
import 'package:retrail/features/history/history_items.dart';

void main() {
  const range = (1000, 2000);

  test('a fixed range is the effective range, whatever year is set', () {
    expect(
      effectiveRange(const HistoryFilter(range: range, year: 2020)),
      range,
    );
  });

  test('a fixed range counts in the badge and narrows the rides', () {
    const f = HistoryFilter(range: range);
    expect(activeFilterCount(f), 1);
    expect(narrowsRides(f), isTrue);
  });

  test('the range takes part in equality', () {
    expect(
      const HistoryFilter(range: range),
      const HistoryFilter(range: range),
    );
    expect(const HistoryFilter(range: range) == const HistoryFilter(), isFalse);
  });

  test('year and month controls clear the range', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(historyFilterProvider.notifier);
    n.replace(const HistoryFilter(range: range));
    n.setYear(2024);
    expect(c.read(historyFilterProvider).range, isNull);
    n.replace(const HistoryFilter(range: range));
    n.setMonthFrom(3);
    expect(c.read(historyFilterProvider).range, isNull);
    n.replace(const HistoryFilter(range: range));
    n.setMonthTo(5);
    expect(c.read(historyFilterProvider).range, isNull);
  });

  test('clearRange keeps the other filters', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(historyFilterProvider.notifier);
    n.replace(const HistoryFilter(range: range, favoritesOnly: true));
    n.clearRange();
    expect(c.read(historyFilterProvider).range, isNull);
    expect(c.read(historyFilterProvider).favoritesOnly, isTrue);
  });

  test('a ride without a type matches the other activity filter', () {
    final rides = [
      buildRide(rideId: 1, date: 5),
      buildRide(rideId: 2, typ: 'SKI', date: 6),
    ];
    final items = buildHistoryItems(
      rides,
      const HistoryFilter(activities: {ActivityType.other}),
    );
    expect(items.whereType<RideEntryItem>().map((i) => i.ride.rideId), [1]);
  });
}
