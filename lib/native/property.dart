import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'keep.dart';
import 'lists.dart';
import 'look.dart';
import 'pick_map.dart';
import 'place.dart';
import 'site.dart';
import 'widgets.dart';

const propGreen = Color(0xFF0E7A43);
/// The two small icons in the white search box when something is chosen.
const propOn = Color(0xFF15803D);

/// A place the nearest listings are counted from.
class Place {
  final double lat, lng;
  final String label;
  const Place(this.lat, this.lng, this.label);
  String get short => label.split(',').first.trim();
  @override
  bool operator ==(Object other) => other is Place && other.lat == lat && other.lng == lng && other.label == label;
  @override
  int get hashCode => Object.hash(lat, lng, label);

  /// The website and the app remember the same place: the cookie gp_loc.
  static final now = ValueNotifier<Place?>(null);
  static Place? fromCookie(String raw) {
    try {
      final j = jsonDecode(Uri.decodeComponent(raw));
      if (j is! Map) return null;
      final lat = double.tryParse('${j['lat']}'), lng = double.tryParse('${j['lng']}');
      return lat == null || lng == null ? null : Place(lat, lng, '${j['label'] ?? 'My location'}');
    } catch (_) {
      return null;
    }
  }

  String get cookie => Uri.encodeComponent(jsonEncode({'lat': lat, 'lng': lng, 'label': label, 'km': 0, 'city_id': 0, 'nearest': true}));
  static Future<void> load() async {
    try { now.value = fromCookie(await GkApi.cookie('gp_loc')); } catch (_) {/* no place then */}
  }

  static Future<void> keep(Place? p) async {
    now.value = p;
    try { await GkApi.setCookie('gp_loc', p?.cookie ?? ''); } catch (_) {/* this visit only */}
  }
}

/// What a member asked for, the same words as the addresses of /goproperty/search.
class PropFilter {
  String q, province, city, sort;
  List<String> obj, cat;
  double min, max;
  int beds, baths, km;
  bool verified;
  PropFilter({this.q = '', this.province = '', this.city = '', this.sort = '', List<String>? obj, List<String>? cat, this.min = 0, this.max = 0, this.beds = 0, this.baths = 0, this.km = 0, this.verified = false}) : obj = obj ?? [], cat = cat ?? [];
  PropFilter copy() => PropFilter(q: q, province: province, city: city, sort: sort, obj: [...obj], cat: [...cat], min: min, max: max, beds: beds, baths: baths, km: km, verified: verified);

  static const _drop = {'page', 'view', 'nearest', 'pcity', 'src', 'near', 'lat', 'lng', 'place', 'gps', 'notify_id'};
  static const sorts = {'': 'Best match', 'newest': 'Newest first', 'price_low': 'Lowest price', 'price_high': 'Highest price', 'popular': 'Most viewed'};

  /// Null: the address asks for something only the website knows (one seller, a floor size, a part of the map...).
  static PropFilter? of(Uri u) {
    final f = PropFilter();
    double n(String v) => double.tryParse(v.replaceAll(',', '')) ?? 0;
    for (final e in u.queryParametersAll.entries) {
      final k = e.key.replaceFirst(RegExp(r'\[\d*\]$'), ''), l = [for (final v in e.value) if (v.trim().isNotEmpty) v.trim()];
      if (l.isEmpty || _drop.contains(k)) continue;
      final v = l.last;
      switch (k) {
        case 'q': f.q = v;
        case 'obj': f.obj.addAll(l);
        case 'cat': f.cat.addAll(l);
        case 'pmin': f.min = n(v);
        case 'pmax': f.max = n(v);
        case 'beds': f.beds = n(v).toInt();
        case 'baths': f.baths = n(v).toInt();
        case 'province': f.province = v;
        case 'city': f.city = v;
        case 'km': f.km = n(v).toInt();
        case 'verified': f.verified = v != '0';
        case 'sort': f.sort = sorts.containsKey(v) ? v : '';
        default: return null;
      }
    }
    return f;
  }

  static Place? placeOf(Uri u) {
    final q = u.queryParameters, lat = double.tryParse(q['lat'] ?? ''), lng = double.tryParse(q['lng'] ?? '');
    return lat == null || lng == null ? null : Place(lat, lng, (q['place'] ?? '').isEmpty ? 'Pinned location' : q['place']!);
  }

