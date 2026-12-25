P=com.gokonek.nativetest
adb logcat -c
echo "INSTALL: $(adb install -r n.apk 2>&1 | tail -3)"
adb logcat -d | grep -iE "PackageManager|PackageInstaller|installd|PackageParser" | grep -iE "fail|error|warn|except|gokonek" | tail -30
adb shell dumpsys package $P | grep -E "versionCode|primaryCpuAbi|signatures" | head
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 | tail -1
sleep 25
echo "PID: $(adb shell pidof $P)"
adb logcat -d | grep -E "FATAL EXCEPTION|AndroidRuntime|flutter" | tail -40
adb shell dumpsys activity activities | grep -iE "ResumedActivity" | head -3
exit 0
