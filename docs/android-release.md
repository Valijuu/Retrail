# Android release (Play Store)

App ID: `io.github.valijuu.retrail` — fixed once the first build is uploaded.

## Two keys

| Key | Who holds it | Used for |
|---|---|---|
| **App-signing key** | Google (Play App Signing) | Signs the app users install. Never leaves Google. |
| **Upload key** | you, locally | Signs every bundle you upload, so Play knows it comes from you. |

A lost or leaked upload key is recoverable: the account owner asks Play support
for an upload key reset (Play Console → Test and release → App integrity → App
signing → *Request upload key reset*, with a new certificate exported as PEM).
That takes a few days. Keep a backup anyway.

## The upload key on this machine

Created 2026-10-06:

| | |
|---|---|
| Keystore | `~/retrail-upload.jks` (PKCS12, RSA 2048, valid until 2054) |
| Alias | `upload` |
| Owner | `CN=Valijuu, O=Retrail` |
| SHA-256 | `DB:BA:13:5D:DE:ED:B1:A0:58:CB:72:E9:2E:E6:F1:84:6A:F1:1A:AA:0F:32:65:88:D5:8A:19:1F:7E:19:A0:61` |
| Passwords | in `android/key.properties` (store and key password are the same) |

Both files are outside git (`android/.gitignore` ignores `key.properties`,
`*.jks`, `*.keystore`) and `chmod 600`. **Back up** the `.jks` file (USB stick
or cloud storage) and copy the password into a password manager. Without both,
only an upload key reset helps.

### Recreate it (new machine, or after a reset)

On a new machine with the backup: copy the `.jks` to `~/retrail-upload.jks` and
write `android/key.properties` as below.

To create a new key (only before the first upload, or for an upload key reset),
`keytool` ships with any JDK (here `/usr/lib/jvm/java-17-openjdk-amd64/bin/keytool`):

```sh
PW=$(openssl rand -hex 24)
keytool -genkeypair -keystore ~/retrail-upload.jks -storetype PKCS12 \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload \
  -storepass "$PW" -keypass "$PW" -dname "CN=Valijuu, O=Retrail"
printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=upload\nstoreFile=%s\n' \
  "$PW" "$PW" "$HOME/retrail-upload.jks" > android/key.properties
chmod 600 android/key.properties ~/retrail-upload.jks
unset PW
```

`android/key.properties` (never commit):

```properties
storePassword=<password>
keyPassword=<password>
keyAlias=upload
storeFile=/home/<you>/retrail-upload.jks
```

For an upload key reset, Play wants the new certificate as PEM:

```sh
keytool -export -rfc -keystore ~/retrail-upload.jks -alias upload \
  -file upload_certificate.pem
```

## How the build uses it

`android/app/build.gradle.kts` signs release builds with this key when
`key.properties` exists, and with the debug key otherwise (so
`flutter run --release` still works without it; Play rejects debug-signed
bundles).

## Build and check

```sh
tool/build_release.sh
```

It runs `flutter build appbundle --release`, checks with `keytool` that the
bundle is signed with the upload key above (`CN=Valijuu`), not
`CN=Android Debug`, and stores it as `release/retrail-<version>.aab`
(gitignored). The global skill script does the same:
`~/.claude/skills/play-release/scripts/build-release.sh --expect-owner "CN=Valijuu" --name retrail`
(used for 1.0.1+2; 1.1.0+3 to 1.3.1+8 were built with `tool/build_release.sh`). Upload that file in the Play Console. Bump
`version:` in `pubspec.yaml` (the `+N` build number) for every upload.

## Orientation

