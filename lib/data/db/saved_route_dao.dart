import 'package:drift/drift.dart';

import 'app_database.dart';
import 'tables.dart';

part 'saved_route_dao.g.dart';

/// A saved route without its points: all a list needs.
typedef SavedRouteSummary = ({
  int id,
  String title,
  String typ,
  int pointCount,
  double distanceM,
  int savedAt,
});

/// Reads and writes the saved routes (#169).
@DriftAccessor(tables: [SavedRoutes])
class SavedRouteDao extends DatabaseAccessor<AppDatabase>
    with _$SavedRouteDaoMixin {
  SavedRouteDao(super.db);

  /// Every saved route, newest first, never reading the points.
  Stream<List<SavedRouteSummary>> watchSummaries() {
    final query = selectOnly(savedRoutes)
      ..addColumns([
        savedRoutes.savedRouteId,
        savedRoutes.title,
        savedRoutes.typ,
        savedRoutes.pointCount,
        savedRoutes.distanceM,
        savedRoutes.savedAt,
      ])
      ..orderBy([
        OrderingTerm.desc(savedRoutes.savedAt),
        OrderingTerm.desc(savedRoutes.savedRouteId),
      ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            id: row.read(savedRoutes.savedRouteId)!,
            title: row.read(savedRoutes.title)!,
            typ: row.read(savedRoutes.typ)!,
            pointCount: row.read(savedRoutes.pointCount)!,
            distanceM: row.read(savedRoutes.distanceM)!,
            savedAt: row.read(savedRoutes.savedAt)!,
          ),
      ],
    );
  }

  Future<SavedRouteRow?> findById(int id) => (select(
    savedRoutes,
  )..where((r) => r.savedRouteId.equals(id))).getSingleOrNull();

  /// The id of the saved route with this fingerprint, if there is one.
  Future<int?> idByFingerprint(String fingerprint) async {
    final query = selectOnly(savedRoutes)
      ..addColumns([savedRoutes.savedRouteId])
      ..where(savedRoutes.fingerprint.equals(fingerprint));
    final row = await query.getSingleOrNull();
    return row?.read(savedRoutes.savedRouteId);
  }

  /// Saves a route unless its fingerprint is already there. Returns the new
  /// id and `true`, or the id of the existing one and `false`; the check and
  /// the write share one transaction.
  Future<({int id, bool added})> insertIfNew({
    required String title,
    required String typ,
    required Uint8List points,
    required int pointCount,
    required double distanceM,
    required String fingerprint,
    required int savedAt,
  }) => transaction(() async {
    final existing = await idByFingerprint(fingerprint);
    if (existing != null) return (id: existing, added: false);
    final id = await into(savedRoutes).insert(
      SavedRoutesCompanion.insert(
        title: title,
        typ: typ,
        points: points,
        pointCount: pointCount,
        distanceM: distanceM,
        fingerprint: fingerprint,
        savedAt: savedAt,
      ),
    );
    return (id: id, added: true);
  });

  Future<void> deleteById(int id) =>
      (delete(savedRoutes)..where((r) => r.savedRouteId.equals(id))).go();

  /// Deletes all [ids] at once; unknown ids are skipped.
  Future<void> deleteByIds(Iterable<int> ids) =>
      (delete(savedRoutes)..where((r) => r.savedRouteId.isIn(ids))).go();
}
