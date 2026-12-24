import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Updates the app from inside the app: no need to find the newest file in Downloads.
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

  /// Google Play's own full-screen update: one tap on Update, then Play installs it and opens the app again.
  /// The member can close it and go on using the app. Works only for an app installed from Google Play.
  static Future<void> _checkPlay(BuildContext context, bool quiet, Future<bool> Function()? canInterrupt) async {
    if (_busy) return;
    _busy = true;
    void say(String text) {
      if (!quiet && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
    try {
      final info = await InAppUpdate.checkForUpdate().timeout(const Duration(seconds: 15));
      final unfinished = info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress;
      if (info.updateAvailability != UpdateAvailability.updateAvailable && !unfinished) {
        say('GoKonek is up to date.');
        return;
      }
      if (canInterrupt != null && !await canInterrupt()) {
        say('Finish your call or upload first, then check again.');
        return;
      }
      if (info.immediateUpdateAllowed || unfinished) {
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

  static Future<void> _openPlayPage() async {
    try {
      await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.gokonek.app'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  static Future<void> _download(BuildContext context) async {
    _busy = true;
    final progress = ValueNotifier<String>('Starting download…');
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        content: ValueListenableBuilder<String>(
          valueListenable: progress,
          builder: (_, v, __) => Row(children: [const CircularProgressIndicator(), const SizedBox(width: 18), Expanded(child: Text(v))]),
        ),
      ),
    );
    var closed = false;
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
