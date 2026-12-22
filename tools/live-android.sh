#!/bin/zsh
# Checks the Android app against the real watch: installs the test copy on the Pixel, connects, syncs, sends one
# test alert, and prints what happened. The watch erases what it uploads, so the test copy's records are
# always copied to ~/Library/Developer/ApexWatch/live-<time>/ before it is removed. KEEP=1 leaves the copy.
set -euo pipefail
ROOT="${0:A:h:h}"
export JAVA_HOME=/opt/homebrew/opt/openjdk@21 PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH
export ANDROID_SERIAL=${ANDROID_SERIAL:-$(adb devices -l | awk '/model:Pixel/ {print $1; exit}')}
[[ -n "$ANDROID_SERIAL" ]] || { echo "Connect the Pixel."; exit 1; }
PKG=io.github.matguitarist.apexwatch.test
(cd "$ROOT/android" && ./gradlew -q :app:assembleDebug -PtestCopy 2>&1 | grep -v "SDK XML" || true)
adb install -r "$ROOT/android/app/build/outputs/apk/debug/app-debug.apk" >/dev/null
for p in BLUETOOTH_SCAN BLUETOOTH_CONNECT POST_NOTIFICATIONS; do adb shell pm grant --user 0 $PKG android.permission.$p; done
adb logcat -c
adb shell am start -W -n $PKG/io.github.matguitarist.apexwatch.MainActivity --activity-clear-task --es page live --es alert yes >/dev/null
sleep ${SECONDS_TO_WAIT:-60}
adb exec-out screencap -p > /tmp/ApexWatch-android-live.png
adb logcat -d -s WatchLink Watch WatchService AndroidRuntime BluetoothGatt | tail -60
adb shell am force-stop $PKG
OUT=~/Library/Developer/ApexWatch/live-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
for f in $(adb shell run-as $PKG ls files | tr -d '\r'); do adb exec-out run-as $PKG cat "files/$f" > "$OUT/$f"; done
echo "records kept in $OUT:"; ls -l "$OUT"
[[ -n "${KEEP:-}" ]] || adb uninstall $PKG >/dev/null
