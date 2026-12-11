import '../data/db/ride_with_trackpoints.dart';
import '../domain/activity_type.dart';
import '../domain/best_splits.dart';
import '../domain/route_group.dart';
import '../domain/route_progress.dart';

/// The rides of a route group as best-ride candidates for [track] (#166): each
/// ride's trackpoints projected onto the route. The ride with [originalId] is
/// the original; a follow competes with its time on the route (#79), the
/// original with its whole duration. Each carries the activity it was
/// recorded as, so only rides of the follow's activity compete (#212).
List<BestCandidate> bestCandidatesOf(
  List<RideWithTrackpoints> group,
  int originalId,
  RouteTrack track,
) => [
  for (final entry in group)
    BestCandidate(
      ride: RouteGroupRide(
        rideId: entry.ride.rideId,
        timestampMs: entry.ride.date ?? entry.ride.startTime ?? 0,
        durationMs: entry.ride.followRouteMs ?? entry.ride.durationMs ?? 0,
        coverage: entry.ride.followCoverage,
      ),
      isOriginal: entry.ride.rideId == originalId,
      activity: ActivityType.fromId(entry.ride.typ),
      samples: samplesAlong(track, [
        for (final tp in entry.trackpoints.runPoints)
          (position: (lat: tp.latitude, lng: tp.longitude), atMs: tp.timestamp),
      ]),
    ),
];