Retrail is portrait-only on purpose (#84). The lock lives in
`AndroidManifest.xml` (`screenOrientation="portrait"`) and in `lib/main.dart`
(`setPreferredOrientations`). Android 16+ ignores the lock on tablets and
foldables; we accept that because the app targets phones.

## Device check of the History map

Before a release that touches the History map, run `tool/android_device_check.py` against a phone with the
debug app installed (`flutter build apk --debug && adb install -r build/app/outputs/flutter-apk/app-debug.apk`,
German UI, at least one ride with a route). It drives the app through adb, saves no screenshot and no position,
and puts location services, Wi-Fi and mobile data back as they were. It checks: the services-off hint and its
way to the location settings, the radius slider value, the position stream pausing under a sheet, the stream
error hint (best effort, the system does not always send one), the offline place search and its answer after
typing and deleting a character. Needs the phone unlocked and awake; takes about four minutes.

Not covered by the script, check by hand: the pin drag keeps its grab point, a theme switch followed at once by
"My location", the empty history (move the app's `retrail.sqlite` aside with `run-as`, start the app, move it
back, compare the md5), the start frame after the first ride, a dialog (not only a sheet) over the map.

## Device check of the navigation announcements

Before a release that touches the announcements (`/lib/navigation`, `navigation_cues`, `turn_cues`, the clips),
run `tool/android_navigation_check.py` against an Android phone with the debug app (`.debug`) installed, started
once, unlocked and on USB power. `--dry-run` checks the route, the patch anchors and the device without changing
anything. A full run takes about 35 minutes plus the build and plays the clips aloud.

It builds its own debug APK from a `git worktree` of HEAD in a temp folder with two changes that must never ship:
`forceLocationManager: true` (Google's fused provider ignores adb mock locations) and no detailed trace (a debug
build traces metres exactly, the release trace rounds them). Uncommitted changes are therefore not in the build;
`--apk <file>` installs a patched APK built earlier and `--no-install` uses what is installed (then the trace check
is a SKIP and the mock fixes may not arrive). At the end the APK found on the phone is installed again.

Rides on an invented 3.4 km route with four turns: A records the best ride with a 70 s gap, B follows it and stops
at the finish, C follows it in reverse in vibrate mode, then rides to the finish with music from the Files
app's audio preview in front (the app in the background, as in a pocket; the music check is a SKIP without that
app), D leaves the route, E cuts a corner, N refuses notifications. `--rides BC` runs only some of them (A, the
best ride, always runs).

The app's database and settings are backed up inside its sandbox (`files/navcheck_backup`) and restored with an md5 check. The snapshot
of the phone and the APK found on it are kept in `~/.cache/retrail-navcheck/` until the phone is restored; if a
run loses the phone (cable pulled), connect it again and run `tool/android_navigation_check.py --restore`. A new
run refuses to start while that state is there.

Checks (status of 2026-12-10/11 on a Pixel 7):
1. B: distance marks 3 km to 50 m and the finish, all played: passing.
2. B: turn hints on the right side (left, right, right, left): passing.
3. #210: stopped at the finish, the finish ends and "Zeitvergleich beendet" follows: passing.
4. #211/#212: the comparison at every km in 5 s steps, the best ride's 70 s pause not counted: passing.
5. B: the audio focus is released after each group of clips and after the ride: passing.
6. C: reverse direction without a best ride shows "Gegenrichtung" and "Ohne Zeitvergleich": passing.
7. #216: in vibrate mode the clips still play and no ringer chip is shown (the ringer is set back to normal after C): new, not yet run on the phone.
8. C: distance marks in the reverse direction, app in the background: passing.
9. C: turn hints in the reverse direction (right, left, left, right): passing.
10. C: the audio focus is released, app in the background: passing.
11. C: music of another app is ducked during a clip and back afterwards, volume unchanged: passing.
12. #213: the trace has no coordinate and its metres are in 100 m steps: passing.
13. D: leaving the route ends the comparison (clip `route_left+time_off`, chip "Zeitvergleich aus"): passing.
14. E: cutting a corner ends the comparison as a shortcut: passing.
15. N: refused notifications show "Ansagen aus: Benachrichtigungen nicht erlaubt": implemented, not yet
    confirmed (the only run lost the phone).

Not covered: the iPhone, real GPS (speed, accuracy and drop-outs are ideal here, the mock fixes carry no speed),
real headphones and Bluetooth, the Release build itself (the patched debug build stands in for its trace), and
the audio focus the app holds for about 8 s when a recorded follow starts (seen once, probably the countdown;
not judged). The location permissions it grants stay granted.

Checks to add later (TODO):
- the best-time switch off: distance cues only, chip "Ohne Zeitvergleich"
- a turnaround during the ride ends the comparison ("Richtung gewechselt")
- a pause during the ride: nothing announced while paused, the next fix is a jump
- #212 with a mix of activities: a follow with another activity than ride A is not compared and shows the chip
  "Zeitvergleich aus: andere Aktivität" (needs the activity picked in the start flow, which the script does not
  drive yet)
