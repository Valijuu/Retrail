#!/usr/bin/env bash
# Takes Play Store screenshots on an Android emulator (Retrail_Store_2x:
# 1480 x 3322 px, 576 dpi, started with -gpu host; docs/play-store.md), driven
# by integration_test/store_screenshots_test.dart like the iOS shots
# (tool/ios_screenshots.sh): the test prints "RETRAIL_SHOT <name>", this script
# takes the shot with adb screencap and answers with an ack file in the app's
# documents (app_flutter/shot_ack).
#
#   tool/android_screenshots.sh <lang: en|de> <theme: light|dark> <out_dir> [emulator-id]
#
# Expects build/demo_rides/retrail_<lang>.sqlite, built with
# RETRAIL_DEMO_FOLLOWS=1 (the best-time motive needs followed rides).
# Writes <out_dir>/<lang>_<theme>_<name>.png.
#
# Emulator only: flutter test uninstalls the debug app before it installs the
# test build, so the debug app's data is gone. On a phone use
# tool/integration_test_on_device.sh instead.
set -euo pipefail

LANG_CODE="${1:?language en|de}"
THEME="${2:?theme light|dark}"
OUT_DIR="${3:?output directory}"
DEVICE="${4:-emulator-5554}"
case "${LANG_CODE}" in en|de) ;; *) echo "language must be en or de" >&2; exit 1 ;; esac
case "${THEME}" in light|dark) ;; *) echo "theme must be light or dark" >&2; exit 1 ;; esac
case "${DEVICE}" in
  emulator-*) ;;
  *) echo "only on an emulator, the test wipes the debug app: ${DEVICE}" >&2; exit 1 ;;
esac

PKG="io.github.valijuu.retrail.debug"
WIDTH=1480
HEIGHT=3322
DEMO_DB="build/demo_rides/retrail_${LANG_CODE}.sqlite"
ADB=(adb -s "${DEVICE}")
test -f "${DEMO_DB}" || { echo "missing ${DEMO_DB}: build the demo database first" >&2; exit 1; }

# Clean status bar as on the iOS shots: 9:41, full battery and wifi, no
# notification icons (System UI demo mode).
"${ADB[@]}" shell settings put global sysui_demo_allowed 1
demo() { "${ADB[@]}" shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
status_bar() {
  demo enter
  demo clock -e hhmm 0941
  demo battery -e level 100 -e plugged false
  demo network -e wifi show -e level 4 -e mobile hide
  demo notifications -e visible false
}
status_bar

# The Play set: everything in light; dark only for the ride (light/dark motive).
if [ "${THEME}" = light ]; then
  SHOTS="04_best_time,05_follow,06_countdown,07_track,09_map,10_map_route,11_stats,12_lift,13_gpx"
else
  SHOTS="07_track"
fi
# RETRAIL_SHOTS=12_lift,13_gpx retakes only those motives.
SHOTS="${RETRAIL_SHOTS:-${SHOTS}}"

mkdir -p "${OUT_DIR}"
# adb shell joins its arguments into one remote command line: pass the whole
# script as one quoted string, or everything after `sh -c` runs outside run-as.
run_as() { "${ADB[@]}" shell "run-as ${PKG} sh -c '$1'"; }
installed() { "${ADB[@]}" shell pm path "${PKG}" >/dev/null 2>&1; }
ack() { run_as "mkdir -p app_flutter/shot_ack && touch app_flutter/shot_ack/$1"; }
shot() { # <name>: screenshot of whatever is on screen now, size checked
  local file="${OUT_DIR}/${LANG_CODE}_${THEME}_$1.png"
  status_bar # the demo mode drops out when the test build reinstalls the app
  sleep 1
  "${ADB[@]}" exec-out screencap -p >"${file}"
  python3 "$(dirname "$0")/clean_android_border.py" "${file}" || return 1
  python3 - "${file}" "${WIDTH}" "${HEIGHT}" <<'PY'
import struct, sys
with open(sys.argv[1], "rb") as f:
    head = f.read(24)
w, h = struct.unpack(">II", head[16:24])
if (w, h) != (int(sys.argv[2]), int(sys.argv[3])):
    sys.exit(f"{sys.argv[1]} is {w}x{h}, expected {sys.argv[2]}x{sys.argv[3]}")
PY
}

# The loop must answer fast (the test waits for each ack); everything in it
# reads from /dev/null so nothing eats the test output the loop reads.
FAILED=""
TAKEN=","
TEST_STATUS=1
while IFS= read -r line; do
  printf '%s\n' "${line}"
  case "${line}" in
    *RETRAIL_SETUP*)
      # The test build is installed now: give it the demo rides.
      if installed </dev/null; then
        "${ADB[@]}" push "${DEMO_DB}" /data/local/tmp/store_demo.sqlite >/dev/null </dev/null
        run_as "rm -rf app_flutter/shot_ack; mkdir -p app_flutter; cp /data/local/tmp/store_demo.sqlite app_flutter/store_demo.sqlite" </dev/null \
          || FAILED="${FAILED} setup(copy)"
        "${ADB[@]}" shell rm -f /data/local/tmp/store_demo.sqlite </dev/null
        ack setup </dev/null || FAILED="${FAILED} setup(ack)"
      else
        FAILED="${FAILED} setup"
      fi
      ;;
    *"RETRAIL_SHOT "*)
      name="$(sed -E 's/.*RETRAIL_SHOT ([A-Za-z0-9_]+).*/\1/' <<<"${line}")"
      case "${TAKEN}" in *",${name},"*) continue ;; esac # a repeated log line
      TAKEN="${TAKEN}${name},"
      if installed </dev/null; then
        shot "${name}" </dev/null || FAILED="${FAILED} ${name}(size)"
        ack "${name}" </dev/null || FAILED="${FAILED} ${name}(ack)"
      else
        FAILED="${FAILED} ${name}(app gone)"
      fi
      ;;
    *RETRAIL_NO_ACK*) FAILED="${FAILED} ${line##*RETRAIL_NO_ACK }(no ack, shot may be late)" ;;
    RETRAIL_EXIT*) TEST_STATUS="${line#RETRAIL_EXIT }" ;;
  esac
done < <(
  flutter test integration_test/store_screenshots_test.dart -d "${DEVICE}" \
    --reporter expanded \
    --dart-define=RETRAIL_SHOT_LANG="${LANG_CODE}" \
    --dart-define=RETRAIL_SHOT_THEME="${THEME}" \
    --dart-define=RETRAIL_SHOTS="${SHOTS}" 2>&1
  echo "RETRAIL_EXIT $?"
)

demo exit
for name in ${SHOTS//,/ }; do
  [ -f "${OUT_DIR}/${LANG_CODE}_${THEME}_${name}.png" ] || FAILED="${FAILED} ${name}(missing)"
  # A file from an earlier run does not count: the test must have asked for this shot now.
  case "${TAKEN}" in *",${name},"*) ;; *) FAILED="${FAILED} ${name}(not taken in this run)" ;; esac
done
[ "${TEST_STATUS}" = 0 ] || echo "warning: the screenshot test exited with ${TEST_STATUS}" >&2
if [ -n "${FAILED}" ]; then
  echo "${LANG_CODE} ${THEME}: failed shots:${FAILED}" >&2
  exit 1
fi
