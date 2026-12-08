import 'dart:async';

import '../data/repositories/trackpoint_repository.dart';

/// Stores the recorded points of `RideTracker` (#202). A ride with lift
/// detection writes its points in order: a lift confirmed later marks earlier
/// points back by an update, and that update must not overtake the insert of a
/// point it marks (#196). Any other ride inserts without waiting.
class TrackpointWriter {
  TrackpointWriter(this._repository);

  final TrackpointRepository _repository;

  Future<void> _ordered = Future.value();

  /// Completes when every ordered write queued so far has landed. A ride's
  /// finalization waits for it, so it sees every point and no late mark undoes
  /// its clean-up.
  Future<void> get ordered => _ordered;

  /// Inserts a point of [rideId]. With [markBack] (the times of earlier points
  /// a confirmed lift marked; possibly empty) the write is queued behind the
  /// earlier ones and the points are marked after the insert; without it the
  /// insert goes out at once.
  void write({
    required int rideId,
    required double latitude,
    required double longitude,
    required int timestampMs,
    required double? speedMs,
    required double? altitudeM,
    bool isLift = false,
    List<int>? markBack,
  }) {
    Future<void> insert() => _repository.addTrackpoint(
      rideId: rideId,
      latitude: latitude,
      longitude: longitude,
      timestampMs: timestampMs,
      speedMs: speedMs,
      altitudeM: altitudeM,
      isLift: isLift,
    );
    if (markBack == null) {
      unawaited(insert());
      return;
    }
    _ordered = _ordered.then((_) async {
      try {
        await insert();
        if (markBack.isNotEmpty) await _repository.markLift(rideId, markBack);
      } on Object catch (error, stack) {
        // Like an unawaited write: the error surfaces, the next write runs.
        Zone.current.handleUncaughtError(error, stack);
      }
    });
  }
}
