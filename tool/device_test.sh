#!/usr/bin/env bash
# On the virtual phone: first the device demo, then the real app signed out (its native sign-in page, a wrong account, sign-up questions).
set -u
mkdir -p shots
D=com.gokonek.nativetest
log() { echo "$*" | tee -a shots/report.txt; }
shot() { adb exec-out screencap -p > "shots/$1.png"; }
grants() { for p in CAMERA RECORD_AUDIO POST_NOTIFICATIONS READ_MEDIA_IMAGES READ_MEDIA_VIDEO ACCESS_FINE_LOCATION; do adb shell pm grant $D android.permission.$p 2>/dev/null || true; done; }
sleep 15
adb shell settings put global hide_error_dialogs 1
adb shell settings put secure show_ime_with_hard_keyboard 0
log "android $(adb shell getprop ro.build.version.release)"

adb install -r demo.apk >/dev/null 2>&1 && log "demo installed"; grants
adb logcat -c
adb shell monkey -p $D -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in $(seq 1 16); do sleep 7; shot "demo-$(printf %02d $i)"; adb logcat -d | grep -q 'GKDEMO done' && break; done
adb logcat -d | grep -o 'GKDEMO .*' | tee -a shots/report.txt
adb logcat -d | grep -E 'FATAL|E AndroidRuntime' | head -20 | tee -a shots/report.txt
adb uninstall $D >/dev/null 2>&1

adb install -r app.apk >/dev/null 2>&1 && log "app installed"; grants
adb logcat -c
adb shell monkey -p $D -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
dump() { adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml > u.xml; python3 - <<'P'
import re
s=open('u.xml',encoding='utf8',errors='ignore').read()
w=[a or b for a,b in re.findall(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"',s)]
print(' | '.join(x.replace('&#10;',' ') for x in w if x)[-700:])
P
}
at() { python3 - "$1" "${2:-0}" <<'P'
import re,sys
s=open('u.xml',encoding='utf8',errors='ignore').read(); l=[]
for n in re.findall(r'<node[^>]*>',s):
    if sys.argv[1]=='EDIT': ok='android.widget.EditText' in n
    else: ok=('content-desc="%s"'%sys.argv[1] in n) or ('text="%s"'%sys.argv[1] in n)
    if ok:
        b=list(map(int,re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n).groups())); l.append(((b[0]+b[2])//2,(b[1]+b[3])//2))
i=int(sys.argv[2])  # -1 is the last one: the native page comes after the website behind it
if len(l)>=abs(i) and l: print(*l[i])
P
}
tap() { local p; p=$(at "$@"); if [ -n "$p" ]; then adb shell input tap $p; sleep 2; else log "not found: $*"; fi; }
adb shell am force-stop com.google.android.apps.nexuslauncher
for i in $(seq 1 16); do sleep 7; dump > seen.txt; if grep -q "isn't responding" seen.txt; then tap 'Close app'; continue; fi; grep -q 'Welcome to GoKonek' seen.txt && break; done
sleep 3; shot app-1-signin; log "first screen: $(cat seen.txt)"
tap EDIT -2; adb shell input text gkdemo_nobody_$RANDOM; sleep 2; dump >/dev/null
tap EDIT -1; adb shell input text wrong-demo; sleep 2; dump >/dev/null
tap 'Sign in'; sleep 8; shot app-2-wrong; log "wrong account: $(dump)"
adb shell input swipe 500 1700 500 700 300; sleep 1; dump >/dev/null
tap 'Create an account'; sleep 8; shot app-3-signup; log "sign up: $(dump)"
adb shell input keyevent 4; sleep 2; shot app-4-back; log "after Back: $(dump)"
adb logcat -d | grep -E 'FATAL|E AndroidRuntime' | head -20 | tee -a shots/report.txt
log "app still running: $(adb shell pidof $D || echo NO)"
exit 0
