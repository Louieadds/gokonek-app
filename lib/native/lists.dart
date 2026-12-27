import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'keep.dart';
import 'look.dart';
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
  bool _new = false;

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
      backgroundColor: c.surface,
      appBar: AppBar(title: const Text('Notifications')),
      body: PagedList(
        _data,
        empty: 'No notifications yet',
        header: ListenableBuilder(
          listenable: _data,
          builder: (_, __) => Column(children: [
            Pills([('All', !_new, () => setState(() => _new = false)), ('Unread', _new, () => setState(() => _new = true))]),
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
        item: (_, x, __) => _new && x['unread'] != true ? const SizedBox() : ListTile(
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

/// A listing in a two-column grid (Marketplace, GoAuto, GoProperty...), with a heart to keep it.
class ListingTile extends StatefulWidget {
  final Json x;
  final VoidCallback onTap;
  final Color color;
  const ListingTile(this.x, {super.key, required this.onTap, required this.color});
  @override
  State<ListingTile> createState() => _ListingTileState();
}

class _ListingTileState extends State<ListingTile> {
  @override
  void initState() { super.initState(); Kept.hearts.load(); }

  Json get _item => {...widget.x, 'color': widget.color.toARGB32()};

  @override
  Widget build(BuildContext context) {
    final x = widget.x, c = Theme.of(context).colorScheme, badge = '${x['badge'] ?? ''}';
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () { Kept.seen.put(_item); widget.onTap(); },
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              Pic('${x['image']}', height: 150, parts: 2),
              if (badge.isNotEmpty) Positioned(left: 8, top: 8, right: 48, child: Align(alignment: Alignment.centerLeft, child: Badge2(badge, widget.color))),
              Positioned(
                right: 2, top: 2,
                child: Heart(_item),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['price']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Look.priceOn(context))),
                Row(children: [
                  Flexible(child: Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w600))),
                  if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 3), child: Icon(Icons.verified, size: 14, color: Color(0xFF1D9BF0))),
                ]),
                const SizedBox(height: 2),
                Text('${x['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Keeps a listing on this phone, or takes it away.
class Heart extends StatelessWidget {
  final Json x;
  final bool plain;
  const Heart(this.x, {super.key, this.plain = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Kept.hearts,
        builder: (_, __) {
          final on = Kept.hearts.has(x), icon = Icon(on ? Icons.favorite : Icons.favorite_border, size: plain ? 20 : 18, color: on ? const Color(0xFFDC2626) : plain ? Theme.of(context).colorScheme.onSurfaceVariant : Look.ink);
          return IconButton(tooltip: on ? 'Remove from saved' : 'Save', padding: plain ? EdgeInsets.zero : null, onPressed: () => Kept.hearts.put(x, toggle: true), icon: plain ? icon : Container(width: 32, height: 32, decoration: const BoxDecoration(color: Color(0xE6FFFFFF), shape: BoxShape.circle), child: icon));
        },
      );
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});
  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  final _q = TextEditingController();
  int _cat = 0;
  String _sort = '', _st = '', _min = '', _max = '';
  List<Map> _cats = [];
  late Paged _data = _make();

  Paged _make() => Paged('market',
      query: {if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_cat > 0) 'cat': '$_cat', if (_sort.isNotEmpty) 'sort': _sort, if (_st.isNotEmpty) 'st': _st, if (_min.isNotEmpty) 'min': _min, if (_max.isNotEmpty) 'max': _max},
      saveAs: _q.text.trim().isEmpty && _cat == 0 && _sort.isEmpty && _filters == 0 ? 'market' : null,
      onFirst: (j) { final l = (j['cats'] as List? ?? []).whereType<Map>().toList(); if (l.isNotEmpty) _cats = l; })
    ..start();

  int get _filters => [_st, _min, _max].where((s) => s.isNotEmpty).length;

  Future<void> _filter() async {
    final a = TextEditingController(text: _min), b = TextEditingController(text: _max);
    var st = _st, sort = _sort;
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) => SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Filter products', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lowest price', prefixText: '₱ '))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: b, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Highest price', prefixText: '₱ '))),
        ]),
        const SizedBox(height: 14),
        const Text('Condition', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, children: [for (final (v, l) in const [('', 'Any'), ('new', 'New'), ('old', 'Used')]) ChoiceChip(label: Text(l), selected: st == v, onSelected: (_) => set(() => st = v))]),
        const SizedBox(height: 10),
        const Text('Sort by', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, children: [for (final (v, l) in const [('', 'Newest'), ('price-low', 'Lowest price'), ('price-high', 'Highest price')]) ChoiceChip(label: Text(l), selected: sort == v, onSelected: (_) => set(() => sort = v))]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () { a.clear(); b.clear(); set(() { st = ''; sort = ''; }); }, child: const Text('Clear'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Show'))),
        ]),
      ])),
    ))));
    if (ok != true || !mounted) return;
    String n(TextEditingController t) => t.text.replaceAll(RegExp(r'[^0-9.]'), '');
    _min = n(a); _max = n(b); _st = st; _sort = sort;
    _again();
  }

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
        appBar: AppBar(title: const Text('Marketplace'), actions: [
          IconButton(tooltip: 'Saved listings', icon: const Icon(Icons.favorite_border), onPressed: () => Native.push(HeartsPage(Kept.hearts, 'Saved listings'))),
          PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => Native.open('${AppConfig.site}$v'), itemBuilder: (_) => const [PopupMenuItem(value: '/market?mine=1', child: Text('Seller Dashboard')), PopupMenuItem(value: '/market?many=1', child: Text('Import Many')), PopupMenuItem(value: '/my/products', child: Text('My products'))]),
        ]),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => Native.push(const SellPage()), icon: const Icon(Icons.add), label: const Text('Sell')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          columns: 2,
          empty: 'No products found',
          header: ListenableBuilder(
            listenable: _data,
            builder: (_, __) => Column(children: [
              Hero2(id: 'market', title: 'Marketplace', text: 'Discover new products', color: const Color(0xFF0369A1), hint: 'Search for products', search: _q, go: _again),
              Pills([
                (_filters + (_sort.isEmpty ? 0 : 1) > 0 ? 'Filters (${_filters + (_sort.isEmpty ? 0 : 1)})' : 'Filters', _filters > 0 || _sort.isNotEmpty, _filter),
                for (final x in [const {'id': 0, 'name': 'All'}, ..._cats]) ('${x['name']}', _cat == x['id'], () { _cat = x['id'] as int; _again(); }),
              ]),
            ]),
          ),
          item: (_, x, __) => ListingTile(x, color: AppConfig.brand, onTap: () => Native.push(PostPage(id: x['id'] as int))),
        ),
      );
}