  static String num2(double n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  Map<String, String> query(Place? at) {
    final town = province.isNotEmpty || city.isNotEmpty;
    return {
      'm': 'goproperty', 'v': '2',
      if (q.isNotEmpty) 'q': q,
      for (final (i, x) in obj.indexed) 'obj[$i]': x,
      for (final (i, x) in cat.indexed) 'cat[$i]': x,
      if (min > 0) 'pmin': num2(min), if (max > 0) 'pmax': num2(max),
      if (beds > 0) 'beds': '$beds', if (baths > 0) 'baths': '$baths',
      if (province.isNotEmpty) 'province': province, if (city.isNotEmpty) 'city': city,
      if (verified) 'verified': '1', if (sort.isNotEmpty) 'sort': sort,
      // far listings are never hidden unless a distance was chosen: km 0
      if (at != null && !town) ...{'lat': '${at.lat}', 'lng': '${at.lng}', 'km': '$km', 'place': at.label} else 'near': '0',
    };
  }

  /// How many things of the filter sheet are on. The place has its own icon.
  int get count => obj.length + cat.length + (min > 0 || max > 0 ? 1 : 0) + (beds > 0 ? 1 : 0) + (baths > 0 ? 1 : 0) + (verified ? 1 : 0) + (km > 0 ? 1 : 0) + (province.isNotEmpty || city.isNotEmpty ? 1 : 0);
  bool get any => count > 0 || q.isNotEmpty || sort.isNotEmpty;
}

/// ₱1.5M, ₱20K: short enough for a chip.
String shortPeso(double n) {
  String c(double x) => x.toStringAsFixed(x == x.roundToDouble() ? 0 : 1);
  return n >= 1000000 ? '₱${c((n / 100000).round() / 10)}M' : n >= 1000 ? '₱${c((n / 100).round() / 10)}K' : '₱${c(n)}';
}

String farAway(dynamic km) => km is! num ? '' : km < 1 ? '${(km * 1000).round()} m' : '${km < 10 ? km.toStringAsFixed(1) : km.round()} km';

/// GoProperty: its first page, and the results of a search or a filter. Both are the same list with the same search box.
class PropertyPage extends StatefulWidget {
  final bool home;
  final PropFilter? filter;
  final Place? place;
  /// 'near' or 'filter': opened right away, for the old addresses of the website.
  final String open;
  const PropertyPage({super.key, this.home = false, this.filter, this.place, this.open = ''});
  @override
  State<PropertyPage> createState() => _PropertyPageState();
}

class _PropertyPageState extends State<PropertyPage> {
  static Json _choices = {}; // the same for every page of GoProperty
  static final _rows = ValueNotifier<bool>(false); // List instead of Grid
  static const _base = '${AppConfig.site}/goproperty';
  late PropFilter f = widget.filter?.copy() ?? PropFilter();
  late final _q = TextEditingController(text: f.q);
  late Place? _own = widget.place;
  Paged? _data;

