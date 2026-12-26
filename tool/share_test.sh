# On the virtual phone: long picture, two pictures and text through the Share list. Then the real app with a text share.
P=com.gokonek.beta; A=$P/com.gokonek.gokonek_app.MainActivity; M=content://media/external/images/media
python3 -c 'import PIL' 2>/dev/null || pip install -q --break-system-packages pillow || sudo apt-get install -y -q python3-pil
adb install -r -g share-demo.apk >/dev/null
python3 -c "
from PIL import Image,ImageDraw
for n,s in (('long',(1080,9000)),('one',(1080,2400))):
  i=Image.new('RGB',s,'white');d=ImageDraw.Draw(i);[d.text((40,y),'Epson printer 5,500 line %d'%y,fill='black') for y in range(0,s[1],60)];i.save(n+'.png')"
adb shell mkdir -p /sdcard/Pictures; adb push long.png /sdcard/Pictures/gklong.png; adb push one.png /sdcard/Pictures/gkone.png
adb shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null 2>&1; sleep 5
adb shell content query --uri $M --projection _id:_display_name
id() { adb shell content query --uri $M --projection _id:_display_name | grep "$1" | grep -o '_id=[0-9]*' | head -1 | cut -d= -f2; }
L=$(id gklong); O=$(id gkone); echo "ids $L $O"
for t in image/png text/plain; do echo "offered for $t: $(adb shell cmd package query-activities --brief -a android.intent.action.SEND -t $t | grep -c "$P/")"; done
adb logcat -c
adb shell am start --grant-read-uri-permission -a android.intent.action.SEND -t image/png --eu android.intent.extra.STREAM $M/$L -n $A >/dev/null; sleep 25
adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT "'Printer 5,500 Silang'" -n $A >/dev/null; sleep 6
adb shell am start --grant-read-uri-permission -a android.intent.action.SEND -t image/png --eu android.intent.extra.STREAM $M/$O -n $A >/dev/null; sleep 10
adb logcat -d | grep -o 'GKSHARE.*'
adb uninstall $P >/dev/null; adb install -r -g app.apk >/dev/null; adb logcat -c
adb shell am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT "'Printer 5,500 Silang'" -n $A >/dev/null; sleep 10; for k in 1 2 3 4 5 6 7 8 9 10 11 12; do adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml | grep -o 'content-desc="[^"]*"' | tr '\n' '|' | cut -c1-300; echo; sleep 3; done
echo "real app running after a text share: $(adb shell pidof $P || echo NO)"; adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml | grep -o 'Sign in to GoKonek first[^"]*' | head -1
adb exec-out screencap -p > real.png; adb logcat -d -s AndroidRuntime:E flutter:E | tail -15
