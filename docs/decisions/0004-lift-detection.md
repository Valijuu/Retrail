# 0004 Lift detection for ski and snowboard

Issue: #196. Spec: `/lib/domain/lift_classifier.sdd`, `/lib/domain/lift_segmenter.sdd`, `/lib/data/db/db.sdd`,
`/lib/tracking/tracking.sdd`, `/lib/domain/ride_stats.sdd`, `/lib/features/settings/settings.sdd`.

## Context

Ski and snowboard rides record the lift too: distance, average speed, top speed and the climb all include the
ride up, so the numbers say little about the runs. Slopes, Garmin and Bonvo separate lift and run from speed, the
direction of the altitude, an even speed over minutes and the altitude change per minute. Slopes trims queueing
at the start and end, keeps the raw GPS and offers a timeline editor; its statistics count runs only. A TomTom
patent (WO2018042007) names a minimum climb at a minimum speed, or a constant speed for a long time. All of them
mistake shuttles, cars and snow cats now and then. Retrail has no barometer access and asks for no new permission.

## Decision

- Only ski and snowboard are checked, behind one global switch "Detect lifts" (on by default) in its own
  Settings category after "Activity". The category is always visible.
- A lift is any ride uphill without your own power: gondola, chair, drag lift, conveyor. Climbing on foot or
  with skins (under `3` km/h) is not a lift. Shuttles, cars and snow cats get no special handling.
- Detection runs live on a `60` s window (net climb at least `25` m, `3` to `25` km/h, an even speed) and marks
  the points back to the window start once a lift is confirmed. After the ride a second pass over the whole
  track closes gaps under `30` s and drops stretches under `90` s or `30` m of climb. All values are starting
  values and get tuned on a real day on the snow.
- Lift points are marked and kept (`trackpoints.is_lift`), never deleted. The ride stores `lift_ms` and
  `lift_count` next to its other stats (schema 11). Older rides are not looked at again.
- Distance, top speed, ascent and descent count outside lifts only. The average speed is the distance of the runs
  over the duration minus the lift time. The duration stays whole; the lift time is shown on top.
- The ride detail shows lift time and lift count; the map draws lift stretches muted and dashed; the active ride
  shows a "Lift detected" hint and the live values stop counting during the lift.
- The History overview outlines, route matching, sharing a route and following a route use run points only. The
  share file has only latitude and longitude, so it carries no flag.
- The code is split in two pure domain classes, `LiftClassifier` (live) and `LiftSegmenter` (after the ride),
  so neither `RideTracker` nor `RouteRecorder` takes on the detection.
- Not in this version: looking at older rides again, an editor to move or remove lift stretches (a feature idea
  on the board), special handling of shuttles, cars and snow cats.

## Rejected alternatives

- **Not recording lift points at all.** Simpler, but a wrong guess would delete real data for good.
- **Detection only live, or only after the ride.** Live alone keeps every mistake; after the ride alone cannot
  show the lift while riding. Both together give a live value that the cleanup then corrects.
- **A barometer plugin.** More exact on phones that have one, but a new dependency and a second path per
  platform; revisit if the GPS result proves too coarse on real days.
- **A separate table of lift stretches.** The flag on the point is enough: the cleanup rewrites flags and the map
  draws runs of equal flags.
- **A switch per activity.** One global switch is simpler and has no effect on the other activities.