  Place? get _at => _own ?? Place.now.value;
  bool get _town => f.province.isNotEmpty || f.city.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    if (_choices.isEmpty) { final v = await Saved.read('gp_view'); if (v?['rows'] == true) _rows.value = true; }
    await Place.load();
    if (!mounted) return;
    setState(() => _data = _make());
    Place.now.addListener(_moved);
    if (widget.open == 'filter') WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _filter(); });
    if (widget.open == 'near') WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _near(); });
  }

  @override
  void dispose() {
    Place.now.removeListener(_moved);
    _data?.dispose();
    _q.dispose();
    super.dispose();
  }

  Paged _make() => Paged('module',
      query: f.query(_at),
      saveAs: widget.home && !f.any ? 'm_goproperty2${_at == null ? '' : '_near'}' : null,
      onFirst: (j) { if (j['choices'] is Map) _choices = Map<String, dynamic>.from(j['choices'] as Map); })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  void _moved() { if (mounted && _own == null) _again(); }

  void _search() { FocusScope.of(context).unfocus(); f.q = _q.text.trim(); _again(); }

  Future<void> _put(Place? p) async {
    f.province = f.city = '';
    if (p == null) f.km = 0;
    final had = _own != null;
    _own = null;
    final same = Place.now.value == p;
    await Place.keep(p);
    if (mounted && (had || same)) _again();
  }

  Future<void> _near() async {
    final p = await Navigator.of(context).push<(Place?,)>(MaterialPageRoute(builder: (_) => PlacePage(_town ? null : _at, go: widget.open == 'near')));
    if (p != null && mounted) await _put(p.$1);
  }

  Future<void> _filter() async {
    if (_choices.isEmpty) {
      try { final j = await GkApi.get('module', {'m': 'goproperty', 'v': '2', 'near': '0'}); if (j['choices'] is Map) _choices = Map<String, dynamic>.from(j['choices'] as Map); } catch (_) {}
      if (!mounted) return;
      if (_choices.isEmpty) return Native.say(context, 'No connection. Please try again.');
    }
    f.q = _q.text.trim();
    final r = await showModalBottomSheet<(PropFilter, Place?)>(context: context, isScrollControlled: true, useRootNavigator: true, useSafeArea: true, showDragHandle: true, builder: (_) => PropFilterSheet(f, _at, _choices));
    if (r == null || !mounted) return;
    f = r.$1;
    if (r.$2 != _at) { final km = f.km; await _put(r.$2); f.km = r.$2 == null ? 0 : km; }
    if (mounted) _again();
  }

  static String _name(String k, String v) => '${[for (final x in (_choices[k] as List? ?? [])) if (x is Map && x['v'] == v) x['name']].firstOrNull ?? v.replaceAll('-', ' ')}';

  List<(String, VoidCallback)> get _chips => [
        if (!_town && _at != null) ('Near ${_at!.short}', () => _put(null)),
        if (_town) (int.tryParse(f.city.isNotEmpty ? f.city : f.province) == null ? (f.city.isNotEmpty ? f.city : f.province) : f.city.isNotEmpty ? 'One city' : 'One province', () { f.province = f.city = ''; _again(); }),
        if (f.km > 0 && _at != null && !_town) ('Within ${f.km} km', () { f.km = 0; _again(); }),
        for (final x in f.obj) (_name('obj', x), () { f.obj.remove(x); _again(); }),
        for (final x in f.cat) (_name('cat', x), () { f.cat.remove(x); _again(); }),
        if (f.min > 0 || f.max > 0) (f.max <= 0 ? '${shortPeso(f.min)} and up' : f.min <= 0 ? 'Up to ${shortPeso(f.max)}' : '${shortPeso(f.min)} to ${shortPeso(f.max)}', () { f.min = f.max = 0; _again(); }),
        if (f.beds > 0) ('${f.beds}+ bedrooms', () { f.beds = 0; _again(); }),
        if (f.baths > 0) ('${f.baths}+ bathrooms', () { f.baths = 0; _again(); }),
        if (f.verified) ('Verified sellers', () { f.verified = false; _again(); }),
      ];

  Widget _icon(IconData off, IconData on, bool lit, String name, VoidCallback tap) => IconButton(
        tooltip: name,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 38, height: 44),
        icon: Icon(lit ? on : off, size: 22, color: lit ? propOn : const Color(0xFF5A6684)),
        onPressed: tap,
      );

  /// The map pin and the filter, only here: inside the white box, before the arrow.
  List<Widget> get _inside {
    final near = _at != null && !_town;
    return [
      _icon(Icons.place_outlined, Icons.place, near, near ? 'Place: ${_at!.short}' : 'Near me or another place', _near),
      _icon(Icons.tune, Icons.tune, f.count > 0, f.count > 0 ? 'Filter, ${f.count} on' : 'Filter', _filter),
    ];
  }

  Widget _bar(Paged d) {
    final c = Theme.of(context).colorScheme, total = d.first['total'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 6, 0),
      child: Row(children: [
        Expanded(child: Text(total is int ? '${group3(total)} ${total == 1 ? 'property' : 'properties'}' : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
        PopupMenuButton<String>(
          tooltip: 'Sort',
          initialValue: f.sort,
          onSelected: (v) { f.sort = v; _again(); },
          itemBuilder: (_) => [for (final e in PropFilter.sorts.entries) PopupMenuItem(value: e.key, child: Text(e.key.isEmpty ? (_at != null && !_town ? 'Nearest first' : 'Newest first') : e.value)) ]..removeWhere((x) => _at == null && x is PopupMenuItem<String> && x.value == 'newest'),
          child: Padding(padding: const EdgeInsets.all(12), child: Icon(Icons.swap_vert, size: 22, color: f.sort.isEmpty ? c.onSurfaceVariant : c.primary)),
        ),
        ValueListenableBuilder(valueListenable: _rows, builder: (_, rows, __) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (l, name, icon) in const [(false, 'Grid', Icons.grid_view), (true, 'List', Icons.view_list)])
            IconButton(tooltip: name, isSelected: rows == l, icon: Icon(icon, size: 22, color: rows == l ? c.primary : c.onSurfaceVariant), onPressed: () { _rows.value = l; Saved.write('gp_view', {'rows': l}); }),
        ])),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data, chips = _chips;
    final (title, text, post, to, pills) = about('goproperty');
    final box = SearchBox(hint: widget.home ? 'Search GoProperty' : 'Search', search: _q, go: _search, color: propGreen, inside: _inside);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(
        title: widget.home ? Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.apartment, color: Look.on(context, propGreen)), const SizedBox(width: 8), const Flexible(child: Text('GoProperty', maxLines: 1, overflow: TextOverflow.ellipsis))]) : const Text('Properties'),
        actions: [
          IconButton(tooltip: 'Saved listings', icon: const Icon(Icons.favorite_border), onPressed: () => Native.push(HeartsPage(Kept.hearts, 'Saved listings'))),
          IconButton(tooltip: 'My listings', icon: const Icon(Icons.home_work_outlined), onPressed: () => Native.push(const MyPropertiesPage())),
          if (widget.home) PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => Native.push(SitePage('/goproperty$v')), itemBuilder: (_) => const [PopupMenuItem(value: '/dashboard', child: Text('Dashboard')), PopupMenuItem(value: '/import?tab=link', child: Text('Import listings')), PopupMenuItem(value: '/chats', child: Text('My chats')), PopupMenuItem(value: '/talk', child: Text('GoPropTalk')), PopupMenuItem(value: '/lawyers', child: Text('Find a lawyer')), PopupMenuItem(value: '/partners', child: Text('Partners'))]),
        ],
      ),
      floatingActionButton: widget.home ? FloatingActionButton.extended(backgroundColor: propGreen, foregroundColor: Colors.white, onPressed: () => Native.open('$_base$to'), icon: const Icon(Icons.add), label: Text(post)) : null,
      body: d == null ? const Center(child: CircularProgressIndicator()) : ValueListenableBuilder(
        valueListenable: _rows,
        builder: (_, rows, __) {
          final asRows = rows && (!widget.home || f.any);
          return PagedList(
            d,
            key: ObjectKey(d),
            columns: asRows ? 1 : 2,
            empty: f.km > 0 && _at != null ? 'Nothing within ${f.km} km of ${_at!.short}. Take away the distance to see the nearest ones.' : f.any ? 'No property matches this. Take away one of the filters.' : 'No listings yet',
            header: ListenableBuilder(listenable: d, builder: (_, __) => Column(children: [
              if (widget.home) Hero2(id: 'goproperty', title: title, text: text, color: propGreen, below: [const SizedBox(height: 14), box])
              else Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 4), child: box),
              if (widget.home && !f.any) Pills([for (final (l, p) in pills) (l, false, () => Native.open('$_base$p'))]),
              if (chips.isNotEmpty) SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                for (final (l, off) in chips) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Center(child: InputChip(label: Text(l), deleteButtonTooltipMessage: 'Remove', onDeleted: off))),
              ])),
              if (!widget.home || f.any) _bar(d),
            ])),
            item: (_, x, __) {
              final far = farAway(x['km']), y = far.isEmpty ? x : {...x, 'sub': '$far · ${x['sub']}'};
              void open() => Native.open('${x['url']}');
              return asRows ? PropRow(y, onTap: open) : ListingTile(y, color: propGreen, onTap: open);
            },
          );
        },
      ),
    );
  }
}

