# 0003 Navigation announcements while following a route

Issue: #166. Spec: `/lib/domain/navigation_cues.sdd`, `/lib/domain/best_splits.sdd`,
`/lib/navigation/navigation.sdd`, `/lib/features/settings/settings.sdd`.

## Context

Riders who follow a saved route want to hear, with the phone in a pocket, how far is left and how they
compare with their best ride on that route. The app has the pieces: a reference route and the rider's
progress on it (follow, #17/#18/#20), a foreground service that keeps recording with the screen off, and
pre-generated voice clips with ducking for the countdown (#81). GPS is not always sure (tunnels, shortcuts,
loops, pauses), and a wrong spoken value is worse than none.

## Decision

- **Stage 1 and, since 2026-12-03, stage 2.** Stage 2 (#193) adds spoken turn hints found from the saved
  route's own line: no routing service, no network, nothing leaves the phone (details below, under "Stage 2").
  Stage 1 is: remaining distance and time against the best ride, only while following a saved route
  with recording. No turn-by-turn and no routing service, so no network, no cost and no new data leaves
  the phone.
- **Silence unless sure.** Every doubt (off route, unknown direction, stale or poor fix, a missing clip)
  ends in silence, never in a guess.
- **Fixed marks, whole-sentence clips.** Distance marks `5` km, `2` km, `1` km, `500` m, `100` m, `50` m and
  the finish; the time comparison every kilometre (every `500` m on a route under `3` km, once at half the route under `1` km, where every `500` m would
  fall on the finish) and at the
  finish. The gap to the best ride is spoken in `5` s steps up to `60` s, as "about x seconds" (the voice says it is a
  rounded value), then "more than a minute", and "level" under `2.5` s (GPS noise makes finer steps untrue,
  see the cue simulation; the user chose `5` s with "about" over `10` s and over one-second steps). Without a best ride, long routes get "x kilometres left" every `5` km instead. About `45`
  clips per language.
- **Same voices as the countdown.** The Azure clips of the countdown (`de-DE-KatjaNeural`,
  `en-GB-LibbyNeural`), generated on the paid tier, played through the countdown's audio settings (music
  ducks for the length of a sentence).
- **Best ride** is the one the History map already calls the best (original or complete follow, coverage
  `0.9` or more, fastest), but in the follow's own direction; its direction is read from its trackpoints. Its splits come from its own trackpoints,
  computed once when the follow starts.
- **Loops are compared only from their start.** A loop joined within `30` m of its start is compared like a
  line, one lap, against a best ride that also began there (the owner rides rounds from the start; asked for
  after a test, 2026-12-03). Joined mid-way, a loop gets distance cues only: where the ride joined and where it
  wrapped around is not sure enough. Further laps are silent. A turnaround during a ride also ends the time
  comparison.
- **The rider is told when the time comparison ends** (route left, shortcut, turnaround): one clip, a snack
  bar with the reason and a chip on the follow screen, so the silence is never unexplained.
- **Only with recording.** The announcements run in the process the recording foreground service keeps
  alive. "Just follow" has no such service, so it gets no announcements.
- **Own switch, default off,** under the countdown switch. On Android it needs the notification
  permission (the foreground service's notification); while that is refused the switch is greyed out with a
  hint, and a tap asks for the permission or opens the system settings.
- **The best-ride comparison has its own switch** under the announcements switch (on by default, greyed out
  while the announcements are off), for riders who only want to be guided: off gives distance cues only.
- **"Finish reached" is spoken within `5` m of the end,** or within the screen's finish radius (`30` m) once
  the rider stood still for `10` s (stopped a little short). The screen's own radius is too early to speak:
  a phone walk showed it fires about `20` s before the end at walking pace. Standing still means less than
  `3` m of progress over `10` s, because a walker adds only about a metre per fix. The gap is left out at the
  finish when the best ride dwelled more than `5` s over its last metres. The finish closes a running comparison
  with "time comparison ended", so the rider hears that it is over. After the finish nothing is spoken, also
  not when the rider rides on.
- **Language is fixed at the start of the ride.**

## How it is checked

The cue simulation (`/test/domain/navigation_cues_scenarios_test.dart`) rides seeded best rides and follows
through the real follow tracker and the planner under five GPS noise models, and compares every spoken cue with
the truth. It showed that GPS noise alone makes a time gap uncertain by about 2 s (median) to 7 s (95 %), so the
gap is spoken in steps of `5` s with "about", not by the second. It also found the tracker's own inaccuracy on out-and-back routes (#175).

A simulated ride on a phone (mock locations from a recorded walk, debug build) checks what the unit tests
cannot: the clips play, and fixes arrive with real timing. It found the standstill rule firing too early for a
slow walker. The mock locations need `forceLocationManager` in the location source: Google's fused provider
ignores them.

## Rejected alternatives

- **System text-to-speech (`flutter_tts`).** Free and flexible (free numbers), but the countdown dropped
  it for start delay and differences between iOS and Android voices (#81). One voice for the whole app
  matters more than free numbers.
- **Turn-by-turn with a routing service.** Much larger, needs network, costs money and has privacy
  questions; a later stage if riders ask for it.
- **Announcements for "Just follow" through a second foreground service.** More battery and permissions,
  more iOS work; the common case is a recorded follow.
- **Comparing time per route section instead of per position.** Needs section boundaries nobody maintains;
  the position on the saved route already gives a fair comparison.
- **Catching up skipped marks after a gap or shortcut.** A late announcement of a mark the rider has
  already passed is wrong information; silence is the rule.

## Stage 2: turn hints (#193)

The "no turn-by-turn" line of stage 1 ruled out a routing service. Turns found from the geometry of the saved
route need none and keep the rules: silent unless sure, nothing off the phone, own switch (on by default since 2026-12-04: a tester who left it off heard no turns).

- **What is spoken:** left or right as slight, normal or sharp, and a U-turn. Not "straight on at a junction": the
  saved route has no road network, so a junction is not in it. Roundabouts and the join of a loop are silent.
- **When:** about `8` s ahead at the rider's pace (`100`, `50` or `30` m, whole sentences, so no free numbers), and
  "now" `3.5` s ahead at the rider's pace, between `15` and `28` m (was `10` to `20` m: too late on the ride of 2026-12-04); at most two sentences per turn; they go first in the queue and expire after `3` s.
- **Turns from the line:** the route is resampled every `10` m and the heading change over `20` m before and after
  is read; `35`, `45`, `120` and `160` degrees divide slight, normal, sharp and U-turn (`60` until 2026-12-08). A
  corner inside a long bend is measured on its own over `20` m on each side, as the routing engines (Valhalla, OSRM,
  GraphHopper) read the angle at the junction; a long bend is at most a normal left or right. The sum over a long
  bend once made a `139` degree corner plus `40` degrees of bend after it into a false "U-turn now". A route with more than `50` m between two points is too coarse: no hints, and the
  screen says so.
- **Acceptance:** no wrong side, no turn on a straight, at least `90` % of the real turns announced, checked in the
  cue simulation and on the owner's real rides, plus an iOS device check, before the switch is released. A wrong
  side is worse than a missing hint.

## Follow-up 2026-12-10: a pause in the best ride (#211)

On a test ride the time comparison fell silent after the first two kilometres without a chip or "time comparison
ended": the best ride had a gap of more than `60` s in its trackpoints, and until then no elapsed time was given
across such a gap, so every later mark had no gap to speak.

- **Decision:** across a gap of more than `60` s, the best ride's time counts the gap's metres at its own average
  moving pace (over its stretches without a gap). A pause in the best ride is not counted, and one gap no longer
  silences the rest of the ride. A mark inside the gap itself still has no split.
- **Why:** pauses are not stored with the trackpoints, so a gap is either a pause, lost GPS or a long stop. Moving
  pace is the fairest guess for all three; silence for the rest of the ride was the worst outcome.
- **Known limit:** the recorder writes no point while the rider stands, so a stop of more than `60` s without
  pressing pause also counts as a pause of the best ride. The rider's own stop without pause still counts. Riders
  who pause the recording at a stop are compared fairly.
- **Rejected:** starting a fresh origin after the gap (the time before the gap would be lost and the first mark
  after it silent), and preferring a gap-free best ride (it would no longer be the ride the History map calls the best; since #212 the two differ anyway for
  rides of another activity, see below).


## Follow-up 2026-12-11: the ringer mode (#216)

Until now the clips were silent on Android in silent and vibrate mode, as the countdown's (#81), and a chip said
so (#214).

- **Decision (owner):** the navigation announcements speak in every ringer mode. The rider switched them on on
  purpose, listens on the media volume (often through headphones) and needs them most with the phone in a pocket,
  which is when it is often on vibrate. The ringer chip and the ringer polling are gone.
- **The countdown keeps its rule:** silent in silent and vibrate mode (#81). It is on by default and short, and a
  phone on vibrate at the start of a ride usually means "no sound now".

## Follow-up 2026-12-11: podcasts pause, music ducks (#217)

- **Decision (owner):** on iOS a podcast or audiobook pauses for a clip and resumes by itself; music is still only
  ducked. Two voices at once are hard to understand, music under a voice is not.
- **How:** the shared speech context (countdown and navigation) sets `duckOthers` and
  `interruptSpokenAudioAndMixWithOthers` together, as Apple advises for turn-by-turn and exercise apps. The release
  with `notifyOthersOnDeactivation` (#209) makes the paused podcast resume.
- **Android stays as is:** a ducking audio focus; whether a podcast app pauses or ducks is that app's choice.

## Follow-up 2026-12-11: the best ride of the same activity (#212)

On a test ride every gap was "more than a minute": the best ride could be any ride on the line, also one of another
activity, as the History map ranks them all.

- **Decision (owner):** the announcements compare only with rides of the follow's own activity: a rider on a
  skateboard is not compared with a scooter or a ski run. The match is exact (longboard and skateboard differ); the
  wheels and snow groups of the statistics are too wide for a time. The original counts for any activity when it
  has none stored. Without a ride of the same activity there is no comparison ("Ohne Zeitvergleich").
- **The History map stays as it is:** its best time still ranks every ride on the line. The announcements and the
  map may now name different best rides, on purpose; this replaces "Best ride is the one the History map already
  calls the best" above for rides of another activity.
