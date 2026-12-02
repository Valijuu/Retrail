import '../../domain/activity_type.dart';
import '../../domain/route_points_codec.dart';
import '../../domain/shared_route.dart';
import '../db/saved_route_dao.dart';

/// The result of saving a route.
sealed class SaveRouteResult {
  const SaveRouteResult(this.id);

  final int id;
}

/// The route was new and is stored under [id].
final class RouteSaved extends SaveRouteResult {
  const RouteSaved(super.id);
}

/// The same route was already stored under [id]; nothing was added.
final class RouteAlreadySaved extends SaveRouteResult {
  const RouteAlreadySaved(super.id);
}

/// The routes riders shared and this rider saved (#169): not rides, so they
/// never reach History, the stats or the map.
class SavedRouteRepository {
  SavedRouteRepository(this._dao, {int Function()? nowMs})
    : _nowMs = nowMs ?? _systemNowMs;

  final SavedRouteDao _dao;
  final int Function() _nowMs;

  static int _systemNowMs() => DateTime.now().millisecondsSinceEpoch;

  /// Every saved route, newest first, without its points.
  Stream<List<SavedRouteSummary>> watchAll() => _dao.watchSummaries();

  /// Whether this exact route (title and points) is already saved.
  Future<bool> isSaved(SharedRoute route) async =>
      await _dao.idByFingerprint(route.fingerprint) != null;

  /// Saves [route] as [type], unless the same route is already saved. The
  /// type the rider chose counts, so a file without one can be saved too.
  Future<SaveRouteResult> save(SharedRoute route, ActivityType type) async {
    final result = await _dao.insertIfNew(
      title: route.title,
      typ: type.id,
      points: RoutePointsCodec.encode(route.points),
      pointCount: route.points.length,
      distanceM: route.distanceM,
      fingerprint: route.fingerprint,
      savedAt: _nowMs(),
    );
    return result.added ? RouteSaved(result.id) : RouteAlreadySaved(result.id);
  }

  /// The saved route [id], or `null` when it is gone or its stored points are
  /// damaged.
  Future<SharedRoute?> load(int id) async {
    final row = await _dao.findById(id);
    if (row == null) return null;
    final points = RoutePointsCodec.decode(row.points);
    if (points == null) return null;
    return SharedRoute(
      title: row.title,
      activityType: ActivityType.fromId(row.typ),
      points: points,
    );
  }

  Future<void> delete(int id) => _dao.deleteById(id);

  /// Deletes all [ids] in one go.
  Future<void> deleteMany(Iterable<int> ids) => _dao.deleteByIds(ids);
}
