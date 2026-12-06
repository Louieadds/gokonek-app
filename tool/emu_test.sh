#!/usr/bin/env bash
# Runs inside the CI emulator: update test, first launch, a few screenshots. Results go to shots/.
set -u
P=com.gokonek.beta
mkdir -p shots
log() { echo "$*" | tee -a shots/report.txt; }
quiet() { adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1; }
shot() { quiet; sleep 1; adb exec-out screencap -p > "shots/$1.png"; log "shot $1"; }

log "android $(adb shell getprop ro.build.version.release) sdk $(adb shell getprop ro.build.version.sdk) abi $(adb shell getprop ro.product.cpu.abi)"
out=$(adb install gokonek-beta.apk 2>&1); log "fresh install of this build: $out"
adb uninstall $P >/dev/null 2>&1
if [ -f old.apk ]; then
  adb install old.apk >/dev/null 2>&1 && log "old build installed: $(adb shell dumpsys package $P | grep -m1 versionCode | xargs)" || log "old build: install FAILED"
fi
out=$(adb install -r gokonek-beta.apk 2>&1); log "update to this build: $out"
log "now installed: $(adb shell dumpsys package $P | grep -m1 versionCode | xargs)"

for perm in CAMERA RECORD_AUDIO POST_NOTIFICATIONS READ_MEDIA_IMAGES READ_MEDIA_VIDEO ACCESS_FINE_LOCATION; do
  adb shell pm grant $P android.permission.$perm 2>/dev/null || true
done
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1 || true
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1 || true
sleep 20; quiet   # let the slow virtual phone settle first
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 3;  shot 01-splash
sleep 30; shot 02-home
quiet
size=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); W=${size%x*}; H=${size#*x}
log "screen $W x $H"
adb shell input tap $((W*9/10)) $((H*95/100)); sleep 3; shot 03-menu
adb shell input keyevent 4; sleep 1
adb shell input tap $((W/2)) $((H*95/100)); sleep 3; shot 04-create
adb shell input keyevent 4; sleep 1
adb shell input tap $((W*3/10)) $((H*95/100)); sleep 12; shot 05-reels
adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*3/10)) 200; sleep 5; shot 06-reels-next
log "app still running: $(adb shell pidof $P || echo NO)"
adb logcat -d -s flutter:* AndroidRuntime:E chromium:E 2>/dev/null | tail -60 > shots/logcat.txt || true
exit 0
