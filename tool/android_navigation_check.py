#!/usr/bin/env python3
"""Checks the navigation announcements of a recorded follow on a connected Android phone (#166, #210-#214).

    tool/android_navigation_check.py [--serial SERIAL] [--package ID] [--apk PATH | --no-install]
                                     [--no-music] [--rides ABCDEN] [--dry-run]

Rides a synthetic route with mock GPS through the installed debug app and judges what the
unit tests cannot: the clips play with real fix timing, the time comparison against a best
ride, the chips on the follow screen, the audio focus and the release trace.

The route is invented and lies in the open South Pacific, far from any real place. Rides:

  A  records the best ride (10 m/s, no fix for 70 s at 1.5 km: a gap in its trackpoints, #211)
  B  follows A with recording at 9 m/s and stops the recording right at "Ziel erreicht" (#210)
  C  follows A in the reverse direction (no best ride there), the app in the background behind music
  D  follows A and leaves the route: the comparison ends with "Zeitvergleich beendet"
  E  follows A and cuts a corner: a shortcut ends the comparison
  N  refuses the notification permission and starts a follow: the chip says why it is silent

Mock locations need two changes the app must never ship, so by default the script builds its
own debug APK from a scratch copy (a `git worktree` of HEAD in a temp folder, removed again):
`forceLocationManager: true` in `lib/tracking/location_source.dart` (Google's fused provider
ignores adb mock locations) and `detailedTrace` off in `lib/navigation/navigation_session.dart`
(a debug build traces metres exactly; the release trace rounds them, #213). It installs that
APK over the debug app with `adb install -r` (data kept) and reinstalls the APK it found at the
end. `--apk` installs a patched APK built earlier; `--no-install` uses what is installed.

The phone is put back as it was in any case: location services, mock-location permission of
the shell, test providers, ringer, stay-awake, notification permission, the debug app's
database and settings (backed up inside the app's sandbox, never copied off the phone) and the
installed APK. Only the debug package is touched; the release app never. No screenshot and no
position is saved. Prints PASS, FAIL or SKIP per check; exits 1 on a FAIL. Takes about 35 min.
See "Device check of the navigation announcements" in docs/android-release.md.
"""
import argparse
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import wave
from dataclasses import asdict, dataclass, field

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from android_device_check import Device, Report  # noqa: E402

DEFAULT_PACKAGE = "io.github.valijuu.retrail.debug"
RELEASE_PACKAGE = "io.github.valijuu.retrail"
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# German UI texts (lib/l10n/app_de.arb).
TAB_HISTORY = r"^\|Verlauf"
TAB_START = r"^\|Start\n"
BTN_DENY = r"Nicht zulassen"
VIEW_LIST = r"^\|Liste$"
BTN_START_TRACKING = r"Tracking starten"
BTN_END_RIDE = r"^\|Fahrt beenden$"
BTN_END_CONFIRM = r"^\|Beenden$"
BTN_SKIP_NOTE = r"^\|Überspringen$"
BTN_DISCARD = r"^\|Fahrt verwerfen$"
BTN_FOLLOW = r"Strecke nachfahren$"
BTN_RECORD = r"^\|Aufzeichnen$"
CHIP_RINGER = r"Ansagen stumm: Klingelton aus"
CHIP_DISTANCE_ONLY = r"Ohne Zeitvergleich"
CHIP_TIME_OFF = r"Zeitvergleich aus"
CHIP_NOTIFICATIONS = r"Ansagen aus: Benachrichtigungen nicht erlaubt"
REVERSE_LABEL = r"Gegenrichtung"

# The synthetic route: legs of (bearing in degrees, metres) from an origin in the open
# South Pacific. Turns: left, right, right, left (reverse: right, left, left, right).
ORIGIN = (-45.0, -128.0)
LEGS = [(90, 1100), (0, 700), (90, 800), (180, 500), (90, 300)]
TURNS_FORWARD = ["left", "right", "right", "left"]
TURNS_REVERSE = ["right", "left", "left", "right"]
DISTANCE_MARKS = ["remaining_3000", "remaining_2000", "remaining_1000", "remaining_500",
                  "remaining_100", "remaining_50", "finish"]
BEST_SPEED, FOLLOW_SPEED = 10.0, 9.0
BEST_GAP_AT_M, BEST_GAP_S = 1500.0, 70

# The patches for the scratch build: (file, anchor, replacement). Never committed.
PATCHES = [
    ("lib/tracking/location_source.dart",
     "        intervalDuration: const Duration(seconds: 1),\n      );",
     "        intervalDuration: const Duration(seconds: 1),\n"
     "        forceLocationManager: true,\n      );"),
    ("lib/navigation/navigation_session.dart",
     "this.detailedTrace = kDebugMode,",
     "this.detailedTrace = false && kDebugMode,"),
]

TONE_DEVICE_PATH = "/sdcard/Download/retrail_navcheck_tone.wav"
FILES_PREVIEW = "com.google.android.apps.nbu.files/.gateway.preview.AudioPreviewActivity"
COORDINATE = re.compile(r"-?\d{1,3}\.\d{4,}")
RINGER_NAMES = {"0": "SILENT", "1": "VIBRATE", "2": "NORMAL"}

# What a run changed, kept on this computer until the phone is restored: the snapshot and
# the APK that was installed. `--restore` uses it when a run lost the phone (cable pulled).
STATE_DIR = os.path.join(os.path.expanduser("~"), ".cache", "retrail-navcheck")
STATE_FILE = os.path.join(STATE_DIR, "state.json")
ORIGINAL_APK = os.path.join(STATE_DIR, "original.apk")


def log(message: str) -> None:
    print(f"{time.strftime('%H:%M:%S')} {message}", flush=True)


# --------------------------------------------------------------------------- route


