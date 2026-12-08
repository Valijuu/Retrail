#!/usr/bin/env bash
# Runs one integration test on a connected Android phone without losing the
# debug app's data. `flutter test integration_test/...` uninstalls the debug
# app before it installs its own build (rides and settings gone) and leaves a
# test build behind whose entry point is the test: it hangs on the splash.
#
# This script: saves the debug app's database and settings, runs the test,
# installs a normal debug build, puts the data back and checks it.
#
# Usage: tool/integration_test_on_device.sh integration_test/<file>.dart [device-id]
set -euo pipefail

test_file=${1:?usage: $0 integration_test/<file>.dart [device-id]}
device=${2:-}
pkg=io.github.valijuu.retrail.debug
adb_cmd=(adb)
flutter_device=()
if [[ -n "$device" ]]; then
  adb_cmd=(adb -s "$device")
  flutter_device=(-d "$device")
fi
backup=$(mktemp -d "${TMPDIR:-/tmp}/retrail-debug-backup.XXXXXX")
chmod 700 "$backup"

restore() {
  echo "== restore: normal debug build, then the saved data"
  flutter build apk --debug >/dev/null
  if "${adb_cmd[@]}" shell pm path "$pkg" >/dev/null 2>&1; then
    "${adb_cmd[@]}" install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null
  else
    "${adb_cmd[@]}" install build/app/outputs/flutter-apk/app-debug.apk >/dev/null
  fi
  "${adb_cmd[@]}" shell am force-stop "$pkg"
  if [[ -s "$backup/data.tar" ]]; then
    "${adb_cmd[@]}" push "$backup/data.tar" /data/local/tmp/retrail-restore.tar >/dev/null
    "${adb_cmd[@]}" shell "run-as $pkg sh -c 'rm -f app_flutter/retrail.sqlite-wal app_flutter/retrail.sqlite-shm; tar xf /data/local/tmp/retrail-restore.tar'"
    "${adb_cmd[@]}" shell rm -f /data/local/tmp/retrail-restore.tar
    local want got
    want=$(tar xOf "$backup/data.tar" app_flutter/retrail.sqlite | md5sum | cut -d' ' -f1)
    got=$("${adb_cmd[@]}" exec-out run-as "$pkg" cat app_flutter/retrail.sqlite | md5sum | cut -d' ' -f1)
    if [[ "$want" == "$got" ]]; then
      echo "== data restored and checked; removing the copy"
      rm -rf "$backup"
    else
      echo "!! database differs after restore; the copy stays in $backup" >&2
      return 1
    fi
  else
    echo "== nothing was saved (no debug app before the run)"
    rm -rf "$backup"
  fi
}

if "${adb_cmd[@]}" shell pm path "$pkg" >/dev/null 2>&1; then
  echo "== save the debug app's database and settings to $backup"
  "${adb_cmd[@]}" shell am force-stop "$pkg"
  "${adb_cmd[@]}" exec-out run-as "$pkg" tar cf - app_flutter/retrail.sqlite shared_prefs >"$backup/data.tar"
  tar tf "$backup/data.tar" | grep -q '^app_flutter/retrail.sqlite$' || {
    echo "!! backup has no database, stopping before the test" >&2
    exit 1
  }
fi

trap restore EXIT
flutter test "$test_file" "${flutter_device[@]}"
