import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Updates the app from inside the app: no need to find the newest file in Downloads.
/// From Google Play the update downloads in the background: minimise the app or browse elsewhere, it goes on.
/// The newest build is the latest GitHub release "test-N"; this app's build number is N.
class Updater {
  static const _latest = 'https://api.github.com/repos/Louieadds/gokonek-app/releases/latest';
  static const _apk = 'https://github.com/Louieadds/gokonek-app/releases/latest/download/gokonek-beta.apk';
  static bool _busy = false;

  /// [quiet]: on start-up, say nothing when already up to date.
  /// Built with --dart-define=PLAY_STORE=true: updates come from Google Play only (Play policy), never from GitHub.
  static const bool playStore = bool.fromEnvironment('PLAY_STORE');

  /// [canInterrupt]: asked again right before the update screen opens, so it never covers a call or cuts an upload.
  static Future<void> check(BuildContext context, {bool quiet = true, Future<bool> Function()? canInterrupt}) async {
    if (!Platform.isAndroid) return; // iPhone updates come from the App Store / TestFlight only
    if (playStore) {
      await _checkPlay(context, quiet, canInterrupt);
      return;
    }
    if (_busy) return;
    try {
      final info = await PackageInfo.fromPlatform();
      final mine = int.tryParse(info.buildNumber) ?? 0;
      final r = await http.get(Uri.parse(_latest), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) throw Exception('no answer');
      final tag = (jsonDecode(r.body)['tag_name'] ?? '').toString();
      final newest = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (!context.mounted) return;
      if (newest <= mine) {
        if (!quiet) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('GoKonek is up to date (version $mine).')));
        return;
      }
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('New update available'),
          content: Text('Version $newest is ready (you have $mine). It downloads inside the app, then Android asks you to tap Update.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Later')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Update now')),
          ],
        ),
      );
      if (go == true && context.mounted) await _download(context);
    } catch (_) {
      if (!quiet && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not check for updates. Try again later.')));
      }
    }
  }

  // The update from Google Play: Play itself downloads it, so it goes on while the app is minimised, closed or another app is open.
  static bool _ready = false, _loading = false, _installing = false, _away = false;
  static DateTime? _refused;
  static StreamSubscription<InstallStatus>? _sub;
  static BuildContext? _context;
  static Future<bool> Function()? _canInterrupt;

  /// True when closing the app loses nothing: Home is open and nothing is being written, sent or called.
  static Future<bool> Function() idle = () async => false;

  static void _say(String text, {SnackBarAction? action, int seconds = 4}) {
    final c = _context;
    if (c == null || !c.mounted) return;
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action, duration: Duration(seconds: seconds)));
  }

  static Future<void> _checkPlay(BuildContext context, bool quiet, Future<bool> Function()? canInterrupt) async {
    _context = context;
    _canInterrupt = canInterrupt;
    if (_ready) return _offer();
    if (_loading && !quiet) _say('The update is downloading. You can keep using your phone.');
    if (_busy) return;
    _busy = true;
    void say(String text) { if (!quiet) _say(text); }
    try {
      final info = await InAppUpdate.checkForUpdate().timeout(const Duration(seconds: 15));
      // started earlier, maybe before the app was closed
      if (info.installStatus == InstallStatus.downloaded) { _done(); return; }
      if (info.installStatus == InstallStatus.pending || info.installStatus == InstallStatus.downloading) {
        _loading = true;
        if (!quiet) _say('The update is downloading. You can keep using your phone.');
        _look();
        return;
      }
      _loading = false;
      final unfinished = info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress;
      if (info.updateAvailability != UpdateAvailability.updateAvailable && !unfinished) {
        say('GoKonek is up to date.');
        return;
      }
      if (quiet && _refused != null && DateTime.now().difference(_refused!) < const Duration(hours: 12)) return;
      if (canInterrupt != null && !await canInterrupt()) {
        say('Finish your call or upload first, then check again.');
        return;
      }
      if (info.flexibleUpdateAllowed) {
        _start();
      } else if (info.immediateUpdateAllowed || unfinished) {
        final r = await InAppUpdate.performImmediateUpdate();
        if (r == AppUpdateResult.inAppUpdateFailed) say('The update could not finish. Try again.');
      } else if (!quiet) {
        await _openPlayPage();
      }
    } catch (_) {
      // no Google Play on this phone, or the app was not installed from it
      if (!quiet) await _openPlayPage();
    } finally {
      _busy = false;
    }
  }

  /// Google Play asks once ("Update" or "No thanks"), then downloads by itself.
  static void _start() {
    _sub ??= InAppUpdate.installUpdateListener.listen((s) {
      if (s == InstallStatus.downloaded) { _done(); return; }
      if ((s == InstallStatus.pending || s == InstallStatus.downloading) && !_loading) {
        _loading = true;
        _say('Updating in the background. You can keep using your phone.');
      }
      if (s == InstallStatus.failed || s == InstallStatus.canceled) _loading = false;
    }, onError: (_) {});
    InAppUpdate.startFlexibleUpdate().then((r) {
      if (r == AppUpdateResult.success) { _done(); return; }
      _loading = false;
      if (r == AppUpdateResult.userDeniedUpdate) _refused = DateTime.now();
      if (r == AppUpdateResult.inAppUpdateFailed) _say('The update could not finish. It will try again later.');
    }).catchError((_) { _loading = false; });
  }

  /// A download that an earlier run of the app started is only seen by asking.
  static void _look() => Timer(const Duration(seconds: 20), () { if (_loading && !_ready && _context?.mounted == true) _checkPlay(_context!, true, _canInterrupt); });

  static void _done() {
    if (_ready) return;
    _ready = true;
    _loading = false;
    if (_away) { _installAway(); } else { _offer(); }
  }

  static void _offer() => _say('The update is ready.', seconds: 12, action: SnackBarAction(label: 'Restart', onPressed: () async {
        if (_canInterrupt != null && !await _canInterrupt!()) return _say('Finish your call or upload first. The update waits.');
        _install();
      }));

  static void _install() {
    if (_installing) return;
    _installing = true;
    // Play closes the app, installs and opens it again (nothing opens when the app is in the background); there is no answer to wait for
    InAppUpdate.completeFlexibleUpdate().catchError((_) { _installing = false; });
    Timer(const Duration(minutes: 1), () => _installing = false);
  }

  /// The app went to the background: a downloaded update installs then, unseen, when nothing is lost by it.
  static void left() { _away = true; if (_ready) _installAway(); }

  static void back() {
    _away = false;
    if (_ready) { _offer(); } else if (_loading && _context?.mounted == true) { _checkPlay(_context!, true, _canInterrupt); }
  }

  static Future<void> _installAway() async {
    await Future<void>.delayed(const Duration(seconds: 3)); // not for a quick look at another app
    if (_away && await idle() && _away) _install();
  }

  @visibleForTesting
  static Future<void> testPlay(BuildContext c) => _checkPlay(c, true, null);

  static Future<void> _openPlayPage() async {
    try {
      await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.gokonek.app'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  static Future<void> _download(BuildContext context) async {
    _busy = true;
    final progress = ValueNotifier<String>('Starting download…');
    var closed = false;
    // hidden or not, the download goes on
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        content: ValueListenableBuilder<String>(
          valueListenable: progress,
          builder: (_, v, __) => Row(children: [const CircularProgressIndicator(), const SizedBox(width: 18), Expanded(child: Text(v))]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Hide'))],
      ),
    ).then((_) => closed = true);
    void close() { if (!closed && context.mounted) { closed = true; Navigator.of(context, rootNavigator: true).pop(); } }
    try {
      OtaUpdate().execute(_apk, destinationFilename: 'gokonek-update.apk').listen((e) {
        switch (e.status) {
          case OtaStatus.DOWNLOADING:
            progress.value = 'Downloading… ${e.value ?? 0}%';
            break;
          case OtaStatus.INSTALLING:
            close();
            _busy = false;
            break;
          default:
            close();
            _busy = false;
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(e.status == OtaStatus.PERMISSION_NOT_GRANTED_ERROR
                    ? 'Allow GoKonek to install apps (Android asks once), then tap Update again.'
                    : 'The update could not finish. Try again.'),
              ));
            }
        }
      }, onError: (_) { close(); _busy = false; });
    } catch (_) {
      close();
      _busy = false;
    }
  }
}
