"""Run after `flutter create`: sets the app id, name, permissions and minimum Android version.

Usage: python3 tool/patch_android.py <applicationId> "<App label>"
"""
import pathlib, re, sys

app_id = sys.argv[1] if len(sys.argv) > 1 else 'com.gokonek.apptest'
label = sys.argv[2] if len(sys.argv) > 2 else 'GoKonek Test'
play = len(sys.argv) > 3 and sys.argv[3] == 'play'  # Play Store build: upload-key signing, target Android 16, no self-update permission
root = pathlib.Path(__file__).resolve().parent.parent / 'android' / 'app'

# build.gradle(.kts): applicationId and minSdk
for name in ('build.gradle.kts', 'build.gradle'):
    f = root / name
    if not f.exists():
        continue
    s = f.read_text()
    s = re.sub(r'applicationId\s*=?\s*"[^"]+"', f'applicationId = "{app_id}"' if name.endswith('kts') else f'applicationId "{app_id}"', s)
    s = re.sub(r'minSdk(?:Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 23' if name.endswith('kts') else 'minSdkVersion 23', s)
    # ota_update (in-app updates) needs Java library desugaring
    if 'CoreLibraryDesugaring' not in s and 'coreLibraryDesugaring' not in s:
        if name.endswith('kts'):
            s = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', s, count=1)
            s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        else:
            s = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        coreLibraryDesugaringEnabled true', s, count=1)
            s += '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n'
    # Smaller download: leave out 32-bit libraries and the Agora extras the app does not use, and compress the rest.
    if 'useLegacyPackaging' not in s:
        drop = ([] if play or app_id.endswith('.nativetest') else ['lib/armeabi-v7a/**', 'lib/x86/**']) + ['**/libagora_%s_extension.so' % n for n in (
            'lip_sync', 'clear_vision', 'spatial_audio', 'segmentation', 'face_capture', 'face_detection',
            'content_inspect', 'video_av1_encoder', 'screen_capture', 'video_quality_analyzer', 'audio_beauty')]
        if name.endswith('kts'):
            items = ', '.join('"%s"' % d for d in drop)
            s += '\nandroid {\n    packaging {\n        jniLibs {\n            useLegacyPackaging = true\n            excludes += setOf(%s)\n        }\n    }\n}\n' % items
        else:
            items = ', '.join("'%s'" % d for d in drop)
            s += '\nandroid {\n    packaging {\n        jniLibs {\n            useLegacyPackaging = true\n            excludes += [%s]\n        }\n    }\n}\n' % items
    # Keep the ringing-screen plugin's classes in release builds.
    if 'proguard-rules.pro' not in s:
        (root / 'proguard-rules.pro').write_text('-keep class com.hiennv.flutter_callkit_incoming.** { *; }\n-keep class androidx.core.content.FileProvider { *; }\n')
        if name.endswith('kts'):
            s += '\nandroid {\n    buildTypes {\n        getByName("release") {\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")\n        }\n    }\n}\n'
        else:
            s += "\nandroid {\n    buildTypes {\n        release {\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'\n        }\n    }\n}\n"
    if play and name.endswith('kts'):
        s = re.sub(r'targetSdk\s*=\s*[^\n]+', 'targetSdk = 36', s)
        s += '''
android {
    signingConfigs {
        create("upload") {
            storeFile = file(System.getenv("UPLOAD_KEYSTORE") ?: "missing.p12")
            storePassword = System.getenv("UPLOAD_KEY_PASSWORD")
            keyAlias = "upload"
            keyPassword = System.getenv("UPLOAD_KEY_PASSWORD")
            storeType = "JKS"
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("upload")
        }
    }
}
'''
    f.write_text(s)
    print('patched', f)

# AndroidManifest.xml: permissions, label, links the app may open
m = root / 'src' / 'main' / 'AndroidManifest.xml'
s = m.read_text()
perms = ['android.permission.INTERNET', 'android.permission.ACCESS_NETWORK_STATE', 'android.permission.ACCESS_FINE_LOCATION',
         'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.CAMERA', 'android.permission.RECORD_AUDIO',
         'android.permission.MODIFY_AUDIO_SETTINGS', 'android.permission.READ_MEDIA_IMAGES', 'android.permission.READ_MEDIA_VIDEO', 'android.permission.POST_NOTIFICATIONS', 'android.permission.REQUEST_INSTALL_PACKAGES', 'android.permission.FOREGROUND_SERVICE', 'android.permission.FOREGROUND_SERVICE_MICROPHONE', 'android.permission.FOREGROUND_SERVICE_CAMERA', 'android.permission.WAKE_LOCK', 'android.permission.BLUETOOTH_CONNECT', 'android.permission.READ_PHONE_STATE']
if play:
    perms = [p for p in perms if p != 'android.permission.REQUEST_INSTALL_PACKAGES']
add = ''.join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in s)
if 'WRITE_EXTERNAL_STORAGE' not in s:  # saving a picture on Android 9 and older; newer phones need no permission
    add += '    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"/>\n'
s = s.replace('<application', add + '    <application', 1) if add else s
if 'requestLegacyExternalStorage' not in s:
    s = s.replace('<application', '<application android:requestLegacyExternalStorage="true"', 1)
