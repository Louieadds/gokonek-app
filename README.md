# GoKonek app

Flutter app for the whole of **gokonek.com**: feed, profiles, messages, notifications, and every module
(GoAuto, GoProperty, GoBusiness, AgarwoodHub, GoServices).

- `lib/config.dart`: site address, bottom tabs and menu links.
- `lib/main.dart`: the app shell (bottom menu, pull to refresh, back button, offline screen, camera/photo upload, location).
- Every push to `main` builds a test APK on GitHub. Download the newest one on your phone:
  **https://github.com/Louieadds/gokonek-app/releases/latest/download/gokonek-beta.apk**

The test app uses the id `com.gokonek.beta`, so it installs next to the Play Store app.
Never commit a keystore or passwords to this repository.
