import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'keep.dart';
import 'lists.dart';
import 'look.dart';
import 'property.dart';
import 'widgets.dart';

const bizBlue = Color(0xFF3F4FB8);

/// What a member asked for, the same words as the addresses of /gobusiness?type=...
class BizFilter {
  String q, type, sector, place, sort;
  double min, max;
  bool verified;
  BizFilter({this.q = '', this.type = '', this.sector = '', this.place = '', this.sort = '', this.min = 0, this.max = 0, this.verified = false});
  BizFilter copy() => BizFilter(q: q, type: type, sector: sector, place: place, sort: sort, min: min, max: max, verified: verified);

  static const types = {'business-for-sale': 'For sale', 'looking-for': 'Looking for', 'takeover': 'Takeover', 'franchise': 'Franchise', 'partnership': 'Partnership', 'distributorship': 'Dealership', 'seeking-investor': 'Investor'};
  static const sorts = {'': 'Newest first', 'price-low': 'Lowest amount', 'price-high': 'Highest amount', 'views-high': 'Most viewed', 'roi-high': 'Highest yearly ROI', 'payback-low': 'Fastest payback', 'profit-high': 'Highest profit'};

  /// Null: the address asks for something only the website knows (a legal structure, a range of ROI...).
  static BizFilter? of(Uri u) {
    final f = BizFilter();
    for (final e in u.queryParameters.entries) {
      final v = e.value.trim();
      if (v.isEmpty || const {'page', 'layout', 'notify_id'}.contains(e.key)) continue;
      switch (e.key) {
        case 'q': f.q = v;
        case 'type': if (!types.containsKey(v)) return null; f.type = v;
        case 'sector': f.sector = v;
        case 'location': f.place = v;
        case 'price_min': f.min = double.tryParse(v.replaceAll(',', '')) ?? 0;
        case 'price_max': f.max = double.tryParse(v.replaceAll(',', '')) ?? 0;
        case 'verified': f.verified = v != '0';
        case 'sort': f.sort = sorts.containsKey(v) ? v : '';
        default: return null;
      }
    }
    return f;
  }

  Map<String, String> query() => {
        'm': 'gobusiness', 'v': '2',
        if (q.isNotEmpty) 'q': q, if (type.isNotEmpty) 'type': type, if (sector.isNotEmpty) 'sector': sector, if (place.isNotEmpty) 'location': place,
        if (min > 0) 'price_min': PropFilter.num2(min), if (max > 0) 'price_max': PropFilter.num2(max),
        if (verified) 'verified': '1', if (sort.isNotEmpty) 'sort': sort,
      };

  /// How many things of the filter sheet are on. The kind has its own row of buttons.
  int get count => (sector.isNotEmpty ? 1 : 0) + (place.isNotEmpty ? 1 : 0) + (min > 0 || max > 0 ? 1 : 0) + (verified ? 1 : 0);
  bool get any => count > 0 || q.isNotEmpty || type.isNotEmpty || sort.isNotEmpty;
}

/// GoBusiness: its first page, and the results of a search or a filter. The kind is changed in place, with one tap.
class BusinessPage extends StatefulWidget {
  final BizFilter? filter;
  const BusinessPage({super.key, this.filter});
  @override
  State<BusinessPage> createState() => _BusinessPageState();
}

class _BusinessPageState extends State<BusinessPage> {
  static Json _choices = {}; // kinds, places, amounts: the same for every page of GoBusiness
  static final _rows = ValueNotifier<bool>(false); // List instead of Grid
  static const _base = '${AppConfig.site}/gobusiness';
  late BizFilter f = widget.filter?.copy() ?? BizFilter();
  late final _q = TextEditingController(text: f.q);
  late Paged _data = _make();

  Paged _make() => Paged('module',
      query: f.query(),
      saveAs: f.any ? null : 'm_gobusiness2',
      onFirst: (j) { if (j['choices'] is Map && mounted) setState(() => _choices = Map<String, dynamic>.from(j['choices'] as Map)); })
    ..start();

  @override
  void dispose() {
    _data.dispose();
    _q.dispose();
    super.dispose();
  }

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _search() { FocusScope.of(context).unfocus(); f.q = _q.text.trim(); _again(); }

  void _kind(String v) { if (f.type == v) return; f.type = v; f.sector = ''; f.sort = ''; _again(); }

