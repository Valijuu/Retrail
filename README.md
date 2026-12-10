<p align="center">
  <img src="store/play/icon_512.png" width="120" alt="Retrail app icon: an orange R with a route pin on a dark brown tile">
</p>

<h1 align="center">Retrail</h1>

<p align="center"><b>Leave your trail – the GPS tracker for skate &amp; snow.</b></p>

Retrail records longboard, skateboard, inline-skate, roller-skate, scooter, snowboard and ski rides
(route, speed, distance, height) and keeps them on your phone. It has no account, no ads and no
tracking.

Retrail is a Flutter app for **Android and iOS**.

<p align="center">
  <img src="store/play/screenshots/en/01_track.png" width="24%" alt="Recording a ride: live speed and distance">
  <img src="store/play/screenshots/en/02_stats.png" width="24%" alt="Statistics with a bar chart, from week to year">
  <img src="store/play/screenshots/en/03_map.png" width="24%" alt="All rides on one map, with a pin and the rides around it">
  <img src="store/play/screenshots/en/05_best_time.png" width="24%" alt="Comparing the runs of a followed route">
</p>

## Features

### Record a ride
- Pick an activity: **Longboard, Skateboard, Mountainboard, Inline skates, Roller skates, Scooter,
  Snowboard, Ski** or **Other**.
- A 10-second countdown before you roll. The last five seconds are spoken and the phone vibrates, so
  it can already be in your pocket. The countdown also shows whether GPS is ready. The cue can be
  turned off in the settings.
- A live map with your route, a speedometer-style speed display, distance, duration and top speed,
  plus the running ascent and descent.
- Pause and resume at any time. Recording continues with the screen off, controlled from the
  notification (Android) or a **Live Activity** on the lock screen and in the Dynamic Island (iOS).
- Recording works without mobile data.

### Follow a saved route
- Ride a saved route again with your live position on top of it.
- Ride it **forwards or backwards**. Retrail detects the direction.
- See how far you still have to go, and get a notice when you leave the route.
- Record the repeat ride, or just follow it.
- **Voice navigation** while you follow with recording: the distance left, spoken turn hints ("in fifty
  metres, turn left") and how many seconds faster or slower you are than your best ride. Music ducks for
  one sentence. Each part has its own switch in the settings.

### Beat your best time
- A recorded repeat is linked to the ride it followed.
- Compare every run of a route and see the best time. Only the time on the route counts, not the
  way there. Partial runs are listed separately.

### Ride history, map and statistics
- Each ride has a map preview, distance, duration, speeds and height (ascent, or descent for
  snowboard and ski).
- Search, filter by year, month, activity and followed route, mark favourites.
- Rename rides, add notes, navigate to a ride's start point.
- The **map** shows all your rides at once, as lines or a heatmap. Set a pin, search a place and see the
  rides within 1 to 50 km, nearest route first.
- **Statistics**: tap the week card on the home screen for a bar chart and the key figures by week,
  month, year or all time, for wheels, snow or a single sport.

### Ski and snowboard
- Lifts are detected while you ride and marked, not counted: distance, speed and height cover your
  runs, and lift time is shown on its own. Can be switched off in the settings.

### Share routes (GPX)
- Share a ride, or several at once, as a GPX file. Open a GPX file from a messenger or file manager
  to preview it, save it under **Routes** and follow it.

Light and dark theme, in English and German.

## Tech stack

Flutter (Material 3) · Riverpod · Drift (SQLite) · MapLibre with [OpenFreeMap](https://openfreemap.org)
vector tiles · `geolocator` + `flutter_foreground_task` for background GPS · ActivityKit Live Activity
on iOS · bundled voice clips (`audioplayers`) + `vibration` for the countdown cue

## Running it

Requires Flutter stable (Dart ≥ 3.12). No API keys or config files are needed.

```bash
flutter pub get
flutter run
flutter test
```

The project uses [SpecDD](https://specdd.ai): behaviour and boundaries are `.sdd` specs next to the code,
starting at [`retrail.sdd`](retrail.sdd); the development workflow is in
[`.specdd/bootstrap.project.md`](.specdd/bootstrap.project.md). Earlier phase specs are kept as history in
[`docs/specs/history/`](docs/specs/history), and the release and iOS sideloading guides are in [`docs/`](docs).

## Privacy

Rides, routes and the profile stay on the device. Retrail has no backend. Network access is only used
for map tiles from OpenFreeMap and a small connectivity check. See the
[privacy policy](https://getretrail.app/privacy).

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, tiles by
[OpenFreeMap](https://openfreemap.org).

## License

**All rights reserved.** © 2026 Valeri Justus. The repository is public for viewing only. See
[`LICENSE`](LICENSE). This includes the spoken clips in `assets/audio/`: they are part of the app and may not
be copied or reused.