String group3(int n) => '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// A listing as one wide row.
class PropRow extends StatelessWidget {
  final Json x;
  final VoidCallback onTap;
  final Widget? tag, below;
  final bool heart;
  final Color color;
  const PropRow(this.x, {super.key, required this.onTap, this.tag, this.below, this.heart = true, this.color = propGreen});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, badge = '${x['badge'] ?? ''}', item = {...x, 'color': color.toARGB32()};
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      child: Material(type: MaterialType.transparency, child: Column(children: [
        InkWell(
          onTap: () { if (heart) Kept.seen.put(item); onTap(); },
          child: Padding(padding: const EdgeInsets.all(10), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 112, height: 96, child: Pic('${x['image']}', height: 96, parts: 3))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${x['price']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Look.priceOn(context)))),
                if (heart) SizedBox(width: 34, height: 30, child: Heart(item, plain: true)),
              ]),
              Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.3, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text('${x['sub']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.3, color: c.onSurfaceVariant)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (tag != null) tag!,
                if (badge.isNotEmpty) Badge2(badge, color),
                if (x['featured'] == true) const Badge2('Featured', Color(0xFF9A5B00)),
              ]),
            ])),
          ])),
        ),
        if (below != null) below!,
      ])),
    );
  }
}

/// Where to look: one tap for this phone's own place, a typed place, or a point on the map.
class PlacePage extends StatefulWidget {
  final Place? at;
  final bool go;
  const PlacePage(this.at, {super.key, this.go = false});
  @override
  State<PlacePage> createState() => _PlacePageState();
}