s = re.sub(r'android:label="[^"]*"', f'android:label="{label}"', s, count=1)
if 'usesCleartextTraffic' not in s:
    s = s.replace('<application', '<application android:usesCleartextTraffic="false"', 1)
queries = '''
    <queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="http"/></intent>
        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>
        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="sms"/></intent>
        <intent><action android:name="android.media.action.IMAGE_CAPTURE"/></intent>
        <intent><action android:name="android.intent.action.GET_CONTENT"/><data android:mimeType="*/*"/></intent>
        <intent><action android:name="android.intent.action.PROCESS_TEXT"/><data android:mimeType="text/plain"/></intent>
    </queries>
'''
if '<queries>' in s:
    s = re.sub(r'\s*<queries>.*?</queries>\s*', queries, s, flags=re.S)
else:
    s = s.replace('</manifest>', queries + '</manifest>')
# deep link back from social sign-in: gokonekapp://login
link = '''
            <intent-filter android:autoVerify="false">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="gokonekapp" android:host="login"/>
            </intent-filter>
            <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>
'''
if 'gokonekapp' not in s:
    i = s.find('</activity>')
    s = s[:i] + link + '        ' + s[i:]
# the phone's Share list: pictures from the gallery or another app, and text
share = '''
            <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <action android:name="android.intent.action.SEND_MULTIPLE"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="image/*"/>
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="text/plain"/>
            </intent-filter>
'''
if 'android.intent.action.SEND_MULTIPLE' not in s:
    i = s.find('</activity>')
    s = s[:i] + share + '        ' + s[i:]
activity = next((root / 'src' / 'main').rglob('MainActivity.kt'))
package = re.search(r'^package .+$', activity.read_text(), re.M).group(0)
activity.write_text(package + '\n\n' + (pathlib.Path(__file__).resolve().parent / 'MainActivity.kt.txt').read_text())
print('patched', activity)
s = re.sub(r'android:launchMode="[^"]*"', 'android:launchMode="singleTask"', s, count=1)
# push notifications: brand colour and a channel name for Firebase messages
if 'default_notification_color' not in s:
    meta = ('        <meta-data android:name="com.google.firebase.messaging.default_notification_color" android:resource="@color/gk_brand"/>\n')
    i = s.rfind('</application>')
    s = s[:i] + meta + '    ' + s[i:]
# calls keep running in the background: a foreground service while a call is connected
if 'flutter_foreground_task' not in s:
    svc = '        <service android:name="com.pravera.flutter_foreground_task.service.ForegroundService" android:foregroundServiceType="microphone|camera" android:exported="false"/>\n'
    i = s.rfind('</application>')
    s = s[:i] + svc + '    ' + s[i:]
# in-app updates (ota_update): a file provider so Android's installer can open the downloaded update
if 'ota_update_provider' not in s:
    prov = ('        <provider android:name="sk.fourq.otaupdate.OtaUpdateFileProvider" android:authorities="${applicationId}.ota_update_provider" '
            'android:exported="false" android:grantUriPermissions="true">\n'
            '            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/filepaths"/>\n'
            '        </provider>\n')
    i = s.rfind('</application>')
    s = s[:i] + prov + '    ' + s[i:]
xml = root / 'src' / 'main' / 'res' / 'xml'
xml.mkdir(parents=True, exist_ok=True)
(xml / 'filepaths.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<paths><external-path name="external_download" path="Download"/><files-path name="files" path="."/><cache-path name="cache" path="."/><external-files-path name="external_files" path="."/></paths>\n')
values = root / 'src' / 'main' / 'res' / 'values'
values.mkdir(parents=True, exist_ok=True)
(values / 'gk_colors.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources><color name="gk_brand">#8E1230</color></resources>\n')
light = play or app_id.endswith('.nativetest')
if light and 'xmlns:tools' not in s:
    s = s.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)
if light:
    # no screen sharing (Agora adds it by default; we never use it) and no permission that only the phone's own store may have
    for p in ('android.permission.INSTALL_PACKAGES', 'android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION'):
        if f'{p}" tools:node="remove"' not in s:
            s = s.replace('<application', f'    <uses-permission android:name="{p}" tools:node="remove"/>\n    <application', 1)
    if 'LocalScreenSharingService" tools:node="remove"' not in s:
        i = s.rfind('</application>')
        s = s[:i] + '        <service android:name="io.agora.rtc2.extensions.MediaProjectionMgr$LocalScreenSharingService" tools:node="remove"/>\n    ' + s[i:]
if play:
    # a plugin may still ask for it: take it out of the merged manifest (Play only allows it for real app stores/installers)
    if 'xmlns:tools' not in s:
        s = s.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)
    if 'REQUEST_INSTALL_PACKAGES" tools:node="remove"' not in s:
        s = s.replace('<application', '    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" tools:node="remove"/>\n    <application', 1)
m.write_text(s)
print('patched', m)

# Release lint crashes on some plugins (a lint bug, not our code): skip the lint step for every module.
for name in ('build.gradle.kts', 'build.gradle'):
    f = root.parent / name
    if f.exists() and 'lintVital' not in f.read_text():
        f.write_text(f.read_text() + '\nsubprojects {\n    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }\n}\n')
        print('patched', f)

# The ticket scanner keeps its reader inside the app (about 2 MB): with the one from Google Play services the first scan
# has to wait for a download, which is no good at the door of an event.
