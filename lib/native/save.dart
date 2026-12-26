import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