/// What each module says at the top, where its Post button goes, and its sections, the same as on the website.
const _about = <String, (String, String, String, String, List<(String, String)>)>{
  'goauto': ('Find your next vehicle in the Philippines', 'Cars, motorcycles, trucks, electric vehicles and parts, from owners and dealers near you.', 'Post a listing', '/post', [('Looking For', '/looking-for'), ('Pasalo', '/browse?type=Pasalo'), ('Repossessed', '/browse?type=Repossessed'), ('Sedan', '/browse?vt=sedan'), ('SUV', '/browse?vt=suv-crossover'), ('MPV / Van', '/browse?vt=mpv-van'), ('Pickup', '/browse?vt=pickup'), ('Motorcycles', '/motorcycles'), ('Trucks', '/browse?vt=truck'), ('Parts', '/parts'), ('Dealers', '/dealers'), ('Reviews', '/reviews'), ('Blog', '/blog'), ('Talk', '/talk'), ('My vehicles', '/dashboard')]),
  'goproperty': ('Find your next property in the Philippines', 'Buy, rent, lease, bid or swap. Every listing is checked before it goes live.', 'Post a listing', '/post', [('For Sale', '/search?obj%5B0%5D=for-sale'), ('For Rent', '/search?obj%5B0%5D=for-rent'), ('Pre-Selling', '/search?obj%5B0%5D=pre-selling'), ('Foreclosed', '/search?obj%5B0%5D=foreclosed-property'), ('Pasalo', '/search?obj%5B0%5D=assume-balance-pasalo'), ('Residential', '/search?cat%5B0%5D=residential'), ('Land and Lots', '/search?cat%5B0%5D=land-and-lots'), ('Commercial', '/search?cat%5B0%5D=commercial'), ('Farm', '/search?cat%5B0%5D=agricultural-and-farm'), ('GoPropTalk', '/talk'), ('My properties', '/dashboard')]),
  'gobusiness': ('Buy, sell or invest in a business', 'Businesses for sale, partners, franchises and investors.', 'Post a listing', '/mine?create=1', [('For sale', '?type=business-for-sale'), ('Looking for', '?type=looking-for'), ('Takeover', '?type=takeover'), ('Franchise', '?type=franchise'), ('Partnership', '?type=partnership'), ('Dealership', '?type=distributorship'), ('Investors', '?type=seeking-investor'), ('GoPERA', '/gopera'), ('Directory', '/directory'), ('Resources', '/resources'), ('Value my business', '/value'), ('My listings', '/mine'), ('Offers', '/deals'), ('Saved', '/saved')]),
  'agarwood': ('AgarwoodHub', 'Buy, sell and discover all about agarwood.', 'Post', '/create', [('For Sale', '/market?type=for_sale'), ('Looking For', '/market?type=looking_for'), ('Wood chips', '/market?q=wood+chips'), ('Oud oil', '/market?q=oud+oil'), ('Seedlings', '/market?q=seedlings'), ('Plantations', '/stores?role=plantation'), ('Nurseries', '/stores?role=nursery'), ('Distilleries', '/stores?role=distillery'), ('All sellers', '/stores'), ('Farm Showcases', '/plantations'), ('Forum', '/forum'), ('Offers', '/offers'), ('My Hub', '/settings?tab=listings')]),
  'goservices': ('Who can fix it, clean it or carry it near you?', 'Find a provider in your area, or post what you need and let them send you quotes.', 'Offer a service', '/offer', [('Post a request', '/post-request'), ('Service requests', '/requests'), ('Aircon', '/category/aircon-refrigeration'), ('Cleaning', '/category/home-cleaning-household-help'), ('Car repair', '/category/automotive-services'), ('Pet care', '/category/pet-services'), ('Plumbing', '/category/plumbing-water-services'), ('Lipat-bahay', '/category/moving-delivery'), ('Laptop repair', '/category/computer-technology'), ('Parties', '/category/events-creative-services'), ('My GoServices', '/dashboard')]),
};