  Future<void> _filter() async {
    if (_choices.isEmpty) {
      Json got = {};
      try { final j = await GkApi.get('module', {'m': 'gobusiness', 'v': '2'}); if (j['choices'] is Map) got = Map<String, dynamic>.from(j['choices'] as Map); } catch (_) {/* said below */}
      if (!mounted) return;
      if (got.isEmpty) { Native.say(context, 'No connection. Please try again.'); return; }
      _choices = got;
    }
    f.q = _q.text.trim();
    final r = await showModalBottomSheet<BizFilter>(context: context, isScrollControlled: true, useRootNavigator: true, useSafeArea: true, showDragHandle: true, builder: (_) => BizFilterSheet(f, _choices));
    if (r == null || !mounted) return;
    f = r;
    _again();
  }

  List<(String, String)> get _kinds {
    final l = [for (final x in (_choices['type'] as List? ?? [])) if (x is Map) ('${x['v']}', '${x['name']} (${x['n']})')];
    return l.isEmpty ? [for (final e in BizFilter.types.entries) (e.key, e.value)] : [...l, if (f.type.isNotEmpty && !l.any((x) => x.$1 == f.type)) (f.type, BizFilter.types[f.type] ?? f.type)];
  }

  List<(String, VoidCallback)> get _chips => [
        if (f.place.isNotEmpty) (f.place, () { f.place = ''; _again(); }),
        if (f.sector.isNotEmpty) (f.sector, () { f.sector = ''; _again(); }),
        if (f.min > 0 || f.max > 0) (f.max <= 0 ? '${shortPeso(f.min)} and up' : f.min <= 0 ? 'Up to ${shortPeso(f.max)}' : '${shortPeso(f.min)} to ${shortPeso(f.max)}', () { f.min = f.max = 0; _again(); }),
        if (f.verified) ('Verified sellers', () { f.verified = false; _again(); }),
      ];

  Widget _bar(Paged d) {
    final c = Theme.of(context).colorScheme, total = d.first['total'], can = {for (final x in (_choices['sort'] as List? ?? [])) if (x is Map) '${x['v']}'};
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 0),
      child: Row(children: [
        Expanded(child: Text(total is int ? '${group3(total)} ${total == 1 ? 'opportunity' : 'opportunities'}' : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
        PopupMenuButton<String>(
          tooltip: 'Sort',
          initialValue: f.sort,
          onSelected: (v) { f.sort = v; _again(); },
          itemBuilder: (_) => [for (final e in BizFilter.sorts.entries) if (e.key.isEmpty || e.key == f.sort || can.isEmpty || can.contains(e.key)) PopupMenuItem(value: e.key, child: Text(e.value))],
          child: Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.swap_vert, size: 22, color: f.sort.isEmpty ? c.onSurfaceVariant : c.primary)),
        ),
        for (final (l, name, icon) in const [(false, 'Grid', Icons.grid_view), (true, 'List', Icons.view_list)])
          IconButton(tooltip: name, isSelected: _rows.value == l, icon: Icon(icon, size: 22, color: _rows.value == l ? c.primary : c.onSurfaceVariant), onPressed: () => _rows.value = l),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data, chips = _chips, home = widget.filter == null;
    final (title, text, post, to, _) = about('gobusiness');
    final box = SearchBox(hint: 'Search GoBusiness', search: _q, go: _search, color: bizBlue, inside: [
      IconButton(
        tooltip: f.count > 0 ? 'Filter, ${f.count} on' : 'Filter',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 38, height: 44),
        icon: Icon(Icons.tune, size: 22, color: f.count > 0 ? propOn : const Color(0xFF5A6684)),
        onPressed: _filter,
      ),
    ]);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.storefront, color: Look.on(context, bizBlue)), const SizedBox(width: 8), const Flexible(child: Text('GoBusiness', maxLines: 1, overflow: TextOverflow.ellipsis))]),
        actions: [
          IconButton(tooltip: 'Saved listings', icon: const Icon(Icons.favorite_border), onPressed: () => Native.push(HeartsPage(Kept.hearts, 'Saved listings'))),
          IconButton(tooltip: 'My dashboard', icon: const Icon(Icons.dashboard_outlined), onPressed: () => Native.open('$_base/overview')),
          PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => Native.open('$_base$v'), itemBuilder: (_) => const [
            PopupMenuItem(value: '/mine', child: Text('My listings')), PopupMenuItem(value: '/deals', child: Text('Offers and messages')), PopupMenuItem(value: '/profile', child: Text('Seller profile')),
          ]),
        ],
      ),
      floatingActionButton: home ? FloatingActionButton.extended(backgroundColor: bizBlue, foregroundColor: Colors.white, onPressed: () => Native.open('$_base$to'), icon: const Icon(Icons.add), label: Text(post)) : null,
      body: ValueListenableBuilder(
        valueListenable: _rows,
        builder: (_, rows, __) => PagedList(
          d,
          key: ObjectKey(d),
          columns: rows ? 1 : 2,
          empty: f.any ? 'Nothing matches this. Take away one of the filters.' : 'No listings yet',
          header: ListenableBuilder(listenable: d, builder: (_, __) => Column(children: [
            if (home) Hero2(id: 'gobusiness', title: title, text: text, color: bizBlue, below: [const SizedBox(height: 14), box])
            else Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 4), child: box),
            Pills([('All', f.type.isEmpty, () => _kind('')), for (final (v, l) in _kinds) (l, f.type == v, () => _kind(v))]),
            if (home && !f.any) Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 6), child: Row(children: [
              for (final (l, i, p) in const [('Value my\nbusiness', Icons.calculate_outlined, '/value'), ('Directory\n', Icons.groups_outlined, '/directory'), ('Resources\n', Icons.menu_book_outlined, '/resources'), ('GoPERA\nforum', Icons.forum_outlined, '/gopera')])
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Material(
                  color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias,
                  child: InkWell(onTap: () => Native.open('$_base$p'), child: Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 8), child: Column(children: [
                    Icon(i, color: Look.on(context, bizBlue)),
                    const SizedBox(height: 6),
                    Text(l, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
                  ]))),
                ))),
            ])),
            if (chips.isNotEmpty) SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              for (final (l, off) in chips) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Center(child: InputChip(label: Text(l), deleteButtonTooltipMessage: 'Remove', onDeleted: off))),
            ])),
            _bar(d),
          ])),
          item: (_, x, __) {
            void open() => Native.open('${x['url']}');
            return rows ? PropRow(x, color: bizBlue, onTap: open) : ListingTile(x, color: bizBlue, onTap: open);
          },
        ),
      ),
    );
  }
}

