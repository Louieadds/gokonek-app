import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What another app shared to GoKonek (the phone's Share list, Android). The Android side is tool/MainActivity.kt.txt.
class ShareIn {
  static const channel = MethodChannel('gokonek/share');

  /// Pictures (path, type), text, and how many pictures could not be taken.
  static Future<({List<Map> files, String text, int skipped})> take() async {
    final r = await channel.invokeMapMethod<String, dynamic>('take');
    return (files: (r?['files'] as List? ?? []).whereType<Map>().toList(), text: '${r?['text'] ?? ''}'.trim(), skipped: r?['skipped'] as int? ?? 0);
  }

  /// Screenshots made small enough to send. A very long one is cut into parts, so its words stay big enough to read.
  static Future<List<List<String>>> shots(List<String> paths) async {
    final o = <List<String>>[];
    for (final p in paths) {
      try {
        final l = (await channel.invokeListMethod<String>('shots', {'path': p})) ?? const [];
        if (l.isNotEmpty) o.add(l);
      } catch (_) {/* not a picture that can be opened */}
    }
    return o;
  }

  static bool isLink(String s) => RegExp(r'^(https?://|www\.)\S+$', caseSensitive: false).hasMatch(s.trim());

  /// Sell it or post it? 'sell', 'post', or null when closed.
  static Future<String?> ask(BuildContext context, {required int photos}) => showModalBottomSheet<String>(
        context: context,
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) {
          final s = Theme.of(c).colorScheme;
          Widget row(String v, IconData i, String t, String sub) => ListTile(
                minTileHeight: 72,
                leading: CircleAvatar(backgroundColor: s.primaryContainer, foregroundColor: s.onPrimaryContainer, child: Icon(i)),
                title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(sub),
                onTap: () => Navigator.pop(c, v),
              );
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('What do you want to do?', style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                row('sell', Icons.storefront_outlined, 'Sell in the Marketplace', photos > 0 ? 'Screenshots of your listings become drafts.' : 'Your text becomes drafts, one for each product.'),
                row('post', Icons.edit_outlined, 'Create a post', photos > 0 ? 'Put ${photos == 1 ? 'this picture' : 'these pictures'} on your feed.' : 'Put this text on your feed.'),
                const SizedBox(height: 12),
              ]),
            ),
          );
        },
      );
}
