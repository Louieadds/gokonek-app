import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'post.dart';
import 'profile.dart';
import 'site.dart';
import 'widgets.dart';

class NotifsPage extends StatefulWidget {
  const NotifsPage({super.key});
  @override
  State<NotifsPage> createState() => _NotifsPageState();
}

class _NotifsPageState extends State<NotifsPage> {
  late final _data = Paged('notifs', saveAs: 'notifs', onFirst: (_) => Native.counts.value = {...Native.counts.value, 'notifs': 0})..start();
  final _done = <int, String>{};

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<void> _answer(int id, bool yes) async {
    setState(() => _done[id] = '…');
    try {
      await GkApi.connect(yes ? 'friend-accept' : 'friend-decline', id);
      if (mounted) setState(() => _done[id] = yes ? 'You are now friends' : 'Request removed');
    } catch (e) {
      if (mounted) { setState(() => _done.remove(id)); Native.say(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: PagedList(
        _data,
        empty: 'No notifications yet',
        header: ListenableBuilder(
          listenable: _data,
          builder: (_, __) => Column(children: [
            for (final r in (_data.first['requests'] as List? ?? []).whereType<Map>())
              ListTile(
                leading: Avatar('${r['avatar']}', 24),
                title: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_done[r['id']] ?? 'sent you a friend request'),
                trailing: _done.containsKey(r['id']) ? null : Row(mainAxisSize: MainAxisSize.min, children: [FilledButton(onPressed: () => _answer(r['id'] as int, true), child: const Text('Accept')), IconButton(tooltip: 'Decline', icon: const Icon(Icons.close), onPressed: () => _answer(r['id'] as int, false))]),
                onTap: () => Native.push(ProfilePage(id: r['id'] as int)),
              ),
          ]),
        ),
        item: (_, x, __) => ListTile(
          tileColor: x['unread'] == true ? c.primary.withValues(alpha: .07) : null,
          leading: Avatar('${x['avatar']}', 24),
          title: Text.rich(TextSpan(children: [TextSpan(text: '${x['name']} ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${x['text']}')]), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
          subtitle: Text(ago(x['ago'])),
          onTap: () { if ('${x['url']}'.isNotEmpty) Native.open('${x['url']}'); },
        ),
      ),
    );
  }
}

/// A listing in a two-column grid (Marketplace, GoAuto, GoProperty...).
class ListingTile extends StatelessWidget {
  final Json x;
  final VoidCallback onTap;
  final Color color;
  const ListingTile(this.x, {super.key, required this.onTap, required this.color});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            Pic('${x['image']}', height: 150, parts: 2),
            if ('${x['badge']}'.isNotEmpty) Positioned(left: 8, top: 8, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)), child: Text('${x['badge']}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)))),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x['price']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Theme.of(context).brightness == Brightness.dark ? c.onSurface : color)),
              Row(children: [
                Flexible(child: Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w600))),
                if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 3), child: Icon(Icons.verified, size: 14, color: Color(0xFF1D9BF0))),
              ]),
              const SizedBox(height: 2),
              Text('${x['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}

PreferredSizeWidget _searchBar(TextEditingController t, String hint, VoidCallback go) => PreferredSize(
      preferredSize: const Size.fromHeight(58),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: TextField(
          controller: t,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => go(),
          decoration: InputDecoration(isDense: true, filled: true, hintText: hint, prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close, size: 18), onPressed: () { t.clear(); go(); }), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)),
        ),
      ),
    );

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});
  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  final _q = TextEditingController();
  int _cat = 0;
  String _sort = '';
  List<Map> _cats = [];
  late Paged _data = _make();

  Paged _make() => Paged('market',
      query: {if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_cat > 0) 'cat': '$_cat', if (_sort.isNotEmpty) 'sort': _sort},
      saveAs: _q.text.trim().isEmpty && _cat == 0 && _sort.isEmpty ? 'market' : null,
      onFirst: (j) { final l = (j['cats'] as List? ?? []).whereType<Map>().toList(); if (l.isNotEmpty) _cats = l; })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _data.dispose();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(
          title: const Text('Marketplace'),
          actions: [
            PopupMenuButton<String>(tooltip: 'Sort', icon: const Icon(Icons.sort), initialValue: _sort, onSelected: (v) { _sort = v; _again(); }, itemBuilder: (_) => const [PopupMenuItem(value: '', child: Text('Newest first')), PopupMenuItem(value: 'price-low', child: Text('Lowest price')), PopupMenuItem(value: 'price-high', child: Text('Highest price'))]),
            IconButton(tooltip: 'Open full Marketplace', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb('${AppConfig.site}/market')),
          ],
          bottom: _searchBar(_q, 'Search Marketplace', _again),
        ),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => Native.push(const SellPage()), icon: const Icon(Icons.add), label: const Text('Sell')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          columns: 2,
          empty: 'No products found',
          header: ListenableBuilder(
            listenable: _data,
            builder: (_, __) => _cats.isEmpty
                ? const SizedBox()
                : SizedBox(
                    height: 52,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                      for (final x in [const {'id': 0, 'name': 'All'}, ..._cats])
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: Text('${x['name']}'), selected: _cat == x['id'], onSelected: (_) { _cat = x['id'] as int; _again(); })),
                    ]),
                  ),
          ),
          item: (_, x, __) => ListingTile(x, color: AppConfig.brand, onTap: () => Native.push(PostPage(id: x['id'] as int))),
        ),
      );
}

/// Listings of GoAuto, GoProperty, GoBusiness, AgarwoodHub, GoServices and GoEvents.
class ModulePage extends StatefulWidget {
  final String id;
  final Module module;
  const ModulePage(this.id, this.module, {super.key});
  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> {
  final _q = TextEditingController();
  late Paged _data = _make();
  Paged _make() => Paged('module', query: {'m': widget.id, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()}, saveAs: _q.text.trim().isEmpty ? 'm_${widget.id}' : null)..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _data.dispose();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(
          title: Row(children: [Icon(widget.module.icon, color: widget.module.color), const SizedBox(width: 8), Text(widget.module.label)]),
          actions: [TextButton(onPressed: () => Native.push(SitePage(Uri.parse(widget.module.url).path, title: widget.module.label)), child: const Text('Explore'))],
          bottom: _searchBar(_q, 'Search ${widget.module.label}', _again),
        ),
        body: PagedList(_data, key: ObjectKey(_data), columns: 2, empty: 'No listings yet', item: (_, x, __) => ListingTile(x, color: widget.module.color, onTap: () => Native.open('${x['url']}'))),
      );
}
