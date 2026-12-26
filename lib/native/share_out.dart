import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'look.dart';

/// Shares a gokonek.com link to other apps: Facebook, Messenger, WhatsApp, Viber... or any app on the phone.
Future<void> shareLink(BuildContext context, String url, {String title = ''}) => showModalBottomSheet<void>(
      context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true,
      builder: (c) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Share to', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)))),
        ShareTiles(url, title: title, done: () => Navigator.pop(c)),
        const SizedBox(height: 14),
      ]))),
    );

class ShareTiles extends StatelessWidget {
  final String url, title;
  final VoidCallback done; // closes the sheet they stand in
  const ShareTiles(this.url, {super.key, this.title = '', required this.done});

  static String _e(String s) => Uri.encodeQueryComponent(s).replaceAll('+', '%20');

  @override
  Widget build(BuildContext context) {
    final words = title.trim().isEmpty ? url : '${title.trim()}\n$url';
    final outer = Navigator.of(context, rootNavigator: true).context;
    Future<void> to(String app, String link) async {
      done();
      final ok = await Native.launch(link);
      if (!ok && outer.mounted) Native.say(outer, '$app is not on this phone. Tap Share, then More apps.');
    }
    final l = <(String, Widget, Color, VoidCallback)>[
      ('Facebook', const Text('f', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)), const Color(0xFF1877F2), () => to('Facebook', 'https://www.facebook.com/sharer/sharer.php?u=${_e(url)}')),
      ('Messenger', const Icon(Icons.bolt, color: Colors.white, size: 30), const Color(0xFF7B3FF2), () => to('Messenger', 'fb-messenger://share/?link=${_e(url)}')),
      ('WhatsApp', const Icon(Icons.call, color: Colors.white, size: 26), const Color(0xFF1FA855), () => to('WhatsApp', 'https://wa.me/?text=${_e(words)}')),
      ('Viber', const Icon(Icons.phone_in_talk, color: Colors.white, size: 26), const Color(0xFF7360F2), () => to('Viber', 'viber://forward?text=${_e(words)}')),
      ('Telegram', const Icon(Icons.send, color: Colors.white, size: 25), const Color(0xFF229ED9), () => to('Telegram', 'https://t.me/share/url?url=${_e(url)}&text=${_e(title.trim())}')),
      ('X', const Text('X', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white)), Colors.black, () => to('X', 'https://x.com/intent/post?url=${_e(url)}&text=${_e(title.trim())}')),
      ('Copy link', const Icon(Icons.link, color: Colors.white, size: 27), const Color(0xFF475569), () async { done(); await Clipboard.setData(ClipboardData(text: url)); if (outer.mounted) Native.say(outer, 'Link copied'); }),
      ('More apps', const Icon(Icons.more_horiz, color: Colors.white, size: 28), Look.blue, () async {
        done();
        if (await Native.shareText(words)) return;
        await Clipboard.setData(ClipboardData(text: words));
        if (outer.mounted) Native.say(outer, 'Link copied. Paste it in any app.');
      }),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(builder: (_, box) => Wrap(runSpacing: 6, children: [
            for (final (name, icon, color, go) in l)
              SizedBox(
                width: (box.maxWidth / 4).floorToDouble(),
                child: InkWell(borderRadius: BorderRadius.circular(14), onTap: go, child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(children: [
                  Container(width: 52, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: color == Colors.black ? Border.all(color: Colors.white24) : null), child: icon),
                  const SizedBox(height: 6),
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]))),
              ),
          ])),
    );
  }
}