class _PlacePageState extends State<PlacePage> {
  List<Json> _l = [];
  List<Json> _last = [];
  Timer? _wait;
  String _q = '';
  bool _busy = false, _gps = false;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    Saved.read('gp_places').then((j) { if (mounted) setState(() => _last = [for (final x in (j?['items'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)]); });
    if (widget.go) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _here(); });
  }

  @override
  void dispose() { _wait?.cancel(); super.dispose(); }

  void _done(Place p) {
    Saved.write('gp_places', {'items': [{'label': p.label, 'lat': p.lat, 'lng': p.lng}, ..._last.where((x) => x['label'] != p.label)].take(5).toList()});
    Navigator.of(context).pop((p,));
  }

  static Future<Place> named(double lat, double lng, String or) async {
    try {
      final j = await GkApi.read('/goproperty/api/place_near', {'lat': '$lat', 'lng': '$lng'});
      if ('${j['label'] ?? ''}'.isNotEmpty) return Place(lat, lng, '${j['label']}');
    } catch (_) {/* the point is enough */}
    return Place(lat, lng, or);
  }

  Future<void> _here() async {
    if (_gps) return;
    setState(() => _gps = true);
    final w = await whereAmI();
    if (!mounted) return;
    if (w == null) { setState(() => _gps = false); return Native.say(context, 'We could not get your location. Turn on Location, or type a place.'); }
    final p = await named(w.$1, w.$2, 'My location');
    if (mounted) _done(p);
  }

  Future<void> _map() async {
    final a = widget.at, p = await Navigator.of(context).push<(double, double)>(MaterialPageRoute(builder: (_) => PointPage(a == null ? null : (a.lat, a.lng))));
    if (p == null || !mounted) return;
    setState(() => _gps = true);
    final x = await named(p.$1, p.$2, 'Pinned location');
    if (mounted) _done(x);
  }

  void _typed(String v) {
    _wait?.cancel();
    _q = v.trim();
    if (_q.length < 2) { _run++; setState(() { _l = []; _busy = false; }); return; }
    setState(() => _busy = true);
    _wait = Timer(const Duration(milliseconds: 350), () async {
      final run = ++_run;
      List<Json> l = [];
      Future<List<Json>> ask(String q) async => [for (final x in ((await GkApi.read('/goproperty/api/places', {'q': q}))['items'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
      try {
        final q = _q;
        l = await ask(q);
        // a full name can come back empty when barangays without a point share it (Tagaytay): one letter less finds the city
        if (l.isEmpty && q.length > 4) l = [for (final x in await ask(q.substring(0, q.length - 1))) if ('${x['label']}'.toLowerCase().contains(q.toLowerCase())) x];
      } catch (e) { if (mounted && run == _run) Native.say(context, e); }
      if (mounted && run == _run) setState(() { _l = l; _busy = false; });
    });
  }

  Widget _row(Json x, IconData i) => ListTile(leading: Icon(i), title: Text('${x['label']}', maxLines: 2, overflow: TextOverflow.ellipsis), onTap: () => _done(Place((x['lat'] as num).toDouble(), (x['lng'] as num).toDouble(), '${x['label']}')));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Where?')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 30), children: [
        FilledButton.icon(
          onPressed: _gps ? null : _here,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: propGreen, foregroundColor: Colors.white),
          icon: _gps ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Icon(Icons.my_location),
          label: Text(_gps ? 'Finding you…' : 'Near me', style: const TextStyle(fontSize: 16)),
        ),
        const SizedBox(height: 14),
        TextField(onChanged: _typed, textInputAction: TextInputAction.search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Type a city, town or barangay', border: OutlineInputBorder())),
        const SizedBox(height: 6),
        if (_busy) const Padding(padding: EdgeInsets.all(14), child: LinearProgressIndicator()),
        for (final x in _l) _row(x, Icons.place_outlined),
        if (!_busy && _q.length > 1 && _l.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Text('No place with that name. Check the spelling, or choose it on the map.')),
        ListTile(leading: const Icon(Icons.map_outlined), title: const Text('Choose on the map'), trailing: const Icon(Icons.chevron_right), onTap: _gps ? null : _map),
        if (widget.at != null) ListTile(leading: Icon(Icons.close, color: c.error), title: Text('Remove ${widget.at!.short}', maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: const Text('Show all places again'), onTap: () => Navigator.of(context).pop((null,))),
        if (_q.isEmpty && _last.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 2), child: Text('Recent', style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurfaceVariant))),
          for (final x in _last) _row(x, Icons.history),
        ],
      ]),
    );
  }
}