(String, String, String, String, List<(String, String)>) about(String id) => _about[id]!;

/// Listings of GoAuto, GoBusiness, AgarwoodHub, GoServices and GoEvents.
class ModulePage extends StatefulWidget {
  final String id;
  final Module module;
  const ModulePage(this.id, this.module, {super.key});
  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> {
  final _q = TextEditingController();
  String get _base => '${AppConfig.site}/${widget.id}';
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
          title: Row(mainAxisSize: MainAxisSize.min, children: [Icon(widget.module.icon, color: Look.on(context, widget.module.color)), const SizedBox(width: 8), Flexible(child: Text(widget.module.label, maxLines: 1, overflow: TextOverflow.ellipsis))]),
          actions: [IconButton(tooltip: 'Saved listings', icon: const Icon(Icons.favorite_border), onPressed: () => Native.push(HeartsPage(Kept.hearts, 'Saved listings'))), IconButton(tooltip: 'All of ${widget.module.label}', icon: const Icon(Icons.dashboard_outlined), onPressed: () => Native.push(SitePage(Uri.parse(widget.module.url).path, title: widget.module.label)))],
        ),
        floatingActionButton: _about[widget.id] == null ? null : FloatingActionButton.extended(backgroundColor: widget.module.color, onPressed: () => Native.open('$_base${_about[widget.id]!.$4}'), icon: const Icon(Icons.add), label: Text(_about[widget.id]!.$3)),
        body: PagedList(_data, key: ObjectKey(_data), columns: 2, empty: 'No listings yet', header: Column(children: [
          Hero2(id: widget.id, title: _about[widget.id]?.$1 ?? widget.module.label, text: _about[widget.id]?.$2 ?? '', color: widget.module.color, hint: 'Search ${widget.module.label}', search: _q, go: _again),
          Pills([for (final (l, p) in _about[widget.id]?.$5 ?? const <(String, String)>[]) (l, false, () => Native.open('$_base$p'))]),
        ]), item: (_, x, __) => ListingTile(x, color: widget.module.color, onTap: () => Native.open('${x['url']}'))),
      );
}