- a loop joined at its start and joined mid-way

## Play Console state

Store texts, graphics, screenshots and all form answers: `docs/play-store.md`.

| Version | Track | Date | Status |
|---|---|---|---|
| 1.0.0+1 | Internal test | 2026-10-07 | active (unreviewed, internal tests need no review) |
| 1.0.0+1 | Closed test (Alpha) | 2026-10-07 | published (first review took ~2 h) — recruiting testers |
| 1.0.1+2 | Closed test (Alpha) | 2026-10-09 | published (test day 3) — fix for recording after a long stop (#70, #72) |
| 1.1.0+3 | Closed test (Alpha) | 2026-10-12 | published — QA report fixes (#73–#76), countdown recording fix (#77), floating snack bars |
| 1.1.1+4 | Closed test (Alpha) | 2026-10-14 | built, upload pending — status bar icons on the dark ride screens (#66), live GPS status in the countdown (#69) |
| 1.1.2+5 | Closed test (Alpha) | 2026-10-18 | built — battery optimization hint (#68), ride menu colour |
| 1.2.0+6 | Closed test (Alpha) | 2026-10-20 | published — followed rides (Spec 20: link, comparison, route filter, #79 time on the route); "Great pace" chip removed. DB migration v3 → v5 on update |
| 1.3.0+7 | Closed test (Alpha) | 2026-10-20 | uploaded — countdown cue (Spec 21, #81: spoken 5…1 + "Ride started", vibration, settings switch), countdown 10 s, stale "GPS off" in the countdown (#78 point 2). New permission `VIBRATE` (normal, no form) |
| 1.3.1+8 | Closed test (Alpha) | 2026-10-21 | built, upload pending — new activity order in every picker (mountainboard after skateboard); store texts reordered too. No new permission |
| 1.3.1+8 | Production | 2026-10-30 | live — promoted from the closed test ("Hochstufen → Produktion", versionCode 8 was already attached), notes in `docs/play-store.md` |
| 1.3.2+9 | Production | 2026-10-31 | built, upload pending — map tile paint failure no longer aborts the preview (`5262a94`), profile photo chooser centred (#86). No manifest change since 1.3.1, so no Data-safety or permission update |

Production access granted 2026-10-30 (closed test passed). Imprint live 2026-10-30 (#67; trader status only before paid features). Releases
follow the global `play-release` skill (`~/.claude/skills/play-release/`).

## CI secrets (Play release workflow)

**Status (2026-11-19):** the workflow is written and on `main`, but it has **never run**: the four secrets
below are not set yet (#132). 1.5.0 was uploaded by hand. Before the first real release with it: set the
secrets, run it once with track `internal`, and check in the Play Console that the release notes
(`de-DE`, `en-US`, from `store/release-notes/<version>.md`) arrived on the track; the notes step
(`whatsNewDirectory`) is untested.

`.github/workflows/android-release.yml` builds the signed bundle and uploads it to a Play track. Run it
by hand: GitHub → Actions → Android release → Run workflow (track `internal` first, upload on). These
repository secrets are created once, by hand, in a real terminal or on GitHub, never via chat:

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 ~/retrail-upload.jks` (the upload key from above) |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password (from `android/key.properties`) |
| `ANDROID_KEY_PASSWORD` | the key password (same value as above) |
| `PLAY_SERVICE_ACCOUNT_JSON` | JSON key of a Play Console service account with release rights for this app |

The service account is created in Play Console → Setup → API access (Google Cloud project linked, role
"Release manager" for Retrail). Its JSON key goes into the secret, never into the repo.

The workflow fails before the build if a secret is missing, and refuses a bundle that is not signed with
the upload key. Release notes come from `store/release-notes/<version>.md` (the `## de` and `## en`
sections) and must exist before the run.

The `Play listing sync` workflow (`tool/play_listing_sync.py`) uses the same `PLAY_SERVICE_ACCOUNT_JSON` to update the store texts, screenshots, feature graphic and icon from `store/play`. Run it as a dry run first; the service account needs the right to manage the store presence, which the "Release manager" role may not include (untested).

The first Play run for a new app still needs the manual steps in `docs/play-store.md`; CI is for the
updates after that.
