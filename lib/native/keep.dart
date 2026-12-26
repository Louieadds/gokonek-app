import 'package:flutter/material.dart';

import 'api.dart';
import 'lists.dart';
import 'widgets.dart';

/// Listings a member marked with the heart, and the last ones opened. Kept on this phone.
class Kept extends ChangeNotifier {
  static final hearts = Kept('hearts', 300), seen = Kept('seen', 30);
  final String key;
  final int most;
  Kept(this.key, this.most);
  List<Json> items = [];
  bool _read = false;

  Future<void> load() async {
    if (_read) return;
    _read = true;
    final j = await Saved.read(key);
    items = [for (final x in (j?['items'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
    notifyListeners();
  }

  bool has(Json x) => items.any((y) => y['url'] == x['url']);

  static Json _small(Json x) => {for (final k in const ['id', 'title', 'price', 'sub', 'image', 'badge', 'verified', 'url', 'color']) if (x[k] != null) k: x[k]};

  /// On or off for a heart; a page that was opened only moves to the front.
  Future<void> put(Json x, {bool toggle = false}) async {
    if ('${x['url'] ?? ''}'.isEmpty) return;
    await load();
    final had = has(x);
    items.removeWhere((y) => y['url'] == x['url']);
    if (!toggle || !had) items.insert(0, _small(x));
    if (items.length > most) items.length = most;
    notifyListeners();
    await Saved.write(key, {'items': items});
  }

  /// A listing the website took away also leaves Saved listings and the last ones opened.
  static Future<void> gone(String path) async {
    for (final k in [hearts, seen]) {
      await k.load();
      final n = k.items.length;
      k.items.removeWhere((y) => Uri.tryParse('${y['url']}')?.path == path);
      if (k.items.length != n) { k.changed(); await Saved.write(k.key, {'items': k.items}); }
    }
  }

  Future<void> clear() async { items = []; notifyListeners(); await Saved.write(key, {'items': items}); }
  /// Another member signed in on this phone.
  static void forget() { for (final k in [hearts, seen]) { k.items = []; k._read = false; k.changed(); } }
  void changed() => notifyListeners();
}

/// Everything marked with the heart, from all modules.
class HeartsPage extends StatefulWidget {
  final Kept list;
  final String title;
  const HeartsPage(this.list, this.title, {super.key});
  @override
  State<HeartsPage> createState() => _HeartsPageState();
}

class _HeartsPageState extends State<HeartsPage> {
  @override
  void initState() { super.initState(); widget.list.load(); }
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.list,
        builder: (context, _) => Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: Text(widget.title), actions: [if (widget.list == Kept.seen && widget.list.items.isNotEmpty) TextButton(onPressed: widget.list.clear, child: const Text('Clear'))]),
          body: widget.list.items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.favorite_border, size: 46, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 12), const Text('Tap the heart on any car, property, business or product to keep it here.', textAlign: TextAlign.center)])))
              : GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 262),
                  itemCount: widget.list.items.length,
                  itemBuilder: (_, i) { final x = widget.list.items[i]; return ListingTile(x, color: Color(x['color'] as int? ?? 0xFF2563EB), onTap: () => Native.open('${x['url']}')); },
                ),
        ),
      );
}
