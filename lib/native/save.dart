import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'api.dart';
import 'extras.dart';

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

/// One more line in the small menu of an opened picture, such as "Delete picture". [go] answers true when the picture is gone.
class PicAct {
  final IconData icon;
  final String name;
  final Future<bool> Function(BuildContext) go;
  const PicAct(this.icon, this.name, this.go);
}

/// The small menu on an opened picture: Download, and what its owner can do with it.
class PicMenu extends StatelessWidget {
  final String url;
  final List<PicAct> acts;
  final VoidCallback? onGone;
  const PicMenu(this.url, {super.key, this.acts = const [], this.onGone});

  Future<void> _go(BuildContext context, int i) async {
    if (i < 0) return savePhoto(context, url);
    try {
      if (await acts[i].go(context)) onGone?.call();
    } catch (e) {
      if (context.mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => !url.startsWith('http') && acts.isEmpty
      ? const SizedBox.shrink()
      : Material(
          color: Colors.black54,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<int>(
            tooltip: 'Picture options',
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (i) => _go(context, i),
            itemBuilder: (_) => [
              if (url.startsWith('http')) const PopupMenuItem(value: -1, child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.download_outlined), title: Text('Download'))),
              for (final (i, a) in acts.indexed) PopupMenuItem(value: i, child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(a.icon), title: Text(a.name))),
            ],
          ),
        );
}

/// "Delete" for a picture of my own list of photos ({id, src, del}).
List<PicAct> Function(String) ownPics(Paged d) => (url) {
      final x = d.items.where((x) => x['src'] == url && x['del'] == true).firstOrNull;
      return [
        if (x != null) PicAct(Icons.delete_outline, 'Delete', (c) async {
          if (!await sure(c, 'Delete this picture?', 'Delete', text: 'This cannot be undone.')) return false;
          await GkApi.deletePhoto(x['id'] as int);
          d.refresh();
          return true;
        }),
      ];
    };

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