class Route:
    """The synthetic route in metres east/north of [ORIGIN]."""

    def __init__(self, reverse: bool = False):
        points = [(0.0, 0.0)]
        for bearing, metres in LEGS:
            x, y = points[-1]
            rad = math.radians(bearing)
            points.append((x + metres * math.sin(rad), y + metres * math.cos(rad)))
        self.points = points[::-1] if reverse else points
        self.length = sum(m for _, m in LEGS)

    def at(self, along: float) -> tuple[float, float]:
        for (x1, y1), (x2, y2) in zip(self.points, self.points[1:]):
            seg = math.hypot(x2 - x1, y2 - y1)
            if along <= seg:
                f = along / seg
                return x1 + f * (x2 - x1), y1 + f * (y2 - y1)
            along -= seg
        return self.points[-1]

    def drive(self, speed: float, start: float = 0.0, end: float | None = None,
              gap_at: float = -1.0, gap_s: int = 0):
        """Positions one second apart; None for a second without a fix."""
        end = self.length if end is None else end
        along, gapped = start, False
        while along < end:
            if not gapped and 0 <= gap_at <= along:
                gapped = True
                yield from [None] * gap_s
            yield self.at(along)
            along += speed
        yield self.at(end)


def straight(a: tuple[float, float], b: tuple[float, float], speed: float):
    steps = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / speed))
    for i in range(1, steps + 1):
        yield a[0] + (b[0] - a[0]) * i / steps, a[1] + (b[1] - a[1]) * i / steps


def to_lat_lon(x: float, y: float) -> tuple[float, float]:
    m_lat = 111320.0
    m_lon = m_lat * math.cos(math.radians(ORIGIN[0]))
    return ORIGIN[0] + y / m_lat, ORIGIN[1] + x / m_lon


# --------------------------------------------------------------------------- watchers


