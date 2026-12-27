import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

/// Puts a picture into the phone's gallery (album GoKonek).
Future<void> savePhoto(BuildContext context, String url) async {
  if (GkApi.sample != null) return Native.say(context, 'Saved to your gallery');
  Native.say(context, 'Saving…');
  File? f;
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    final kind = '${r.headers['content-type']}'.split(';').first.trim();
    const ext = {'image/jpeg': 'jpg', 'image/png': 'png', 'image/gif': 'gif', 'image/webp': 'webp'};
    if (r.statusCode != 200 || r.bodyBytes.isEmpty) throw const GkError('The picture could not be saved. Open the chat again, then try.');
    if (kIsWeb) return;
    f = File('${Directory.systemTemp.path}/GoKonek-${DateTime.now().millisecondsSinceEpoch}.${ext[kind] ?? 'jpg'}');
    await f.writeAsBytes(r.bodyBytes);
    await Native.keepPhoto(f.path);
    if (context.mounted) Native.say(context, 'Saved to your gallery');
  } catch (e) {
    if (context.mounted) Native.say(context, e is GkError ? e : 'The picture could not be saved. Please allow photos for GoKonek, then try again.');
  } finally {
    try { await f?.delete(); } catch (_) {/* the phone clears it later */}
  }
}

/// Something that shows only when it is held for a while (2 seconds for pictures).
class Hold extends StatelessWidget {
  final Duration wait;
  final VoidCallback? on;
  final Widget child;
  const Hold({super.key, this.wait = const Duration(seconds: 2), required this.on, required this.child});
  @override
  Widget build(BuildContext context) => RawGestureDetector(
        key: ValueKey(wait.inMilliseconds),
        behavior: HitTestBehavior.deferToChild,
        gestures: {if (on != null) LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(() => LongPressGestureRecognizer(duration: wait), (r) => r.onLongPress = on)},
        child: child,
      );
}

/// "Download picture", in a small sheet from below.
Future<void> askSave(BuildContext context, String url) async {
  if (!url.startsWith('http')) return;
  HapticFeedback.mediumImpact();
  final ok = await showModalBottomSheet<bool>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: ListTile(leading: const Icon(Icons.download_outlined), title: const Text('Download picture'), onTap: () => Navigator.pop(c, true)))));
  if (ok == true && context.mounted) await savePhoto(context, url);
}

/// A picture with nothing on top of it: hold it for 2 seconds and "Download picture" shows.
class HoldSave extends StatelessWidget {
  final String url;
  final Widget child;
  const HoldSave(this.url, {super.key, required this.child});
  @override
  Widget build(BuildContext context) => Hold(on: url.startsWith('http') ? () => askSave(context, url) : null, child: child);
}

/// "Heading to Ana's location": asks, then opens the way there in Google Maps.
Future<void> headTo(BuildContext context, String who, num lat, num lng) async {
  final go = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
        icon: const Icon(Icons.near_me),
        title: Text(who.isEmpty ? 'Heading to this location' : 'Heading to $who’s location', textAlign: TextAlign.center),
        content: const Text('Google Maps will show the way from where you are.'),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Continue'))],
      ));
  if (go == true) Native.outside('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
}