/// Kind, place, amount, business type. Nothing changes before Show.
class BizFilterSheet extends StatefulWidget {
  final BizFilter filter;
  final Json choices;
  const BizFilterSheet(this.filter, this.choices, {super.key});
  @override
  State<BizFilterSheet> createState() => _BizFilterSheetState();
}

class _BizFilterSheetState extends State<BizFilterSheet> {
  late BizFilter f = widget.filter.copy();
  int _round = 0; // Clear all draws the boxes again

  Widget _h(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)));

  Widget _one(String name, String now, String none, List<(String, String)> l, ValueChanged<String> set) => DropdownButtonFormField<String>(
        key: ValueKey('$name$_round'), initialValue: now, isExpanded: true,
        decoration: InputDecoration(labelText: name, border: const OutlineInputBorder(), isDense: true),
        items: [DropdownMenuItem(value: '', child: Text(none)), for (final (v, n) in [...l, if (now.isNotEmpty && !l.any((x) => x.$1 == now)) (now, now)]) DropdownMenuItem(value: v, child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => setState(() => set(v ?? '')),
      );

  Widget _price(String name, double now, ValueChanged<double> set) {
    final l = {for (final x in (widget.choices['price'] as List? ?? [])) if (x is num) x.toDouble(), if (now > 0) now}.toList()..sort();
    return Expanded(child: _one(name, now > 0 ? PropFilter.num2(now) : '', 'Any', [for (final x in l) (PropFilter.num2(x), '₱${group3(x.round())}')], (v) => set(double.tryParse(v) ?? 0)));
  }

  void _show() {
    // the lower amount first, whichever way they were chosen
    if (f.min > 0 && f.max > 0 && f.min > f.max) { final x = f.min; f.min = f.max; f.max = x; }
    Navigator.of(context).pop(f);
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filter opportunities', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          _h('Kind'),
          Wrap(spacing: 8, children: [for (final e in BizFilter.types.entries) ChoiceChip(label: Text(e.value), selected: f.type == e.key, onSelected: (y) => setState(() { f.type = y ? e.key : ''; f.sector = ''; f.sort = ''; _round++; }))]),
          _h('Where'),
          _one('Place', f.place, 'Anywhere', [for (final x in (widget.choices['place'] as List? ?? [])) ('$x', '$x')], (v) => f.place = v),
          _h('Amount'),
          Row(children: [_price('From', f.min, (v) => f.min = v), const SizedBox(width: 10), _price('Up to', f.max, (v) => f.max = v)]),
          _h('What the business does'),
          _one('Business type', f.sector, 'All', [for (final x in (widget.choices['sector'] as List? ?? [])) if (x is Map) ('${x['v']}', '${x['name']}')], (v) => f.sector = v),
          const SizedBox(height: 8),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Verified sellers only'), value: f.verified, onChanged: (v) => setState(() => f.verified = v)),
        ]))),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 12), child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => setState(() { f = BizFilter(q: f.q); _round++; }), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)), child: const Text('Clear all'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: _show, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: bizBlue, foregroundColor: Colors.white), child: const Text('Show'))),
        ]))),
      ]);
}