/// One point on the map.
class PointPage extends StatefulWidget {
  final (double, double)? at;
  const PointPage(this.at, {super.key});
  @override
  State<PointPage> createState() => _PointPageState();
}

class _PointPageState extends State<PointPage> {
  late (double, double)? _p = widget.at;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose on the map')),
        bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(14), child: FilledButton(onPressed: _p == null ? null : () => Navigator.of(context).pop(_p), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: propGreen, foregroundColor: Colors.white), child: const Text('Use this place')))),
        body: ListView(padding: const EdgeInsets.all(14), children: [PointPick('Where should we look?', _p == null ? null : [_p!.$1, _p!.$2], (v) => setState(() => _p = v is List ? ((v[0] as num).toDouble(), (v[1] as num).toDouble()) : null))]),
      );
}

/// Place, distance, offer, kind, price, bedrooms. Nothing changes before Show.
class PropFilterSheet extends StatefulWidget {
  final PropFilter filter;
  final Place? place;
  final Json choices;
  const PropFilterSheet(this.filter, this.place, this.choices, {super.key});
  @override
  State<PropFilterSheet> createState() => _PropFilterSheetState();
}

class _PropFilterSheetState extends State<PropFilterSheet> {
  late PropFilter f = widget.filter.copy();
  late Place? _at = widget.place;
  bool get _town => f.province.isNotEmpty || f.city.isNotEmpty;

