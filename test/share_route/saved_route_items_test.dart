import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/saved_route_dao.dart';
import 'package:retrail/features/share_route/saved_route_items.dart';

SavedRouteSummary _route(int id, DateTime saved) => (
  id: id,
  title: 'R$id',
  typ: 'LONGBOARD',
  pointCount: 10,
  distanceM: 1000,
  savedAt: saved.millisecondsSinceEpoch,
);

void main() {
  test('no routes, no rows', () {
    expect(groupSavedRoutes(const []), isEmpty);
  });

  test('routes of one day sit under one header, newest first', () {
    final items = groupSavedRoutes([
      _route(1, DateTime(2026, 12, 1, 9)),
      _route(2, DateTime(2026, 12, 1, 18)),
    ]);
    expect(items, hasLength(3));
    expect((items[0] as SavedDayHeader).dayKey, '2026-12-01');
    expect(
      [
        (items[1] as SavedRouteEntry).route.id,
        (items[2] as SavedRouteEntry).route.id,
      ],
      [2, 1],
    );
  });

  test('days are newest first, each with its own header', () {
    final items = groupSavedRoutes([
      _route(1, DateTime(2026, 11, 27, 12)),
      _route(2, DateTime(2026, 12, 2, 12)),
      _route(3, DateTime(2026, 11, 27, 20)),
    ]);
    expect(
      items.map(
        (i) => switch (i) {
          SavedDayHeader(:final dayKey) => dayKey,
          SavedRouteEntry(:final route) => 'R${route.id}',
        },
      ),
      ['2026-12-02', 'R2', '2026-11-27', 'R3', 'R1'],
    );
  });

  test('routes saved at the same moment keep the later id first', () {
    final at = DateTime(2026, 12, 1, 12);
    final items = groupSavedRoutes([
      _route(1, at),
      _route(5, at),
      _route(3, at),
    ]);
    expect(items.whereType<SavedRouteEntry>().map((e) => e.route.id), [
      5,
      3,
      1,
    ]);
  });

  test('the input list is not changed', () {
    final input = [
      _route(1, DateTime(2026, 12, 1)),
      _route(2, DateTime(2026, 12, 2)),
    ];
    groupSavedRoutes(input);
    expect(input.map((r) => r.id), [1, 2]);
  });
}
