#!/bin/zsh
# Screenshots of the Android app with sample data, in light and dark, on the Pixel.
# Usage: tools/snap-android.sh [page ...]   Pages: summary steps heartrate heartrate-day sleep sleep-day workouts watch settings connect
# LANGS="en fr" picks the languages, SHOTS the folder (default /tmp/ApexWatch-android).
# Installs the test copy (.test), which draws over the lock screen, and removes it at the end (KEEP=1 leaves it).
# A page name ending in + is also shot after a scroll.
set -euo pipefail
ROOT="${0:A:h:h}"
export JAVA_HOME=/opt/homebrew/opt/openjdk@21 PATH=/opt/homebrew/opt/openjdk@21/bin:$PATH
export ANDROID_SERIAL=${ANDROID_SERIAL:-$(adb devices -l | awk '/model:Pixel/ {print $1; exit}')}
[[ -n "$ANDROID_SERIAL" ]] || { echo "Connect the Pixel and unlock it."; exit 1; }
PKG=io.github.matguitarist.apexwatch.test
SHOTS=${SHOTS:-/tmp/ApexWatch-android}
if (( $# )); then PAGES=($@); else PAGES=(summary+ steps heartrate heartrate-day sleep sleep-day workouts watch+ settings+ connect); fi
(cd "$ROOT/android" && ./gradlew -q :app:assembleDebug -PtestCopy 2>&1 | grep -v "SDK XML" || true)
adb install -r "$ROOT/android/app/build/outputs/apk/debug/app-debug.apk" >/dev/null
mkdir -p "$SHOTS"
NIGHT_WAS=$(adb shell cmd uimode night | awk '{print $3}')
restore() {
  adb shell cmd uimode night "$NIGHT_WAS" >/dev/null
  if [[ -z "${KEEP:-}" ]]; then adb uninstall $PKG >/dev/null; else adb shell am force-stop $PKG; fi
}
trap restore EXIT
shoot() {
  # Never the lock screen or another app: the page must be the one in front.
  if adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|ResumedActivity' | grep -q "$PKG"; then
    adb exec-out screencap -p > "$1"; echo "$1"
  else
    echo "SKIP $1"
  fi
}
for lang in ${=LANGS:-en fr}; do
  adb shell cmd locale set-app-locales $PKG --user 0 --locales $lang >/dev/null
  for night in no yes; do
    adb shell cmd uimode night $night >/dev/null
    theme=$([[ $night == yes ]] && echo dark || echo light)
    for name in $PAGES; do
      page=${name%+}
      adb shell am start -W -n $PKG/io.github.matguitarist.apexwatch.MainActivity --activity-clear-task --es page $page >/dev/null
      sleep 1.5
      shoot "$SHOTS/$page-$theme-$lang.png"
      if [[ $name == *+ ]]; then
        adb shell input swipe 500 1800 500 500 300; sleep 1
        shoot "$SHOTS/$page-more-$theme-$lang.png"
      fi
    done
  done
done
