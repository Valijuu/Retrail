/// A selected ride with the number of route points it has.
typedef ExportCandidate<T> = ({T ride, int pointCount});

/// Which of the selected rides are shared as GPX files, and which are left out
/// and why (#169).
class ExportSelection<T> {
  const ExportSelection._({
    required this.shared,
    required this.noRoute,
    required this.overLimit,
  });

  /// At most this many rides go into one share.
  static const int maxRides = 20;

  /// A ride needs at least this many route points to make a line.
  static const int minPoints = 2;

  /// The rides to share, in the given order.
  final List<T> shared;

  /// Left out: fewer than [minPoints] route points (one point or no route).
  final List<T> noRoute;

  /// Left out: usable, but beyond the limit.
  final List<T> overLimit;

  /// Whether anything can be shared at all.
  bool get isEmpty => shared.isEmpty;

  /// Whether any selected ride is left out, for either reason.
  bool get leavesOut => noRoute.isNotEmpty || overLimit.isNotEmpty;

  static ExportSelection<T> of<T>(
    List<ExportCandidate<T>> selected, {
    int limit = maxRides,
  }) {
    final shared = <T>[];
    final noRoute = <T>[];
    final overLimit = <T>[];
    for (final candidate in selected) {
      if (candidate.pointCount < minPoints) {
        noRoute.add(candidate.ride);
      } else if (shared.length < limit) {
        shared.add(candidate.ride);
      } else {
        overLimit.add(candidate.ride);
      }
    }
    return ExportSelection._(
      shared: shared,
      noRoute: noRoute,
      overLimit: overLimit,
    );
  }
}