  List<(String, String)> _l(String k) => [for (final x in (widget.choices[k] as List? ?? [])) if (x is Map) ('${x['v']}', '${x['name']}')];
  Widget _h(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 6), child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)));
  Widget _many(String k, List<String> on) => Wrap(spacing: 8, children: [for (final (v, n) in _l(k)) FilterChip(label: Text(n), selected: on.contains(v), onSelected: (y) => setState(() => y ? on.add(v) : on.remove(v)))]);
  Widget _one(List<(int, String)> l, int now, ValueChanged<int> set) => Wrap(spacing: 8, children: [for (final (v, n) in l) ChoiceChip(label: Text(n), selected: now == v, onSelected: (_) => setState(() => set(v)))]);

  Widget _price(String label, double now, ValueChanged<double> set) {
    final l = {for (final x in (widget.choices['price'] as List? ?? [])) if (x is num) x.toDouble(), if (now > 0) now}.toList()..sort();
    return Expanded(child: DropdownButtonFormField<double>(
      initialValue: now, isExpanded: true, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      items: [const DropdownMenuItem(value: 0, child: Text('Any')), for (final x in l) DropdownMenuItem(value: x, child: Text('₱${group3(x.round())}', maxLines: 1, overflow: TextOverflow.ellipsis))],
      onChanged: (v) => setState(() => set(v ?? 0)),
    ));
  }

  Future<void> _where() async {
    final p = await Navigator.of(context).push<(Place?,)>(MaterialPageRoute(builder: (_) => PlacePage(_town ? null : _at)));
    if (p != null && mounted) setState(() { _at = p.$1; f.province = f.city = ''; if (_at == null) f.km = 0; });
  }

  void _show() {
    // the lower price first, whichever way they were chosen
    if (f.min > 0 && f.max > 0 && f.min > f.max) { final x = f.min; f.min = f.max; f.max = x; }
    Navigator.of(context).pop((f, _at));
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filter properties', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          _h('Place'),
          OutlinedButton.icon(onPressed: _where, style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), alignment: Alignment.centerLeft), icon: const Icon(Icons.place_outlined), label: Text(_town ? 'The town in the link' : _at?.label ?? 'Anywhere. Tap to choose a place', maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (_at != null && !_town) ...[_h('Distance'), _one([(0, 'Any distance'), for (final k in (widget.choices['km'] as List? ?? [])) if (k is int && k > 0) (k, '$k km')], f.km, (v) => f.km = v)],
          _h('Offer'), _many('obj', f.obj),
          _h('Kind of property'), _many('cat', f.cat),
          _h('Price'),
          Row(children: [_price('From', f.min, (v) => f.min = v), const SizedBox(width: 10), _price('Up to', f.max, (v) => f.max = v)]),
          _h('Bedrooms'), _one([(0, 'Any'), for (var i = 1; i < 6; i++) (i, '$i+')], f.beds, (v) => f.beds = v),
          _h('Bathrooms'), _one([(0, 'Any'), for (var i = 1; i < 4; i++) (i, '$i+')], f.baths, (v) => f.baths = v),
          const SizedBox(height: 8),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Verified sellers only'), value: f.verified, onChanged: (v) => setState(() => f.verified = v)),
        ]))),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 12), child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => setState(() { f = PropFilter(q: f.q, sort: f.sort); _at = null; }), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)), child: const Text('Clear all'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: _show, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: propGreen, foregroundColor: Colors.white), child: const Text('Show'))),
        ]))),
      ]);
}

/// The member's own listings: publish, edit, mark as sold, take off.
class MyPropertiesPage extends StatefulWidget {
  final String at;
  const MyPropertiesPage({super.key, this.at = ''});
  @override
  State<MyPropertiesPage> createState() => _MyPropertiesPageState();
}

class _MyPropertiesPageState extends State<MyPropertiesPage> {
  static const _names = {'active': ('Active', Color(0xFF15803D)), 'pending': ('In review', Color(0xFF1D4ED8)), 'draft': ('Draft', Color(0xFF5B6475)), 'sold': ('Sold / taken', Color(0xFF7C3AED)), 'disapproved': ('Disapproved', Color(0xFFB91C1C)), 'hidden': ('Hidden', Color(0xFF9A5B00)), 'blocked': ('Blocked', Color(0xFFB91C1C))};
  static const _base = '${AppConfig.site}/goproperty';
  late String _st = widget.at;
  Map<String, int> _n = {};
  final _busy = <int>{};
  bool _all = false;
  late Paged _data = _make();

  Paged _make() => Paged('module', query: {'m': 'goproperty', 'v': '2', 'mine': '1', if (_st.isNotEmpty) 'status': _st},
      onFirst: (j) { if (j['counts'] is Map) _n = {for (final e in (j['counts'] as Map).entries) if (e.value is int) '${e.key}': e.value as int}; })..start();

