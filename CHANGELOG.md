# Changelog

What changed for riders, per release. Every user-visible change adds a line under **Unreleased** in the
same commit; at release time the section gets the version and date and is the source for the store
release notes (`docs/play-store.md` § Release notes, style rules there). Internal work (tests, CI,
store graphics, refactors) stays out.

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), versions as in `pubspec.yaml`.

## Unreleased

## 1.7.2+32 — 2026-12-11

### Changed
- Voice navigation: the chip "Distance only" is now called "No time comparison", since turn hints are still spoken. On Android, a chip says when announcements are off because notifications are not allowed (#214).
- Voice navigation on Android: announcements now speak in silent and vibrate mode too, at the media volume. You switched them on, so they are not muted by the ringer. The countdown stays silent in these modes (#216).
- Voice navigation and countdown on iPhone: a podcast or audiobook pauses briefly during an announcement and then goes on by itself, so you do not hear two voices at once. Music is still only turned down (#217).

### Fixed
- Voice navigation: the time comparison now uses your best ride of the same activity only. A faster ride on a scooter or skis no longer makes every gap "more than a minute"; without a ride of the same activity you hear distances and turns only, and a chip says "No time comparison: other activity" (#212).
- Voice navigation and countdown on iPhone: your music comes back to full volume after an announcement instead of staying quiet (#209).
- Voice navigation: "time comparison ended" is no longer cut off after "finish reached" when you stop the recording right at the finish (#210).
- Voice navigation: a pause in your best ride no longer silences the time comparison for the rest of the ride. The pause is not counted (#211).

## 1.7.1+31 — 2026-12-10

### Fixed
- Start after an update: if Retrail cannot open your rides at once, it tries again by itself before showing a message. The message now shows the error and lets you copy it for a report (#208).

## 1.7.0+30 — 2026-12-09

### Changed
- Home: the week card now keeps the activity you pick in the statistics, also a single sport. The pill switches between Skate and Snow and remembers what you had in each, until you restart the app (#205).
- History, map and Routes: the year and months of the filter are one row now. Tap it to choose the period on scroll wheels (From and To, month and year) and confirm; the list no longer reloads while you choose (#203).

### Fixed
- Statistics: the average speed of a period leaves out the lift time of ski and snowboard rides, as the ride itself does (#196).

### Added
- Ski and snowboard: lifts are detected while you ride. A lift is marked, not deleted: distance, speed and elevation count only your runs, the ride detail shows lift time and lift rides, and the map draws lifts dashed. Switch it off in Settings under Lift detection (#196).
- Statistics: tap the week card on Home to open a statistics page with a big number, a bar chart and the key figures. Switch between week, month, year and all time, page back through the periods or pick one on a scroll wheel, and choose Wheels, Snow or a single sport (kilometres for skating, metres of descent for snow). The Home card names the sport, shows the weekdays and has a pill to switch between Skate and Snow. "Show in History" lists the rides of the period, and Back returns to the statistics (#198).
- Map: with a pin set, the card shows the nearest route in the circle and you swipe sideways to the next ones, nearest first. The line on the map follows, and the card says how far each route is from the pin (#195).
- History: "Share route" in a ride's 3-dot menu sends the whole route as a GPX file through the share sheet. The ride detail no longer has the button (#169, #184).
- Routes: a GPX file opened with Retrail from a messenger or file manager shows a preview of the route, and you can follow it (#169).
- Routes: save a shared route. Saved routes have their own view, Routes, in History, and can be followed or deleted there (#169).
- History: select several rides and share them at once, up to 20 (a GPX file, or one ZIP for several), and rides that cannot be shared are listed first (#169).
- Routes: pick several GPX files at once (or open several) and choose which to save from a list. A ZIP of GPX files opens the same list (#169).
- Routes: the saved routes are grouped by day like History, and a long press selects several to delete (#169).
- Routes: search the saved routes by title and filter them by activity, year and month they were saved, or sort them by length (#169).
- Routes: GPX files from WhatsApp and other apps that send them as plain XML or "any file" now offer Retrail (#169).
- Navigation announcements: when you follow a saved route with recording, the app says how far is left, and how many seconds faster or slower you are than your best ride on that route. Switch it on in Settings; the comparison with the best ride has its own switch (#166). On a round, the comparison works when you start at its start.
- Navigation announcements: spoken turn hints ("in fifty metres, turn left", "turn left now") while you follow a saved route with recording. Switch it off in Settings under the announcements if you do not want it. Routes with long gaps between points get no hints and say so on the follow screen (#193).

### Changed
- Navigation announcements: a sharp corner followed by a bend is now announced as the corner it is ("sharp right"), no longer as "turn around"; "turn around" now means the way back really lies beside the way out. A long gentle curve is at most "right"/"left". The line between "slight" and "right"/"left" moved from 60 to 45 degrees (#193).
- Navigation announcements: "turn now" comes earlier (about 3.5 seconds before the turn, at least 15 m), and "finish reached" is still said when you stop the recording right at the finish (#193).
- Navigation announcements: the distance left is spoken every kilometre (from 9 km), and the comparison with the best ride follows it at every kilometre left. "Time comparison ended" is no longer cut off when you stop the recording at the finish (#166).
- Home: the week card now shows only the current week of your latest activity, with a small bar chart. Day and year totals moved to the statistics page (#198).
- iOS: the app needs iOS 16.0 or newer (before: iOS 15), because opening GPX files with Retrail needs it (#185).
- Recorded lines follow bends more closely while you are moving: a point is stored about every 3 m instead of 8 m (#176).

### Fixed
- iOS: the spoken announcements no longer fall silent for the rest of a ride when one sound hangs; they carry on a few seconds later (#197).
- History: on a small screen the switch "List / Map / Routes" no longer breaks "Strecken" into two lines; its icons go when there is no room.
- Map: tapping the stretch where a repeat ride went beyond its route now selects that ride, and its line shows the part beyond the route in a second colour (#190).
- Countdown: the spoken 5 now comes on time, like the other numbers (#191).

## 1.6.0+18 — 2026-11-26

### Added
- History map: with location allowed, your position shows on the map right away, and tapping the dot draws the circle around you (#135).
- History: "Show on map" in a ride's menu opens the map on that ride (#151).

### Changed
- Android: your rides, route previews and profile photo are no longer part of the Google cloud backup. A new phone gets your name and settings back, but not the ride history, unless you transfer directly from the old phone (Android 12 and newer).

### Fixed
- The ride timer no longer runs slow when the phone throttles the app in the background; it shows the real time and leaves out pauses (#141).
- A ride that starts and stops at the same place (or never moved) now shows as a dot on the history map instead of being counted but invisible (#136).
- If your rides cannot be opened when the app starts, you now see a message with "Try again" instead of a screen that never goes away (#139).
- If the recording service cannot start, the ride screen closes instead of sitting there without recording (#141).
- Choosing a profile photo shows a message when photo access is denied instead of doing nothing, and no longer leaves temporary files behind (#145).
- The place search no longer stays on "loading" after a network or certificate error; it says it is unavailable (#145).
- Ending a ride from the lock screen or the notification and then opening the app no longer starts a new ride (#152).
- The profile photo no longer turns black after an app update on iPhone; an unreadable photo shows the blank avatar (#134).
- Following a route: a stretch you ride twice is drawn once and no longer looks darker (#57).
- The name field in the first start no longer counts leading spaces toward the 30 characters (#123).
- If the map's tiles fail to load once (for example offline), they come back on the next try instead of staying blank until the app restarts (#60).
- If a ride cannot be saved when it starts, the app no longer shows it as recording; you get an error instead (#141).
- Opening a ride from History while you switch tabs no longer risks an error.

## 1.5.0+17 — 2026-11-19

### Fixed
- Phones without a portrait-only flag are no longer excluded from the Play Store listing; the app still runs in portrait only.

### Added
- Rides now record the height: the ride screen shows the running ascent and descent, the history card shows the
  ascent (or the descent for snowboard and ski), and the ride detail shows both. Older rides and rides
  without height data show nothing (#97).
- The History tab has a Map view next to the list: all your rides at once as lines in the colour of their
  activity, or as a heatmap, with an activity menu to tick the activities you want to see. Tap a line to see one card: the best
  ride of that route, with its best time and a count that opens all rides of the route; the tapped ride shows
  its direction and its start and finish on the map. The location button sets the pin and shows its whole
  5 km circle with some room around it. Press and hold the map (or use
  the location button) to set a pin and show only the rides within 1 to 50 km of it (#96).
- Search a place by name on the map (magnifier next to the activity menu) and set the pin there; the
  typed text goes to Photon (OpenStreetMap data) only while you use it (#106).

### Changed
- The map opens on your own activity from Settings (you can still tick others on and off). Its activity menu
  works on the map only and leaves the History list alone, and an entry ticks or unticks all activities at
  once. The pin with its radius works on the map only as well (#96).
- The map's activity menu lists every activity, dimming those without rides (#113).
- On the map, the search and filters at the top only act where they make sense: the activity filter and the sort
  order stay with the list, and the filter menu shows only year, months, favourites and routes there. The
  activity button shows how many routes the map draws ("12 of 40 routes"); rides on the same line count as one route, also without "follow", whether
  the search, the filters, the activity menu or the pin's radius hide the rest (#113).
- On the map, Back closes the open menu, place search or ride card first instead of leaving the tab (#115). The
  keyboard no longer pops up again after the filter sheet, a route group or a found place closes, and the
  place search takes the typing from the header search (#116, #117). With a pin set, typing a search no longer
  zooms the map away from the circle (#121).
- The map keeps rides and the pin's circle clear of the buttons on top when it frames them, frames the rides again after the pin is removed, and frames them after a filter changed in the list (#118).
- Clearing a search on the map brings the lines back at once instead of blinking while they are drawn again (#127).
- The History tab shows the List/Map switch and the map also before your first ride, with a note "No rides yet", so you see the map is there (#122).
- Place names on every map and in the ride previews follow the app language: German names in the German app instead of English ones, also for places written in another script, which show the German name above it (#128, #131). Previews are drawn again once per language.
- The route comparison lists the fastest follow first and shows the top speed next to the average.
- The tabs no longer change by swiping sideways, only through the bar at the bottom, so maps can be
  panned and pinched freely.

## 1.4.0+15 — 2026-11-10

### Added
- Snowboard and ski are new activities, with their own icons, for rides in winter (#94).

## 1.3.3+14 — 2026-11-09

### Changed
- Retrail has a new app icon: the orange R with the route pin on a dark brown tile, on Android and
  iPhone, larger on the home screen. It also shows on the welcome step, the Android start screen and
  the iPhone Live Activity. Android 13+ themed icons are supported.
- The countdown voice is now a fixed, natural recorded voice in German and English instead of the
  phone's system voice. It sounds the same on every phone, starts without delay and no longer reads
  odd text on iPhones (#81).

### Fixed
- Android: while recording, the status bar shows a white Retrail R instead of a blank blob.
- Profile: the photo chooser is centred under the avatar again.
- Ride previews: a map tile that fails to draw no longer breaks the preview, and a ride card no longer
  shows a broken image when its preview is requested twice at once (#88).

### Added
- iOS: the app is prepared for the App Store (signing, privacy manifest, iOS 15 minimum).

## 1.3.1+8 — 2026-10-30

First public release on Google Play. Summary in `docs/play-store.md` § Release notes.
