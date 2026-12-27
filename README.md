# GoKonek app

Flutter app for the whole of **gokonek.com**: feed, profiles, messages, notifications, and every module
(GoAuto, GoProperty, GoBusiness, AgarwoodHub, GoServices).

- `lib/config.dart`: site address, bottom tabs and menu links.
- `lib/main.dart`: the app shell (bottom menu, pull to refresh, back button, offline screen, camera/photo upload, location).
- Every push to `main` builds a test APK on GitHub. Download the newest one on your phone:
  **https://github.com/Louieadds/gokonek-app/releases/latest/download/gokonek-beta.apk**

The test app uses the id `com.gokonek.beta`, so it installs next to the Play Store app.
Never commit a keystore or passwords to this repository.

## Releasing: it goes by itself
Push finished work to `native-feed`. When its tests pass, `.github/workflows/auto-release.yml` puts it on `main`, builds it and sends it to
Google Play production. Nobody has to press or say anything.

- Merge `main` and `native-feed` first, so nothing of others is lost. Never force-push.
- Not finished? Use another branch, or put `[hold]` in the commit message. The next commit without `[hold]` releases everything.
- One push for a finished piece of work, not one for every small step: each release goes through Google's review again.
- Update `tool/play_release_notes.txt` (at most 500 characters).