  void _tab(String s) {
    final old = _data;
    setState(() { _st = s; _data = _make(); });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() { _data.dispose(); super.dispose(); }

  Future<void> _do(Json x, String act) async {
    final id = x['id'] as int;
    if (_busy.contains(id) || _all) return;
    if (act == 'sold' && !await sure(context, 'Mark as sold or taken?', 'Mark as sold', text: 'It will no longer show in search.')) return;
    if (act == 'unpublish' && !await sure(context, 'Unpublish this listing?', 'Unpublish', text: 'It goes back to your drafts. You can publish it again anytime.')) return;
    if (!mounted) return;
    setState(() => _busy.add(id));
    await _send(act == 'publish' ? {'do': 'publish_many', 'one': '$id'} : {'do': act, 'id': '$id'});
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _publishAll(int n) async {
    if (_all || !await sure(context, 'Publish ${n == 1 ? 'your draft' : 'all $n drafts'}?', 'Publish all', text: 'Drafts that still lack something stay in Drafts, and we will tell you why.') || !mounted) return;
    setState(() => _all = true);
    await _send({'do': 'publish_many', 'mode': 'all'});
    if (mounted) setState(() => _all = false);
  }

  /// GoProperty says itself what happened: published, sent for review, or what is still missing.
  Future<void> _send(Map<String, String> body) async {
    try {
      final l = await GkApi.property(body);
      if (!mounted) return;
      if (l.any((x) => x.$1 != 's')) {
        await showDialog<void>(context: context, builder: (d) => AlertDialog(title: const Text('GoProperty'), content: SingleChildScrollView(child: Text(l.map((x) => x.$2).join('\n\n'))), actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));
      } else {
        Native.say(context, l.isEmpty ? 'Done' : l.map((x) => x.$2).join(' '));
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) await _data.refresh();
  }

  Future<void> _edit(Json x) async {
    final u = Uri.tryParse('${x['edit']}');
    if (u == null || u.path.isEmpty) return;
    await Native.push(SitePage(u.path, title: 'Edit listing'));
    if (mounted) _data.refresh();
  }

  Widget _item(Json x) {
    final id = x['id'] as int, st = '${x['status']}', on = _busy.contains(id) || _all, name = _names[st] ?? (st, const Color(0xFF5B6475));
    Widget b(String l, IconData i, VoidCallback f, {bool main = false}) => main
        ? FilledButton.icon(onPressed: on ? null : f, style: FilledButton.styleFrom(backgroundColor: propGreen, foregroundColor: Colors.white, visualDensity: VisualDensity.compact), icon: Icon(i, size: 18), label: Text(l))
        : OutlinedButton.icon(onPressed: on ? null : f, style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact), icon: Icon(i, size: 18), label: Text(l));
    return PropRow(x, heart: false, tag: Badge2(name.$1, name.$2), onTap: st == 'draft' || st == 'disapproved' ? () => _edit(x) : () => Native.open('${x['url']}'), below: Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: _busy.contains(id) ? const LinearProgressIndicator() : Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, runSpacing: 4, children: [
        if (st == 'draft') b('Publish', Icons.publish, () => _do(x, 'publish'), main: true),
        b(st == 'sold' ? 'Relist' : 'Edit', st == 'sold' ? Icons.replay : Icons.edit_outlined, () => _edit(x)),
        if (st == 'active') b('Sold', Icons.check_circle_outline, () => _do(x, 'sold')),
        if (st == 'active' || st == 'pending') b('Unpublish', Icons.visibility_off_outlined, () => _do(x, 'unpublish')),
      ])),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('My listings'), actions: [IconButton(tooltip: 'Dashboard', icon: const Icon(Icons.dashboard_outlined), onPressed: () => Native.push(const SitePage('/goproperty/dashboard', title: 'Dashboard')))]),
        floatingActionButton: FloatingActionButton.extended(backgroundColor: propGreen, foregroundColor: Colors.white, onPressed: () async { await Native.push(const SitePage('/goproperty/post', title: 'Post a listing')); if (mounted) _data.refresh(); }, icon: const Icon(Icons.add), label: const Text('Post a listing')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          empty: _st.isEmpty ? 'You have no listings yet. Tap Post a listing to start.' : 'Nothing here',
          header: ListenableBuilder(listenable: _data, builder: (_, __) {
            final drafts = _n['draft'] ?? 0;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 6),
              Pills([
                ('All${_n.isEmpty ? '' : ' (${_n.values.fold(0, (a, b) => a + b)})'}', _st.isEmpty, () => _tab('')),
                for (final e in _names.entries) if (e.key != 'blocked' && ((_n[e.key] ?? 0) > 0 || _st == e.key)) ('${e.value.$1} (${_n[e.key] ?? 0})', _st == e.key, () => _tab(e.key)),
              ]),
              if (drafts > 0 && (_st.isEmpty || _st == 'draft')) Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 4), child: FilledButton.icon(
                onPressed: _all ? null : () => _publishAll(drafts),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), backgroundColor: propGreen, foregroundColor: Colors.white),
                icon: _all ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Icon(Icons.publish),
                label: Text(_all ? 'Publishing…' : 'Publish all ($drafts)'),
              )),
            ]);
          }),
          item: (_, x, __) => _item(x),
        ),
      );
}
