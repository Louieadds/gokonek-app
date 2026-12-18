"""Run after `flutter create --platforms ios .`: sets the iPhone app id, name, permissions and settings.

Usage: python3 tool/patch_ios.py <bundleId> "<App name>"
"""
import pathlib, plistlib, re, sys

bundle = sys.argv[1] if len(sys.argv) > 1 else 'com.gokonek.app'
name = sys.argv[2] if len(sys.argv) > 2 else 'GoKonek'
ios = pathlib.Path(__file__).resolve().parent.parent / 'ios'

# Info.plist: name, the reasons iPhone shows when asking for camera/mic/photos/location, the sign-in link, background modes
plist = ios / 'Runner' / 'Info.plist'
with plist.open('rb') as f:
    p = plistlib.load(f)
p['CFBundleDisplayName'] = name
p['CFBundleName'] = name
p['NSCameraUsageDescription'] = 'GoKonek uses the camera so you can take photos and videos for posts, stories, listings and video calls.'
p['NSMicrophoneUsageDescription'] = 'GoKonek uses the microphone for voice and video calls, live videos and voice messages.'
p['NSPhotoLibraryUsageDescription'] = 'GoKonek opens your photos so you can add them to posts, stories, listings and messages.'
p['NSPhotoLibraryAddUsageDescription'] = 'GoKonek saves photos and videos you download to your Photos.'
p['NSLocationWhenInUseUsageDescription'] = 'GoKonek uses your location to show nearby listings and places, only when you choose to share it.'
p['ITSAppUsesNonExemptEncryption'] = False
p['UIBackgroundModes'] = ['audio', 'voip', 'remote-notification', 'fetch']
p['BGTaskSchedulerPermittedIdentifiers'] = ['com.pravera.flutter_foreground_task.refresh']
p['CFBundleURLTypes'] = [{'CFBundleURLName': bundle, 'CFBundleURLSchemes': ['gokonekapp']}]
p['LSApplicationQueriesSchemes'] = ['https', 'http', 'tel', 'mailto', 'sms', 'fb', 'fb-messenger', 'whatsapp', 'viber', 'gcash']
p['UIViewControllerBasedStatusBarAppearance'] = True
p['UIStatusBarStyle'] = 'UIStatusBarStyleDefault'
p['FlutterDeepLinkingEnabled'] = False  # app_links handles gokonekapp:// itself
with plist.open('wb') as f:
    plistlib.dump(p, f)

# Xcode project: bundle id and minimum iOS version
proj = ios / 'Runner.xcodeproj' / 'project.pbxproj'
s = proj.read_text()
s = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]*RunnerTests;', 'PRODUCT_BUNDLE_IDENTIFIER = %s.RunnerTests;' % bundle, s)
s = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = (?![^;]*RunnerTests)[^;]+;', 'PRODUCT_BUNDLE_IDENTIFIER = %s;' % bundle, s)
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 13.0;', s)
proj.write_text(s)

# Podfile: iOS 13, and tell permission_handler which permissions the app uses (without this iPhone always says "denied")
podfile = ios / 'Podfile'
if not podfile.exists():  # newer Flutter writes the Podfile on first build; write the standard one now
    podfile.write_text("""platform :ios, '13.0'
ENV['COCOAPODS_DISABLE_STATS'] = 'true'

project 'Runner', {
  'Debug' => :debug,
  'Profile' => :release,
  'Release' => :release,
}

def flutter_root
  generated_xcode_build_settings_path = File.expand_path(File.join('..', 'Flutter', 'Generated.xcconfig'), __FILE__)
  unless File.exist?(generated_xcode_build_settings_path)
    raise "#{generated_xcode_build_settings_path} must exist. Run flutter pub get first"
  end
  File.foreach(generated_xcode_build_settings_path) do |line|
    matches = line.match(/FLUTTER_ROOT\\=(.*)/)
    return matches[1].strip if matches
  end
  raise "FLUTTER_ROOT not found in #{generated_xcode_build_settings_path}"
end

require File.expand_path(File.join('packages', 'flutter_tools', 'bin', 'podhelper'), flutter_root)

flutter_ios_podfile_setup

target 'Runner' do
  use_frameworks!
  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
  target 'RunnerTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
  end
end
""")
s = podfile.read_text()
s = re.sub(r"^#?\s*platform :ios, '[0-9.]+'", "platform :ios, '13.0'", s, flags=re.M)
perms = """
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0'
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)',
        'PERMISSION_CAMERA=1',
        'PERMISSION_MICROPHONE=1',
        'PERMISSION_PHOTOS=1',
        'PERMISSION_LOCATION_WHENINUSE=1',
        'PERMISSION_NOTIFICATIONS=1',
      ]
    end"""
if 'PERMISSION_CAMERA' not in s:
    s = s.replace('flutter_additional_ios_build_settings(target)', 'flutter_additional_ios_build_settings(target)' + perms, 1)
podfile.write_text(s)
print('iOS project set to', bundle, name)