class Feeder(threading.Thread):
    """Sends one mock fix per second (gps and fused test providers) through one adb
    shell. Holds the last position while it has no plan or while [paused]."""

    def __init__(self, adb_base: list[str], dry: bool = False):
        super().__init__(daemon=True)
        self.adb_base, self.dry = adb_base, dry
        self.position: tuple[float, float] | None = None
        self.plan = None
        self.paused = threading.Event()
        self.idle = threading.Event()
        self.stopped = threading.Event()
        self.sent = 0
        self.shell = None

    def follow(self, plan) -> None:
        self.idle.clear()
        self.plan = iter(plan)

    def hold(self, position: tuple[float, float]) -> None:
        self.plan, self.position = None, position
        self.idle.set()

    def _send(self, x: float, y: float) -> None:
        self.sent += 1
        if self.dry:
            return
        lat, lon = to_lat_lon(x, y)
        line = "".join(
            f"cmd location providers set-test-provider-location {p} "
            f"--location {lat:.7f},{lon:.7f} --accuracy 4\n" for p in ("gps", "fused"))
        for _ in range(2):
            try:
                if self.shell is None or self.shell.poll() is not None:
                    self.shell = subprocess.Popen(
                        self.adb_base + ["shell"], stdin=subprocess.PIPE,
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
                self.shell.stdin.write(line)
                self.shell.stdin.flush()
                return
            except (BrokenPipeError, OSError):
                self.shell = None

    def run(self) -> None:
        tick = time.monotonic()
        while not self.stopped.is_set():
            send = True
            if self.plan is not None and not self.paused.is_set():
                try:
                    step = next(self.plan)
                    if step is None:
                        send = False  # a second without a fix
                    else:
                        self.position = step
                except StopIteration:
                    self.plan = None
                    self.idle.set()
            if send and self.position is not None:
                self._send(*self.position)
            tick += 1
            time.sleep(max(0.0, tick - time.monotonic()))
        if self.shell is not None:
            try:
                self.shell.stdin.close()
            except OSError:
                pass

    def wait_idle(self, seconds: float) -> bool:
        return self.idle.wait(seconds)


@dataclass
class Line:
    at: float  # host monotonic time
    ride: str
    text: str


class LogWatch(threading.Thread):
    """Collects the app's `flutter` log lines; each is tagged with the current ride."""

    def __init__(self, adb_base: list[str]):
        super().__init__(daemon=True)
        self.adb_base = adb_base
        self.ride = "-"
        self.lines: list[Line] = []
        self.proc = None

    def run(self) -> None:
        subprocess.run(self.adb_base + ["logcat", "-c"], check=False)
        self.proc = subprocess.Popen(self.adb_base + ["logcat", "-v", "time", "-s", "flutter:V"],
                                     stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                     text=True, errors="replace")
        for raw in self.proc.stdout:
            self.lines.append(Line(time.monotonic(), self.ride, raw.rstrip()))

    def stop(self) -> None:
        if self.proc is not None:
            self.proc.terminate()

    def of(self, ride: str, pattern: str = "navigation:") -> list[Line]:
        return [line for line in self.lines if line.ride == ride and re.search(pattern, line.text)]

    def wait(self, ride: str, pattern: str, seconds: float) -> Line | None:
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            found = self.of(ride, pattern)
            if found:
                return found[0]
            time.sleep(0.2)
        return None


@dataclass
class AudioSample:
    at: float
    ride: str
    focus: list[str]
    ducked: str
    players: list[tuple[str, str]]
    volume: str


class AudioWatch(threading.Thread):
    """Samples the audio focus stack, the ducked players and the music volume about
    once a second (`dumpsys audio`)."""

    def __init__(self, dev: Device):
        super().__init__(daemon=True)
        self.dev = dev
        self.ride = "-"
        self.samples: list[AudioSample] = []
        self.stopped = threading.Event()

    def run(self) -> None:
        while not self.stopped.is_set():
            out = self.dev.shell("dumpsys audio")
            stack = re.search(r"Audio Focus stack entries.*?\n(.*?)No external focus", out, re.S)
            focus = re.findall(r"pack: (\S+)", stack.group(1)) if stack else []
            ducked = re.search(r"ducked players piids:[ \t]*\n(.*)", out)
            players = re.findall(r"AudioPlaybackConfiguration piid:\d+ deviceIds:\S* "
                                 r"type:android\.media\.(?:AudioTrack|MediaPlayer) "
                                 r"u/pid:(\d+)/\d+ state:(\w+)", out)
            volume = re.search(r"- STREAM_MUSIC:.*?streamVolume:(\d+)", out, re.S)
            self.samples.append(AudioSample(
                time.monotonic(), self.ride, focus,
                " ".join(re.findall(r"\d+", ducked.group(1).split("piids:", 1)[1]))
                if ducked and "piids:" in ducked.group(1) else "", players,
                volume.group(1) if volume else "?"))
            self.stopped.wait(0.8)


# --------------------------------------------------------------------------- phone state


@dataclass
class PhoneState:
    """What the script changes on the phone, read before it changes anything."""

    location_mode: str = ""
    ringer: str = ""
    stay_on: str = ""
    mock_uid_mode: str = "default"
    mock_providers: list[str] = field(default_factory=list)
    notifications_granted: bool = True
    music_volume: str = ""

    @classmethod
    def read(cls, dev: Device, package: str) -> "PhoneState":
        perms = dev.shell(f"dumpsys package {package}")
        granted = re.search(r"android\.permission\.POST_NOTIFICATIONS: granted=(\w+)", perms)
        uid_mode = re.search(r"Uid mode: MOCK_LOCATION: (\w+)",
                             dev.shell("appops get 2000 android:mock_location"))
        return cls(
            location_mode=dev.shell("settings get secure location_mode").strip(),
            ringer=dev.shell("settings get global mode_ringer").strip(),
            stay_on=dev.shell("settings get global stay_on_while_plugged_in").strip(),
            mock_uid_mode=uid_mode.group(1) if uid_mode else "default",
            mock_providers=re.findall(r"(\w+) provider \[mock\]", dev.shell("dumpsys location")),
            notifications_granted=(granted is None or granted.group(1) == "true"),
            music_volume=re.sub(r"\D", "", dev.shell(
                "cmd media_session volume --stream 3 --get").split("volume is")[-1][:4]),
        )

    def restore(self, dev: Device, package: str) -> None:
        for provider in ("gps", "network", "fused"):
            if provider not in self.mock_providers:
                dev.shell(f"cmd location providers remove-test-provider {provider}")
        dev.shell(f"appops set 2000 android:mock_location {self.mock_uid_mode}")
        dev.shell("cmd location set-location-enabled "
                  + ("false" if self.location_mode in ("0", "", "null") else "true"))
        if self.ringer in RINGER_NAMES:
            dev.shell(f"cmd audio set-ringer-mode {RINGER_NAMES[self.ringer]}")
        dev.shell(f"settings put global stay_on_while_plugged_in {self.stay_on or 0}")
        notifications = f"{package} android.permission.POST_NOTIFICATIONS"
        dev.shell(f"pm {'grant' if self.notifications_granted else 'revoke'} {notifications}")
        if self.notifications_granted:
            dev.shell(f"pm clear-permission-flags {notifications} user-set user-fixed")
        dev.shell(f"rm -f {TONE_DEVICE_PATH}")


class AppData:
    """Backs up the debug app's database and settings inside its own sandbox (`run-as`)
    and puts them back; the data never leaves the phone."""

    BACKUP = "files/navcheck_backup"
    FILES = "app_flutter/retrail.sqlite shared_prefs/FlutterSharedPreferences.xml"

    def __init__(self, dev: Device, package: str):
        self.dev, self.package = dev, package
        self.saved = False
        self.md5 = ""

    def _run(self, script: str) -> str:
        return self.dev.shell(f"run-as {self.package} sh -c '{script}'")

    def backup(self) -> None:
        self.dev.shell(f"am force-stop {self.package}")
        if "retrail.sqlite" not in self._run("ls app_flutter"):
            raise RuntimeError("the debug app has no database yet: start it once first")
        if "navcheck_backup" in self._run("ls files"):
            raise RuntimeError(f"a backup of an earlier run is still in {self.BACKUP}: "
                               "restore it by hand (see the doc) and remove it")
        self._run(f"mkdir -p {self.BACKUP} && cp -p app_flutter/retrail.sqlite* "
                  f"shared_prefs/FlutterSharedPreferences.xml {self.BACKUP}/ && "
                  f"touch {self.BACKUP}/started")
        self.md5 = self._run(f"cd {self.BACKUP} && md5sum retrail.sqlite FlutterSharedPreferences.xml")
        if self.md5.count("\n") < 2:
            raise RuntimeError("the backup inside the app sandbox failed")
        self.saved = True

    def enable_announcements(self) -> None:
        """Switches the announcements on in the settings file (restored afterwards)."""
        prefs = self._run("cat shared_prefs/FlutterSharedPreferences.xml")
        key = "flutter.navigation_announcements_enabled"
        if f'name="{key}" value="true"' in prefs:
            return
        prefs = re.sub(rf'\s*<boolean name="{key}" value="false" />', "", prefs)
        prefs = prefs.replace("</map>", f'    <boolean name="{key}" value="true" />\n</map>')
        subprocess.run(self.dev.base + ["shell", f"run-as {self.package} sh -c "
                                        "'cat > shared_prefs/FlutterSharedPreferences.xml'"],
                       input=prefs, text=True, check=True)

    def restore(self) -> bool:
        if not self.saved:
            return True
        self.dev.shell(f"am force-stop {self.package}")
        if not self.md5:  # --restore after a lost run: compare with the backup itself
            self.md5 = self._run(f"cd {self.BACKUP} && md5sum retrail.sqlite FlutterSharedPreferences.xml")
        self._run("find app_flutter -path \"*ride_previews*\" -type f "
                  f"-newer {self.BACKUP}/started -delete; "
                  "rm -f app_flutter/retrail.sqlite-wal app_flutter/retrail.sqlite-shm "
                  "app_flutter/retrail.sqlite-journal; "
                  f"cp -p {self.BACKUP}/retrail.sqlite* app_flutter/ && "
                  f"cp -p {self.BACKUP}/FlutterSharedPreferences.xml shared_prefs/")
        now = self._run("md5sum app_flutter/retrail.sqlite shared_prefs/FlutterSharedPreferences.xml")
        same = [l.split()[0] for l in self.md5.splitlines()] == [l.split()[0] for l in now.splitlines()]
        if same:
            self._run(f"rm -r {self.BACKUP}")
        return same


class ScratchBuild:
    """Builds the debug APK with the test patches from a `git worktree` of HEAD in a temp
    folder, so the patches never reach the checkout, and installs it; the APK that was on the
    phone is kept in [STATE_DIR] until `reinstall_original` puts it back."""

    def __init__(self, dev: Device, package: str):
        self.dev, self.package = dev, package
        self.tmp = tempfile.mkdtemp(prefix="retrail-navcheck-")
        self.worktree = os.path.join(self.tmp, "worktree")
        self.original = ORIGINAL_APK

    def build(self) -> str:
        subprocess.run(["git", "-C", REPO, "worktree", "add", "--detach", self.worktree, "HEAD"],
                       check=True, capture_output=True)
        for path, anchor, replacement in PATCHES:
            file = os.path.join(self.worktree, path)
            text = open(file, encoding="utf-8").read()
            if text.count(anchor) != 1:
                raise RuntimeError(f"patch anchor not found once in {path}: update PATCHES")
            open(file, "w", encoding="utf-8").write(text.replace(anchor, replacement))
        local = os.path.join(REPO, "android", "local.properties")
        if os.path.exists(local):
            shutil.copy(local, os.path.join(self.worktree, "android"))
        log("building the patched debug APK in a scratch worktree (a few minutes)")
        subprocess.run(["flutter", "build", "apk", "--debug"], cwd=self.worktree, check=True,
                       stdout=subprocess.DEVNULL)
        return os.path.join(self.worktree, "build/app/outputs/flutter-apk/app-debug.apk")

    def install(self, apk: str) -> None:
        path = self.dev.shell(f"pm path {self.package}").splitlines()[0].replace("package:", "").strip()
        os.makedirs(STATE_DIR, exist_ok=True)
        self.dev.run("pull", path, self.original)
        out = self.dev.run("install", "-r", apk, check=False)
        if "Success" not in out:
            raise RuntimeError(f"adb install -r failed (signing key?): {out.strip()[-200:]}")

    def remove_worktree(self) -> None:
        if os.path.isdir(self.worktree):
            subprocess.run(["git", "-C", REPO, "worktree", "remove", "--force", self.worktree],
                           check=False, capture_output=True)
        shutil.rmtree(self.tmp, ignore_errors=True)


def reinstall_original(dev: Device) -> bool:
    if not os.path.exists(ORIGINAL_APK):
        return True
    out = dev.run("install", "-r", ORIGINAL_APK, check=False)
    if "Success" in out:
        os.remove(ORIGINAL_APK)
        log("reinstalled the original debug APK")
        return True
    log(f"reinstalling the original APK failed, kept in {ORIGINAL_APK}: {out.strip()[-200:]}")
    return False


def save_state(state: "PhoneState", package: str, md5: str) -> None:
    os.makedirs(STATE_DIR, exist_ok=True)
    with open(STATE_FILE, "w", encoding="utf-8") as out:
        json.dump({"package": package, "phone": asdict(state), "md5": md5}, out)


def restore_all(dev: Device, state: "PhoneState", data: "AppData", package: str) -> bool:
    """Puts the phone back; keeps the state file unless every step worked."""
    if dev.run("get-state", check=False).strip() != "device":
        log(f"the phone is not connected: nothing restored. Connect it and run --restore "
            f"(state in {STATE_FILE})")
        return False
    dev.shell(f"am force-stop {package}")
    data_ok = data.restore()
    state.restore(dev, package)
    apk_ok = reinstall_original(dev)
    dev.shell("rm -f /sdcard/retrail_ui.xml")
    after = PhoneState.read(dev, package)
    log(f"phone restored: location_mode {after.location_mode} (was {state.location_mode}), "
        f"ringer {after.ringer} (was {state.ringer}), app data "
        f"{'restored, md5 equal' if data_ok else 'NOT restored: see files/navcheck_backup'}, "
        f"APK {'original' if apk_ok else 'NOT reinstalled'}")
    if after.music_volume != state.music_volume:
        log(f"note: the music volume changed from {state.music_volume} to {after.music_volume}")
    ok = data_ok and apk_ok and after.location_mode == state.location_mode and after.ringer == state.ringer
    if ok and os.path.exists(STATE_FILE):
        os.remove(STATE_FILE)
    return ok


def restore_only(args) -> int:
    """`--restore`: puts the phone back after a run that lost it."""
    if not os.path.exists(STATE_FILE):
        print(f"no saved state in {STATE_FILE}: nothing to restore")
        return 0
    saved = json.load(open(STATE_FILE, encoding="utf-8"))
    dev = Device(args.serial)
    data = AppData(dev, saved["package"])
    data.saved = "navcheck_backup" in data._run("ls files")
    data.md5 = saved["md5"]
    return 0 if restore_all(dev, PhoneState(**saved["phone"]), data, saved["package"]) else 1


# --------------------------------------------------------------------------- app driving


class App:
    """The ride and follow screens of the debug app."""

    def __init__(self, dev: Device, package: str, feeder: Feeder):
        self.dev, self.package, self.feeder = dev, package, feeder
        self.end_button: tuple[int, int] | None = None
        self.confirm_button: tuple[int, int] | None = None

    def launch(self) -> None:
        self.dev.shell(f"monkey -p {self.package} -c android.intent.category.LAUNCHER 1")
        if self.dev.wait_for(TAB_HISTORY, 30) is None:
            raise RuntimeError("the app did not show its tab bar within 30 s (phone locked?)")

    def find(self, pattern: str) -> tuple[int, int] | None:
        for text, centre, _ in self.dev.labelled():
            if re.search(pattern, text):
                return centre
        return None

    def wait_ride_screen(self) -> None:
        if self.dev.wait_for(BTN_END_RIDE, 30) is None:
            raise RuntimeError("the ride screen did not open")
        self.end_button = self.find(BTN_END_RIDE)

    def to_front(self) -> None:
        self.dev.shell(f"monkey -p {self.package} -c android.intent.category.LAUNCHER 1")
        time.sleep(3)

    def start_recording(self) -> list[str]:
        """Starts a plain recording; returns the start minute (read before and after the
        tap, the History card shows one of them)."""
        self.dev.tap(TAB_START)
        time.sleep(2)
        before = self.dev.shell("date +%H:%M").strip()
        self.dev.tap(BTN_START_TRACKING)
        after = self.dev.shell("date +%H:%M").strip()
        self.wait_ride_screen()
        return [before, after]

    def open_ride(self, start: list[str]) -> None:
        self.dev.tap(TAB_HISTORY)
        time.sleep(2)
        if self.dev.has(VIEW_LIST):
            self.dev.tap(VIEW_LIST)
            time.sleep(1.5)
        cards = "|".join(re.escape(minute) for minute in start)
        self.dev.tap(rf"\n(?:{cards}) · ")
        if self.dev.wait_for(BTN_FOLLOW, 10) is None:
            raise RuntimeError("the ride's details did not open")

    def follow_recorded(self, start: list[str]) -> None:
        self.open_ride(start)
        self.dev.tap(BTN_FOLLOW)
        if self.dev.wait_for(BTN_RECORD, 10) is None:
            raise RuntimeError("the follow dialog did not open")
        self.dev.tap(BTN_RECORD)
        self.wait_ride_screen()

    def end_ride(self, discard: bool = False) -> None:
        """Ends the ride while the map stands still (the feeder holds)."""
        self.dev.tap(BTN_END_RIDE)
        if self.dev.wait_for(BTN_END_CONFIRM, 10) is None:
            raise RuntimeError("the end dialog did not open")
        self.confirm_button = self.find(BTN_END_CONFIRM) or self.confirm_button
        self.dev.tap(BTN_END_CONFIRM)
        if self.dev.wait_for(BTN_SKIP_NOTE, 15) is None:
            raise RuntimeError("the note sheet did not open after the ride")
        self.dev.tap(BTN_DISCARD if discard else BTN_SKIP_NOTE)
        time.sleep(1)
        if discard and self.dev.has(BTN_DISCARD):  # a confirmation dialog
            self.dev.tap(BTN_DISCARD)
        time.sleep(2)

    def end_ride_fast(self) -> None:
        """Ends the ride by the positions read earlier, without a UI dump: for a stop
        within a second of the finish clip while the map may still move (#210)."""
        if not (self.end_button and self.confirm_button):
            raise RuntimeError("button positions unknown")
        self.dev.shell(f"input tap {self.end_button[0]} {self.end_button[1]}")
        time.sleep(1.2)
        self.dev.shell(f"input tap {self.confirm_button[0]} {self.confirm_button[1]}")

    def chips(self) -> list[str]:
        """The chips and hints of the follow screen; needs the map to stand still."""
        return [t.strip("|") for t, _, _ in self.dev.labelled()
                if re.search(r"Ansagen|Zeitvergleich|Gegenrichtung", t)]


# --------------------------------------------------------------------------- judging


def clips(lines: list[Line]) -> list[str]:
    return [m.group(1) for l in lines if (m := re.search(r"navigation: playing (\S+)", l.text))]


def check_announcements(report: Report, logs: LogWatch, ride: str, turns: list[str],
                        name: str) -> None:
    played = clips(logs.of(ride))
    missing = [c for c in DISTANCE_MARKS if c not in played]
    turn_sides = [c.split("_")[1] for c in played if re.fullmatch(r"turn_\w+_now", c)]
    if missing:
        report.add("FAIL", f"{name}: distance marks", f"missing {missing}, played {played}")
    else:
        report.add("PASS", f"{name}: distance marks", " ".join(c for c in played if c in DISTANCE_MARKS))
    if turn_sides == turns:
        report.add("PASS", f"{name}: turn hints", f"now-hints {turn_sides}")
    else:
        report.add("FAIL", f"{name}: turn hints", f"expected {turns}, got {turn_sides}")


def check_finish_stop(report: Report, logs: LogWatch, ride: str) -> None:
    lines = logs.of(ride)
    end = next((i for i, l in enumerate(lines) if "session end" in l.text), None)
    off = next((i for i, l in enumerate(lines) if "playing time_off" in l.text), None)
    queued = next((l.text for l in lines if re.search(r"queued distance finish\+.*time_off", l.text)), None)
    if queued is None:
        report.add("FAIL", "#210 finish then time comparison ended", "no finish cue with time_off queued")
    elif end is None:
        report.add("SKIP", "#210 finish then time comparison ended", "the recording was not stopped")
    elif off is None:
        report.add("FAIL", "#210 finish then time comparison ended", "time_off never played after the stop")
    elif off < end:
        report.add("SKIP", "#210 finish then time comparison ended",
                   "the stop came after the whole finish was spoken: not the case of #210")
    else:
        report.add("PASS", "#210 finish then time comparison ended",
                   "session end, then " + ", ".join(clips(lines[end:])))


def check_time_comparison(report: Report, logs: LogWatch, ride: str) -> None:
    gaps = [(float(m.group(1)), int(m.group(2)), float(m.group(3)), float(m.group(4)))
            for l in logs.of(ride)
            if (m := re.search(r"gap ([+-][\d.]+) s: from~\d+m to~(\d+)m, rider ([\d.]+) s, best ([\d.]+) s",
                               l.text))]
    gap_clips = [c for c in clips(logs.of(ride)) if re.fullmatch(r"(ahead|behind)_\d+|level", c)]
    detail = "; ".join(f"{g:+.1f} s at ~{to} m" for g, to, _, _ in gaps) + f" -> {gap_clips}"
    if len(gaps) < 4 or len(gap_clips) < 4:
        report.add("FAIL", "#211/#212 time comparison every km", detail or "no gap traced")
        return
    steps_ok = all(
        c == "level" and abs(g) < 2.5 or
        (m := re.fullmatch(r"(?:ahead|behind)_(\d+)", c)) and int(m.group(1)) % 5 == 0
        and abs(int(m.group(1)) - abs(g)) <= 2.5
        for (g, _, _, _), c in zip(gaps, gap_clips))
    after_gap = [(to, best) for _, to, _, best in gaps if to > BEST_GAP_AT_M]
    pause_left_out = bool(after_gap) and all(
        best < to / BEST_SPEED + BEST_GAP_S / 2 for to, best in after_gap)
    status = "PASS" if steps_ok and pause_left_out else "FAIL"
    why = "" if steps_ok else "a clip is not the 5 s step of its gap; "
    why += "" if pause_left_out else "the best ride's 70 s pause was counted; "
    report.add(status, "#211/#212 time comparison every km", why + detail)


def check_focus(report: Report, audio: AudioWatch, logs: LogWatch, ride: str, package: str,
                music_uid: str | None, music_until: float = 0.0) -> None:
    samples = [s for s in audio.samples if s.ride == ride]
    held = [s for s in samples if package in s.focus]
    plays = [l.at for l in logs.of(ride, r"navigation: playing ")]
    if not samples or not plays:
        report.add("SKIP", f"{ride}: audio focus released", "no samples or no clip played")
        return
    last = max(plays)
    tail = [s for s in samples if s.at > last + 12]
    released_between = sum(
        1 for a, b in zip(plays, plays[1:]) if b - a > 10 and any(
            a + 6 < s.at < b and package not in s.focus for s in samples))
    gaps = sum(1 for a, b in zip(plays, plays[1:]) if b - a > 10)
    ok = bool(held) and released_between == gaps and tail and package not in tail[-1].focus
    report.add("PASS" if ok else "FAIL", f"{ride}: audio focus released",
               f"held in {len(held)} of {len(samples)} samples, released between "
               f"{released_between}/{gaps} clip groups, after the ride: "
               f"{'free' if tail and package not in tail[-1].focus else 'still held'}")
    if music_uid is None:
        return
    window = [s for s in samples if s.at < music_until]
    during = [s for s in window if package in s.focus and s.ducked]
    free = [s for s in window if package not in s.focus]
    last = free[-1] if free else None
    playing_after = last is not None and any(
        uid == music_uid and state == "started" for uid, state in last.players)
    volumes = {s.volume for s in samples}
    ok = bool(during) and last is not None and not last.ducked and playing_after and len(volumes) == 1
    report.add("PASS" if ok else "FAIL", f"{ride}: music ducked and back",
               f"ducked in {len(during)} samples while a clip held the focus; after the last clip: "
               f"ducked=[{last.ducked if last else '?'}], music "
               f"{'playing' if playing_after else 'not playing'}; volume {sorted(volumes)}")


def check_trace(report: Report, logs: LogWatch) -> None:
    lines = [l.text for l in logs.lines if "navigation:" in l.text]
    all_lines = [l.text for l in logs.lines]
    coordinates = [t for t in all_lines if COORDINATE.search(t.split("): ", 1)[-1])]
    exact = [t for t in lines if re.search(r"\b(along|left|from|to)=\d", t)]
    metres = [int(m) for t in lines for m in re.findall(r"\b(?:along|left|from|to)~(\d+)m", t)]
    unrounded = [m for m in metres if m % 100]
    if not lines:
        report.add("SKIP", "#213 release trace", "no navigation trace read")
    elif exact:
        report.add("SKIP", "#213 release trace",
                   "the installed build traces metres exactly (a plain debug build): use the scratch build")
    elif coordinates or unrounded:
        report.add("FAIL", "#213 release trace",
                   f"{len(coordinates)} lines with a coordinate-like number, {len(unrounded)} unrounded metres")
        for line in coordinates[:5]:  # the number itself is masked
            print("      " + COORDINATE.sub("<number>", line), flush=True)
    else:
        report.add("PASS", "#213 release trace",
                   f"{len(all_lines)} lines, no coordinate, {len(metres)} metre values all in 100 m steps")


# --------------------------------------------------------------------------- the run


@dataclass
class Run:
    dev: Device
    package: str
    report: Report
    feeder: Feeder
    logs: LogWatch
    audio: AudioWatch
    app: App
    music: bool
    ride_a_start: list[str] = field(default_factory=list)

    def guarded(self, name: str) -> None:
        """Runs one ride after A; a failure is reported and the next ride still runs."""
        try:
            getattr(self, f"ride_{name.lower()}")()
        except (RuntimeError, LookupError) as error:
            self.report.add("FAIL", f"ride {name}", str(error))
            self.print_trace(name)
            self.feeder.hold(self.feeder.position or Route().at(0))
            time.sleep(3)
            try:
                if self.dev.has(BTN_END_RIDE):
                    self.app.end_ride()
            except (RuntimeError, LookupError):
                self.app.to_front()

    def print_trace(self, name: str, count: int = 25) -> None:
        """The ride's last trace lines: route metres and times only, no position."""
        for line in self.logs.of(name)[-count:]:
            print("      " + line.text.split("navigation: ", 1)[-1], flush=True)

    def ride(self, name: str) -> None:
        self.logs.ride = self.audio.ride = name
        log(f"ride {name}")

    def drive_and_wait(self, plan, seconds: float) -> None:
        self.feeder.follow(plan)
        if not self.feeder.wait_idle(seconds):
            raise RuntimeError("the feeder did not finish its plan in time")

    def ride_a(self) -> None:
        self.ride("A")
        route = Route()
        self.feeder.hold(route.at(0))
        self.app.launch()
        time.sleep(5)
        self.ride_a_start = self.app.start_recording()
        self.feeder.follow(route.drive(BEST_SPEED, end=200))
        self.feeder.wait_idle(60)
        time.sleep(3)
        if not re.search(r"\|0,[1-9]\d km", "".join(t for t, _, _ in self.dev.labelled())):
            raise RuntimeError("the app does not take the mock locations: install a build with "
                               "forceLocationManager (run without --no-install)")
        self.drive_and_wait(route.drive(BEST_SPEED, start=200, gap_at=BEST_GAP_AT_M, gap_s=BEST_GAP_S), 600)
        time.sleep(3)
        self.app.end_ride()

    def ride_b(self) -> None:
        self.ride("B")
        route = Route()
        self.feeder.hold(route.at(0))
        self.app.follow_recorded(self.ride_a_start)
        self.feeder.follow(route.drive(FOLLOW_SPEED))
        finish = self.logs.wait("B", r"queued distance finish", 600)
        if finish is None:
            raise RuntimeError("no finish cue in ride B")
        self.app.end_ride_fast()
        time.sleep(15)
        if self.app.find(BTN_SKIP_NOTE):
            self.app.dev.tap(BTN_SKIP_NOTE)
        check_announcements(self.report, self.logs, "B", TURNS_FORWARD, "B forward")
        check_finish_stop(self.report, self.logs, "B")
        check_time_comparison(self.report, self.logs, "B")
        check_focus(self.report, self.audio, self.logs, "B", self.package, None)

    def ride_c(self) -> None:
        self.ride("C")
        route = Route(reverse=True)
        self.feeder.hold(route.at(0))
        self.app.follow_recorded(self.ride_a_start)
        time.sleep(4)
        chips = self.app.chips()
        reverse = any(re.search(REVERSE_LABEL, c) for c in chips)
        distance_only = any(re.search(CHIP_DISTANCE_ONLY, c) for c in chips)
        self.report.add("PASS" if reverse and distance_only else "FAIL",
                        "C reverse without best ride: chip", f"{chips}")
        self.dev.shell("cmd audio set-ringer-mode VIBRATE")
        shown = self.dev.wait_for(CHIP_RINGER, 20)
        self.dev.shell("cmd audio set-ringer-mode NORMAL")
        start = time.monotonic()
        while time.monotonic() - start < 20 and self.dev.has(CHIP_RINGER):
            pass
        gone = not self.dev.has(CHIP_RINGER)
        self.report.add("PASS" if shown is not None and gone else "FAIL", "#214 ringer chip",
                        f"vibrate: shown after {shown and round(shown, 1)} s; normal: "
                        f"{'gone' if gone else 'still shown'} after {round(time.monotonic() - start, 1)} s")
        music_uid = self.start_music() if self.music else None
        if self.music and music_uid is None:
            self.report.add("SKIP", "C: music ducked and back", "no Files app (audio preview) or its uid on this phone")
        # The music app stays in front to the finish, as in a pocket: the clips come
        # from the recording service while the app is in the background.
        self.feeder.follow(route.drive(BEST_SPEED))
        if self.logs.wait("C", r"queued distance finish", 500) is None:
            raise RuntimeError("no finish cue in ride C (the app was in the background)")
        self.feeder.wait_idle(30)
        time.sleep(15)
        music_until = time.monotonic()
        self.app.to_front()  # the preview stops here
        self.app.end_ride()
        check_announcements(self.report, self.logs, "C", TURNS_REVERSE, "C reverse")
        check_focus(self.report, self.audio, self.logs, "C", self.package, music_uid, music_until)

    def start_music(self) -> str | None:
        """Plays a quiet generated tone through the Files app's audio preview."""
        if "nbu.files" not in self.dev.shell("pm list packages com.google.android.apps.nbu.files"):
            return None
        tone = os.path.join(tempfile.mkdtemp(prefix="retrail-navcheck-tone-"), "tone.wav")
        with wave.open(tone, "wb") as out:
            out.setnchannels(1), out.setsampwidth(2), out.setframerate(22050)
            out.writeframes(b"".join(
                int(2600 * math.sin(2 * math.pi * 330 * i / 22050)).to_bytes(2, "little", signed=True)
                for i in range(22050 * 2)) * 200)
        self.dev.run("push", tone, TONE_DEVICE_PATH)
        shutil.rmtree(os.path.dirname(tone), ignore_errors=True)
        self.dev.shell(f"am start -a android.intent.action.VIEW -d file://{TONE_DEVICE_PATH} "
                       f"-t audio/wav -n {FILES_PREVIEW}")
        time.sleep(4)
        uid = re.search(r"(?:userId|appId)=(\d+)", self.dev.shell("dumpsys package com.google.android.apps.nbu.files"))
        return uid.group(1) if uid else None

    def ride_d(self) -> None:
        """Leaves the route: off it for 25 s after 1.3 km, then holds there."""
        self.ride("D")
        route = Route()
        self.feeder.hold(route.at(0))
        self.app.follow_recorded(self.ride_a_start)
        x, y = route.at(1300)
        plan = list(route.drive(BEST_SPEED, end=1300)) + list(straight((x, y), (x + 80, y), 20)) \
            + list(straight((x + 80, y), (x + 80, y + 250), BEST_SPEED))
        self.drive_and_wait(plan, 300)
        off = self.logs.wait("D", r"time comparison off leftRoute", 20)
        clip = self.logs.wait("D", r"queued \w+ \S*time_off", 5)
        time.sleep(3)
        chips = self.app.chips()
        chip = any(re.search(CHIP_TIME_OFF, c) for c in chips)
        self.report.add("PASS" if off and clip and chip else "FAIL", "D route left ends the comparison",
                        f"trace {'yes' if off else 'no'}, clip {clip.text.split('queued ')[-1] if clip else 'none'}, "
                        f"chips {chips}")
        self.app.end_ride()

    def ride_e(self) -> None:
        """Cuts the first corner fast (150 m before to 150 m after, 25 m/s)."""
        self.ride("E")
        route = Route()
        self.feeder.hold(route.at(0))
        self.app.follow_recorded(self.ride_a_start)
        plan = list(route.drive(BEST_SPEED, end=950)) + list(straight(route.at(950), route.at(1250), 25)) \
            + list(route.drive(BEST_SPEED, start=1250, end=1450))
        self.drive_and_wait(plan, 300)
        off = self.logs.wait("E", r"time comparison off (\w+)", 10)
        reason = re.search(r"time comparison off (\w+)", off.text).group(1) if off else "none"
        self.report.add("PASS" if reason == "shortcut" else "FAIL", "E shortcut ends the comparison",
                        f"reason {reason}")
        time.sleep(3)
        self.app.end_ride()

    def ride_n(self) -> None:
        """Refuses the notifications and starts a recorded follow without moving."""
        self.ride("N")
        route = Route()
        self.feeder.hold(route.at(0))
        self.dev.shell(f"pm revoke {self.package} android.permission.POST_NOTIFICATIONS")
        self.app.launch()
        self.app.open_ride(self.ride_a_start)
        self.dev.tap(BTN_FOLLOW)
        if self.dev.wait_for(BTN_RECORD, 10) is None:
            raise RuntimeError("the follow dialog did not open")
        self.dev.tap(BTN_RECORD)
        time.sleep(3)
        if "permissioncontroller" in self.dev.focus() and self.dev.has(BTN_DENY):
            self.dev.tap(BTN_DENY)  # the app asks again: refuse (flags are restored)
        self.app.wait_ride_screen()
        shown = self.dev.wait_for(CHIP_NOTIFICATIONS, 20)
        self.report.add("PASS" if shown is not None else "FAIL", "N notifications refused: chip",
                        f"{'shown' if shown is not None else 'not shown'}")
        self.app.end_ride(discard=True)


def preflight(dev: Device, args) -> str | None:
    devices = [l.split()[0] for l in dev.run("devices").splitlines()[1:] if l.strip().endswith("device")]
    if not devices:
        return "no device: connect one and allow USB debugging"
    if len(devices) > 1 and not args.serial:
        return f"{len(devices)} devices: pass --serial"
    if args.package == RELEASE_PACKAGE or not args.package.endswith(".debug"):
        return f"refusing {args.package}: only the debug package (ending in .debug) is allowed"
    if not re.search(rf"^package:{re.escape(args.package)}\r?$", dev.shell("pm list packages"), re.M):
        return f"{args.package} is not installed"
    if "run-as: package not debuggable" in dev.shell(f"run-as {args.package} id"):
        return f"{args.package} is not debuggable: not a debug build"
    return None


def dry_run(args) -> int:
    forward, reverse = Route(), Route(reverse=True)
    feeder = Feeder([], dry=True)
    for plan in (forward.drive(BEST_SPEED, gap_at=BEST_GAP_AT_M, gap_s=BEST_GAP_S),
                 forward.drive(FOLLOW_SPEED), reverse.drive(BEST_SPEED)):
        feeder.position = None
        for step in plan:
            if step is not None:
                feeder._send(*step)
    print(f"route {forward.length:.0f} m, {len(LEGS)} legs, turns {TURNS_FORWARD} / reverse {TURNS_REVERSE}")
    print(f"rides A-C would send {feeder.sent} fixes (about {feeder.sent // 60} min), plus D, E, N")
    for path, anchor, _ in PATCHES:
        text = open(os.path.join(REPO, path), encoding="utf-8").read()
        print(f"patch anchor in {path}: {'found' if text.count(anchor) == 1 else 'NOT FOUND'}")
    dev = Device(args.serial)
    problem = preflight(dev, args) if shutil.which("adb") else "adb not found"
    print(f"device: {problem or 'ready'}")
    print("dry run: nothing on the phone was changed")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0],
                                     formatter_class=argparse.RawDescriptionHelpFormatter,
                                     epilog="\n".join(__doc__.splitlines()[2:]))
    parser.add_argument("--serial", help="adb serial, when more than one device is connected")
    parser.add_argument("--package", default=DEFAULT_PACKAGE)
    install = parser.add_mutually_exclusive_group()
    install.add_argument("--apk", help="install this patched debug APK instead of building one")
    install.add_argument("--no-install", action="store_true", help="use the installed build as it is")
    parser.add_argument("--no-music", action="store_true", help="ride C without music from another app")
    parser.add_argument("--rides", default="ABCDEN",
                        help="the rides to run (default ABCDEN); A, the best ride, always runs")
    parser.add_argument("--restore", action="store_true",
                        help="only put the phone back after a run that lost it (cable pulled)")
    parser.add_argument("--dry-run", action="store_true",
                        help="check the route, the patch anchors and the device; change nothing")
    args = parser.parse_args()
    if args.dry_run:
        return dry_run(args)
    if args.restore:
        return restore_only(args)
    if os.path.exists(STATE_FILE):
        print(f"an earlier run did not restore the phone: run --restore first ({STATE_FILE})",
              file=sys.stderr)
        return 2

    dev = Device(args.serial)
    problem = preflight(dev, args)
    if problem:
        print(problem, file=sys.stderr)
        return 2
    if not args.serial:
        args.serial = dev.run("devices").splitlines()[1].split()[0]
        dev = Device(args.serial)

    report = Report()
    state = PhoneState.read(dev, args.package)
    data = AppData(dev, args.package)
    build = ScratchBuild(dev, args.package)
    feeder = Feeder(dev.base)
    logs = LogWatch(dev.base)
    audio = AudioWatch(dev)
    try:
        save_state(state, args.package, "")
        if not args.no_install:
            build.install(args.apk or build.build())
        data.backup()
        save_state(state, args.package, data.md5)
        data.enable_announcements()
        for permission in ("ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION", "POST_NOTIFICATIONS"):
            dev.shell(f"pm grant {args.package} android.permission.{permission}")
        dev.shell("settings put global stay_on_while_plugged_in 7")
        dev.shell("appops set 2000 android:mock_location allow")
        dev.shell("cmd location set-location-enabled true")
        for provider in ("gps", "network", "fused"):
            dev.shell(f"cmd location providers add-test-provider {provider}")
            dev.shell(f"cmd location providers set-test-provider-enabled {provider} true")
        dev.shell("cmd audio set-ringer-mode NORMAL")  # clips are silent otherwise (#81)
        feeder.start(), logs.start(), audio.start()
        run = Run(dev, args.package, report, feeder, logs, audio, App(dev, args.package, feeder),
                  music=not args.no_music)
        run.ride_a()
        for name in "BCDEN":
            if name in args.rides.upper():
                run.guarded(name)
        check_trace(report, logs)
    except (RuntimeError, LookupError, subprocess.CalledProcessError) as error:
        report.add("FAIL", "the run", str(error))
    finally:
        feeder.stopped.set()
        audio.stopped.set()
        logs.stop()
        build.remove_worktree()
        if not restore_all(dev, state, data, args.package):
            report.add("FAIL", "restore", "the phone is not fully restored: run --restore")
    print(f"{len(report.rows)} checks, {'FAILED' if report.failed else 'ok'}")
    return 1 if report.failed else 0


if __name__ == "__main__":
    sys.exit(main())
