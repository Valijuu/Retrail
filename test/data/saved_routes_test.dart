import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/saved_route_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/shared_route.dart';

SharedRoute _route({String title = 'Loop', int n = 5, double lng = 11}) =>
    SharedRoute(
      title: title,
      activityType: null,
      points: [for (var i = 0; i < n; i++) (lat: 48 + i * 1e-4, lng: lng)],
    );

void main() {
  late AppDatabase db;
  late SavedRouteRepository repo;
  var clock = 1000;

  setUp(() {
    db = AppDatabase.memory();
    clock = 1000;
    repo = SavedRouteRepository(db.savedRouteDao, nowMs: () => clock++);
  });
  tearDown(() => db.close());

  test(
    'a saved route loads back with its type, title and exact points',
    () async {
      final route = _route(title: 'Evening loop', n: 50);
      final saved = await repo.save(route, ActivityType.snowboard);
      expect(saved, isA<RouteSaved>());
      final back = (await repo.load(saved.id))!;
      expect(back.title, 'Evening loop');
      expect(back.activityType, ActivityType.snowboard);
      expect(back.points, route.points);
    },
  );

  test('the same route twice is stored once', () async {
    final first = await repo.save(_route(), ActivityType.longboard);
    final second = await repo.save(_route(), ActivityType.ski);
    expect(second, isA<RouteAlreadySaved>());
    expect(second.id, first.id);
    expect(await repo.watchAll().first, hasLength(1));
  });

  test('the same line under another title is a new route', () async {
    await repo.save(_route(title: 'A'), ActivityType.longboard);
    final other = await repo.save(_route(title: 'B'), ActivityType.longboard);
    expect(other, isA<RouteSaved>());
    expect(await repo.watchAll().first, hasLength(2));
  });

  test('isSaved tells a stored route from a new one', () async {
    expect(await repo.isSaved(_route()), isFalse);
    await repo.save(_route(), ActivityType.longboard);
    expect(await repo.isSaved(_route()), isTrue);
    expect(await repo.isSaved(_route(lng: 12)), isFalse);
  });

  test('the list is newest first and carries no points', () async {
    await repo.save(_route(title: 'Old'), ActivityType.longboard);
    await repo.save(_route(title: 'New', n: 9), ActivityType.ski);
    final list = await repo.watchAll().first;
    expect(list.map((r) => r.title), ['New', 'Old']);
    expect(list.first.typ, 'SKI');
    expect(list.first.pointCount, 9);
    expect(list.first.distanceM, greaterThan(0));
  });

  test('delete removes the route', () async {
    final saved = await repo.save(_route(), ActivityType.longboard);
    await repo.delete(saved.id);
    expect(await repo.load(saved.id), isNull);
    expect(await repo.watchAll().first, isEmpty);
    expect(await repo.isSaved(_route()), isFalse);
  });

  test('deleteMany removes only the given routes, in one go', () async {
    final a = await repo.save(_route(title: 'A'), ActivityType.longboard);
    final b = await repo.save(_route(title: 'B'), ActivityType.longboard);
    final c = await repo.save(_route(title: 'C'), ActivityType.longboard);
    await repo.deleteMany([a.id, c.id, 999]);
    expect((await repo.watchAll().first).map((r) => r.title), ['B']);
    expect(await repo.load(b.id), isNotNull);
    await repo.deleteMany(const []);
    expect(await repo.watchAll().first, hasLength(1));
  });

  test('a route that is gone loads as null', () async {
    expect(await repo.load(999), isNull);
  });

  test('damaged points load as null', () async {
    final saved = await repo.save(_route(), ActivityType.longboard);
    await db.customStatement(
      'UPDATE saved_routes SET points = x\'0102030405\' WHERE saved_route_id = ?',
      [saved.id],
    );
    expect(await repo.load(saved.id), isNull);
  });

  test('saved routes are not rides', () async {
    await repo.save(_route(), ActivityType.longboard);
    expect(await db.rideDao.getAll().first, isEmpty);
  });

  test('a route with many points round-trips', () async {
    final route = _route(n: 30000);
    final saved = await repo.save(route, ActivityType.longboard);
    expect((await repo.load(saved.id))!.points, route.points);
  });
}
