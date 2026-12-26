import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'look.dart';
import 'people.dart';
import 'place.dart';
import 'site.dart';
import 'widgets.dart';
import 'share_out.dart';

const _violet = Color(0xFF6D28D9), _site = AppConfig.site;
Json _map(dynamic x) => x is Map ? Map<String, dynamic>.from(x) : {};
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];

/// Saves an event for later, or takes it off; the site keeps the list.
Future<void> _save(BuildContext c, Json e, String token, VoidCallback changed) async {
  final was = e['saved'] == true;
  e['saved'] = !was;
  changed();
  try {
    final a = await GkApi.post('/goevents/save', {'id': '${e['id']}', '_ge': token});
    if (a['saved'] is bool) e['saved'] = a['saved'];
  } catch (x) {
    e['saved'] = was;
    if (c.mounted) Native.say(c, x);
  }
  changed();
}

/// One event: date leaf, price, bookmark, when, where, who goes, and what I can do.
class EventCard extends StatefulWidget {
  final Json e;
  final String token;
  final bool small;
  const EventCard(this.e, this.token, {super.key, this.small = false});
  @override
  State<EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<EventCard> {
  @override
  Widget build(BuildContext context) {
    final e = widget.e, c = Theme.of(context).colorScheme, act = '${e['act']}', kind = '${e['act_kind']}', open = Look.on(context, _violet);
    void go() => Native.push(EventPage(e['id'] as int, first: e)).then((_) { if (mounted) setState(() {}); });
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: widget.small ? const EdgeInsets.fromLTRB(5, 2, 5, 8) : const EdgeInsets.fromLTRB(10, 0, 10, 12),
      width: widget.small ? 256 : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: go,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              Pic('${e['image']}', height: widget.small ? 138 : 176, parts: widget.small ? 2 : 1),
              Positioned(left: 10, top: 10, child: _Leaf(e)),
              Positioned(left: 10, bottom: 10, right: 10, child: Row(children: [Flexible(child: Badge2('${e['price']}', e['free'] == true ? const Color(0xFF15803D) : _violet)), const SizedBox(width: 6), if ('${e['badge'] ?? ''}'.isNotEmpty) Badge2('${e['badge']}', Colors.black54), const Spacer(), if (!widget.small && '${e['word']}'.isNotEmpty) Flexible(child: Badge2('${e['word']}', Colors.black54))])),
              Positioned(right: 4, top: 4, child: IconButton(tooltip: e['saved'] == true ? 'Remove from saved' : 'Save event', onPressed: () => _save(context, e, widget.token, () { if (mounted) setState(() {}); }), icon: CircleAvatar(radius: 17, backgroundColor: const Color(0xE6FFFFFF), child: Icon(e['saved'] == true ? Icons.bookmark : Icons.bookmark_border, size: 20, color: e['saved'] == true ? _violet : Look.ink)))),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${'${e['soon']}'.isEmpty ? '' : '${e['soon']} · '}${e['when']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: open)),
                const SizedBox(height: 2),
                Text('${e['title']}', maxLines: widget.small ? 1 : 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Row(children: [Icon(e['online'] == true ? Icons.videocam_outlined : Icons.place_outlined, size: 16, color: c.onSurfaceVariant), const SizedBox(width: 4), Expanded(child: Text('${e['place']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))), if ('${e['km']}'.isNotEmpty) Text('${e['km']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))]),
                if (!widget.small) Padding(padding: const EdgeInsets.only(top: 5), child: Row(children: [Avatar('${e['host_pic']}', 10), const SizedBox(width: 6), Expanded(child: Text('${e['host']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)))])),
                const SizedBox(height: 8),
                Row(children: [
                  _Faces([for (final f in (e['faces'] as List? ?? [])) '$f']),
                  Expanded(child: Text(e['label'] is String && '${e['label']}'.isNotEmpty ? '${e['label']}' : '${e['going']}'.isEmpty ? 'Be the first to join' : '${e['going']}${(e['few'] as int? ?? 0) > 0 ? ' · ${e['few']} left' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
                  const SizedBox(width: 6),
                  if (kind == 'off') Text(act, style: TextStyle(color: c.onSurfaceVariant, fontWeight: FontWeight.w600))
                  else if (kind == 'mine') Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 132), child: FilledButton.tonal(style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 12)), onPressed: go, child: FittedBox(fit: BoxFit.scaleDown, child: Text(act)))))
                  else Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 132), child: FilledButton(style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 12), backgroundColor: _violet, foregroundColor: Colors.white), onPressed: go, child: FittedBox(fit: BoxFit.scaleDown, child: Text(act))))),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Leaf extends StatelessWidget {
  final Json e;
  const _Leaf(this.e);
  @override
  Widget build(BuildContext context) => Container(width: 46, padding: const EdgeInsets.symmetric(vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: Column(children: [Text('${e['month']}'.toUpperCase(), style: const TextStyle(fontSize: 10.5, height: 1.1, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))), Text('${e['day']}', style: const TextStyle(fontSize: 18, height: 1.15, fontWeight: FontWeight.w800, color: Look.ink))]));
}

class _Faces extends StatelessWidget {
  final List<String> l;
  const _Faces(this.l);
  @override
  Widget build(BuildContext context) => l.isEmpty ? const SizedBox() : Padding(padding: const EdgeInsets.only(right: 6), child: SizedBox(width: 14.0 * l.length + 8, height: 22, child: Stack(children: [for (final (i, f) in l.indexed) Positioned(left: 14.0 * i, child: CircleAvatar(radius: 11, backgroundColor: Theme.of(context).colorScheme.surface, child: Avatar(f, 10)))])));
}

/// GoEvents: discover, calendar, my events and the ones I made.
class EventsPage extends StatefulWidget {
  final int at;
  final Map<String, String> filters;
  const EventsPage({super.key, this.at = 0, this.filters = const {}});
  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  final _q = TextEditingController(), _city = TextEditingController();
  late int _tab = widget.at;
  late Map<String, String> _f = {...widget.filters};
  String _mine = 'going', _token = '';
  Json _top = {};
  late Paged _data = _make();

  bool get _find => _tab == 0 && (_f.isNotEmpty || _q.text.trim().isNotEmpty || _city.text.trim().isNotEmpty);
  Paged _make() => Paged('module',
      query: {'m': 'goevents', if (_tab == 2) 'mine': _mine, if (_tab == 3) 'mine': 'created', if (_tab == 0) ...{..._f, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_city.text.trim().isNotEmpty) 'place': _city.text.trim()}},
      saveAs: _tab == 0 && !_find ? 'm_goevents' : _tab == 0 ? null : 'ev_${_tab == 2 ? _mine : 'created'}',
      onFirst: (j) { _token = '${j['token'] ?? _token}'; if (j['days'] is List) _top = j; })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _set(String k, String v) { _f[k] == v ? _f.remove(k) : _f[k] = v; _again(); }

  @override
  void dispose() {
    _data.dispose();
    _q.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _near() async {
    if (_f['near'] == '1') return _set('near', '1');
    if (_top['near'] != true) {
      final p = await whereAmI();
      if (!mounted) return;
      if (p == null) return Native.say(context, 'Allow location for GoKonek in your phone settings, then try again.');
      try { await GkApi.post('/goevents/near', {'lat': '${p.$1}', 'lng': '${p.$2}', '_ge': _token}); } catch (e) { if (mounted) Native.say(context, e); return; }
      if (!mounted) return;
    }
    _set('near', '1');
  }

  Future<void> _more() async {
    final v = {..._f};
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget pick(String title, String k, List<(String, String)> l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(spacing: 8, children: [for (final (a, b) in l) ChoiceChip(label: Text(b), selected: (v[k] ?? '') == a, onSelected: (_) => set(() => a.isEmpty ? v.remove(k) : v[k] = a))]),
          ]);
      return SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filter events', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          pick('When', 'when', const [('', 'Any date'), ('today', 'Today'), ('tomorrow', 'Tomorrow'), ('weekend', 'This weekend'), ('week', 'Next 7 days'), ('month', 'Next 30 days'), ('past', 'Past events')]),
          pick('Type', 'type', const [('', 'In person or online'), ('place', 'In person'), ('online', 'Online')]),
          pick('Price', 'price', const [('', 'Free or paid'), ('free', 'Free'), ('paid', 'Paid')]),
          pick('Category', 'group', [('', 'All'), for (final g in _maps(_top['groups'])) ('${g['slug']}', '${g['name']}')]),
          pick('Sort by', 'sort', const [('', 'Soonest'), ('popular', 'Most wanted'), ('new', 'Newly added')]),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: OutlinedButton(onPressed: () => set(v.clear), child: const Text('Clear'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Show')))]),
        ])),
      ));
    }));
    if (ok != true || !mounted) return;
    _f = v;
    _again();
  }

  Widget _hero(BuildContext context) {
    InputDecoration deco(String h, IconData i) => InputDecoration(isDense: true, filled: true, fillColor: Colors.white, hintText: h, hintStyle: const TextStyle(color: Color(0xFF5A6684)), prefixIcon: Icon(i, color: const Color(0xFF5A6684)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none));
    final art = '${_top['art'] ?? ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4C1D95), Color(0xFF7C3AED), Color(0xFFC026D3)])),
      child: Column(children: [
        Row(children: [
          const Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Find your next event', style: TextStyle(color: Colors.white, fontSize: 23, height: 1.15, fontWeight: FontWeight.w800)), SizedBox(height: 6), Text('Workshops, concerts, webinars and family days, near you and online.', style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4))])),
          if (art.startsWith('http')) Expanded(flex: 4, child: Pic(art, height: 118, parts: 2, fit: BoxFit.contain, clear: true)),
        ]),
        const SizedBox(height: 14),
        TextField(controller: _q, textInputAction: TextInputAction.search, onSubmitted: (_) => _again(), style: const TextStyle(color: Look.ink), decoration: deco('Event, topic or organizer', Icons.search)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _city, textInputAction: TextInputAction.search, onSubmitted: (_) => _again(), style: const TextStyle(color: Look.ink), decoration: deco('City', Icons.place_outlined))),
          const SizedBox(width: 8),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _violet, minimumSize: const Size(88, 48)), onPressed: _again, child: const Text('Search')),
        ]),
      ]),
    );
  }

  Widget _days(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SizedBox(
      height: 84,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(10, 4, 10, 6), children: [
        for (final d in _maps(_top['days']))
          GestureDetector(
            onTap: () => _set('day', '${d['d']}'),
            child: Container(
              width: 58,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: _f['day'] == d['d'] ? _violet : c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: d['w'] == 'Today' ? _violet : c.outlineVariant)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${d['w']}', style: TextStyle(fontSize: 11.5, height: 1.2, color: _f['day'] == d['d'] ? Colors.white : c.onSurfaceVariant)),
                Text('${d['n']}', style: TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w800, color: _f['day'] == d['d'] ? Colors.white : (d['has'] as int? ?? 0) > 0 ? c.onSurface : c.onSurfaceVariant)),
                SizedBox(height: 7, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < (d['has'] as int? ?? 0); i++) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFC026D3)))])),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _row(List<Json> l) => SizedBox(height: 288, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 5), children: [for (final e in l) EventCard(e, _token, key: ObjectKey(e), small: true)]));

  Widget _discover(BuildContext context) {
    final near = _maps(_top['nearby']), feat = _maps(_top['featured']);
    return Column(children: [
      _hero(context),
      Pills([
        ('Near me', _f['near'] == '1', _near),
        for (final (k, v, l) in const [('when', 'today', 'Today'), ('when', 'weekend', 'This weekend'), ('price', 'free', 'Free'), ('type', 'online', 'Online')]) (l, _f[k] == v, () => _set(k, v)),
        ('More filters', false, _more),
      ]),
      _days(context),
      if (!_find) ...[
        if ((_top['invites'] as int? ?? 0) > 0) Container(decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(10, 2, 10, 6), child: Material(type: MaterialType.transparency, child: ListTile(leading: const Icon(Icons.mail_outline, color: _violet), title: Text('${_top['invites']} event invitation${_top['invites'] == 1 ? '' : 's'}'), trailing: const Icon(Icons.chevron_right), onTap: () { _tab = 2; _mine = 'invitations'; _again(); }))),
        if (near.isNotEmpty) ...[headline('Near you', all: 'See all', onAll: () => _set('near', '1')), _row(near)]
        else if (feat.isNotEmpty) ...[headline('Featured'), _row(feat)],
        headline('What are you into?'),
        SizedBox(
          height: 112,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final g in _maps(_top['groups']))
              GestureDetector(
                onTap: () => _set('group', '${g['slug']}'),
                child: Container(
                  width: 142, margin: const EdgeInsets.only(right: 8), clipBehavior: Clip.antiAlias, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
                  child: Stack(fit: StackFit.expand, children: [
                    Pic('${g['pic']}', height: 112, parts: 2),
                    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
                    Positioned(left: 10, right: 8, bottom: 8, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${g['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, height: 1.2, fontWeight: FontWeight.w700, fontSize: 13.5)), if ((g['count'] as int? ?? 0) > 0) Text('${g['count']} event${g['count'] == 1 ? '' : 's'}', style: const TextStyle(color: Colors.white, fontSize: 11.5))])),
                  ]),
                ),
              ),
          ]),
        ),
      ],
      headline(_find ? 'Results${_data.first['total'] is int && _data.loaded ? ' (${_data.first['total']})' : ''}' : 'Upcoming events', all: _find ? 'Clear' : null, onAll: () { _q.clear(); _city.clear(); _f = {}; _again(); }),
      if (_data.loaded && _data.items.isEmpty && !_data.busy)
        _find ? const Nothing(icon: Icons.event_busy_outlined, title: 'No events found', text: 'Try another date, city or fewer filters.')
            : Nothing(icon: Icons.event_outlined, title: 'No upcoming events yet', text: 'Be the first to bring people together.', button: 'Create an event', onTap: () => Native.open('$_site/goevents/create')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('GoEvents')),
        floatingActionButton: FloatingActionButton.extended(backgroundColor: _violet, onPressed: () => Native.open('$_site/goevents/create'), icon: const Icon(Icons.add), label: const Text('Create event')),
        body: Column(children: [
          TopTabs(const [('Discover', 0), ('Calendar', 0), ('My events', 0), ('Created by me', 0)], _tab, (i) { _tab = i; _again(); }),
          Expanded(
            child: _tab == 1
                ? const _Calendar()
                : PagedList(
                    _data,
                    key: ObjectKey(_data),
                    empty: '',
                    header: ListenableBuilder(listenable: _data, builder: (context, _) => _tab == 0 ? _discover(context) : Column(children: [
                      if (_tab == 2) Pills([for (final (k, l) in const [('going', 'Going'), ('interested', 'Interested'), ('invitations', 'Invitations'), ('saved', 'Saved'), ('past', 'Past')]) (l, _mine == k, () { _mine = k; _again(); }), ('Tickets', false, () => Native.open('$_site/goevents/my/tickets'))]) else const SizedBox(height: 10),
                      if (_data.loaded && _data.items.isEmpty && !_data.busy) switch (_tab == 3 ? 'created' : _mine) {
                        'created' => Nothing(icon: Icons.edit_calendar_outlined, title: 'You have not made an event yet', text: 'Make an event in a few minutes, invite friends and check people in with your phone.', button: 'Create an event', onTap: () => Native.open('$_site/goevents/create')),
                        'going' => Nothing(icon: Icons.event_available_outlined, title: 'You have no upcoming events', text: 'Events you register for show here.', button: 'Find events', onTap: () { _tab = 0; _again(); }),
                        'invitations' => const Nothing(icon: Icons.mail_outline, title: 'No invitations', text: 'When someone invites you to an event, it shows here.'),
                        'saved' => Nothing(icon: Icons.bookmark_border, title: 'No saved events', text: 'Tap the bookmark on an event to save it here.', button: 'Find events', onTap: () { _tab = 0; _again(); }),
                        _ => const Nothing(icon: Icons.event_outlined, title: 'Nothing here yet'),
                      },
                    ])),
                    item: (_, e, __) => EventCard(e, _token, key: ObjectKey(e)),
                  ),
          ),
        ]),
      );
}

/// A month of events; tap a day to see that day.
class _Calendar extends StatefulWidget {
  const _Calendar();
  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  DateTime _m = DateTime(DateTime.now().year, DateTime.now().month), _on = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  List<Json> _l = [];
  String _token = '';
  bool _busy = true, _failed = false;
  static String _d(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
  static const _names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final m = _m;
    setState(() { _busy = true; _failed = false; });
    try {
      final out = <Json>[];
      for (var p = 0; p < 4; p++) {
        final j = await GkApi.get('module', {'m': 'goevents', 'from': _d(m), 'to': _d(DateTime(m.year, m.month + 1, 0)), 'page': '$p'});
        out.addAll(_maps(j['items']));
        _token = '${j['token'] ?? _token}';
        if (j['more'] != true) break;
      }
      if (mounted && m == _m) setState(() => _l = out);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
    if (mounted && m == _m) setState(() => _busy = false);
  }

  bool _has(Json e, String d) => '${e['date']}'.compareTo(d) <= 0 && '${e['last'] ?? e['date']}'.compareTo(d) >= 0;

  void _move(int by) { _m = DateTime(_m.year, _m.month + by); _on = _m; _l = []; _load(); }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, first = _m.weekday % 7, days = DateTime(_m.year, _m.month + 1, 0).day, today = _d(DateTime.now()), shown = _l.where((e) => _has(e, _d(_on))).toList();
    return ListView(children: [
      Container(
        decoration: Look.card(context),
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
        child: Column(children: [
          Row(children: [IconButton(tooltip: 'Previous month', onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left)), Expanded(child: Text('${_names[_m.month - 1]} ${_m.year}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700))), IconButton(tooltip: 'Next month', onPressed: () => _move(1), icon: const Icon(Icons.chevron_right))]),
          if (_busy) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          const SizedBox(height: 6),
          Row(children: [for (final d in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']) Expanded(child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant)))]),
          GridView.count(crossAxisCount: 7, shrinkWrap: true, padding: EdgeInsets.zero, physics: const NeverScrollableScrollPhysics(), children: [
            for (var i = 0; i < first; i++) const SizedBox(),
            for (var i = 1; i <= days; i++)
              Builder(builder: (_) {
                final d = DateTime(_m.year, _m.month, i), k = _d(d), on = k == _d(_on), n = _l.where((e) => _has(e, k)).length;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _on = d),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: on ? _violet : null, border: k == today ? Border.all(color: _violet) : null),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$i', style: TextStyle(height: 1.2, fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w400, color: on ? Colors.white : null)), Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: n > 0 ? (on ? Colors.white : const Color(0xFFC026D3)) : Colors.transparent))]),
                  ),
                );
              }),
          ]),
        ]),
      ),
      headline('${_names[_on.month - 1]} ${_on.day}'),
      if (_failed) Center(child: TextButton(onPressed: _load, child: const Text('No connection. Tap to try again')))
      else if (shown.isEmpty && !_busy) const Nothing(icon: Icons.event_outlined, title: 'No events on this day'),
      for (final e in shown) EventCard(e, _token, key: ObjectKey(e)),
      const SizedBox(height: 90),
    ]);
  }
}

/// One event, with the answer buttons and tickets.
class EventPage extends StatefulWidget {
  final int id;
  final Json first;
  const EventPage(this.id, {super.key, this.first = const {}});
  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late Json _e = widget.first;
  List<Json> _more = [];
  String _token = '';
  String? _error;
  bool _busy = false, _full = false;
  int _guests = 0;
  final _n = <int, int>{}, _amt = <int, TextEditingController>{}, _note = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    for (final t in _amt.values) { t.dispose(); }
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final j = await GkApi.get('module', {'m': 'goevents', 'id': '${widget.id}'});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() => _error = '${j['error'] ?? 'This event is not available.'}');
      setState(() {
        _e = _map(j['event']); _token = '${j['token'] ?? ''}'; _more = _maps(j['items']); _full = true; _error = null; _guests = _e['guests'] as int? ?? 0;
        for (final k in ['act', 'act_kind', 'going', 'saved', 'faces']) { if (widget.first.isNotEmpty) widget.first[k] = _e[k]; }
      });
      for (final f in (j['flash'] as List? ?? [])) { if (f is List && f.length > 1) Native.say(context, '${f[1]}'); }
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Tap to try again');
    }
  }

  Future<void> _send(String to, Map<String, List<String>> v) async {
    if (_busy || _token.isEmpty) return;
    setState(() => _busy = true);
    try {
      final a = await GkApi.submit({'kind': 'post', 'url': '${_e['url']}/$to'}, {'_ge': [_token], ...v}, {});
      if (to == 'buy' && '${a['go'] ?? ''}'.contains('/order/')) Native.open('${a['go']}');
      await _load();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  void _answer(String want) => _send('answer', {'want': [want], 'guests': ['$_guests'], 'note': [_note.text.trim()]});

  Widget _box(Widget w) => Container(width: double.infinity, decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(10, 0, 10, 12), padding: const EdgeInsets.all(16), child: w);

  Widget _state(IconData i, Color c, String t, String s) => Row(children: [CircleAvatar(backgroundColor: c.withValues(alpha: .14), child: Icon(i, color: Look.on(context, c))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w700)), Text(s, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant))]))]);

  Widget _join() {
    final e = _e, s = '${e['state']}', c = Theme.of(context).colorScheme, ticketed = e['ticketed'] == true, closed = '${e['closed']}', left = e['left'] as int?, ended = e['ended'] == true;
    final free = !ticketed && closed.isEmpty && const ['', 'interested', 'not_going', 'cancelled'].contains(s), full = left == 0;
    Widget wide(String t, VoidCallback? f, {bool main = true}) => SizedBox(width: double.infinity, height: 46, child: main ? FilledButton(style: FilledButton.styleFrom(backgroundColor: _violet, foregroundColor: Colors.white), onPressed: _busy ? null : f, child: Text(t)) : OutlinedButton(onPressed: _busy ? null : f, child: Text(t)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if ('${e['cancelled']}'.isNotEmpty) _state(Icons.event_busy, const Color(0xFFDC2626), 'This event was cancelled', '${e['cancelled']}')
      else if (e['draft'] == true) _state(Icons.visibility_outlined, const Color(0xFFB45309), 'Not public yet', '${e['label']}. Only you and your co-organizers can see it.')
      else ...[
        if (s == 'going') _state(Icons.check_circle_outline, const Color(0xFF15803D), ended ? 'You went to this' : 'You are going', ticketed ? 'Your tickets are in My events.' : (e['guests'] as int? ?? 0) > 0 ? 'With ${e['guests']} guest${e['guests'] == 1 ? '' : 's'}' : 'Your place is confirmed.')
        else if (s == 'pending') _state(Icons.schedule, const Color(0xFFB45309), 'Waiting for approval', 'The organizer has to approve you first. We will tell you.')
        else if (s == 'waitlisted') _state(Icons.schedule, const Color(0xFFB45309), 'Number ${e['wait']} on the waitlist', 'You get a place automatically when one opens.')
        else if (s == 'declined') _state(Icons.block, const Color(0xFFDC2626), 'Not approved', 'The organizer could not give you a place at this event.')
        else ...[
          Text('${e['price']}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
          if (left != null && closed.isEmpty) Text(left > 0 ? '$left of ${e['capacity']} places left' : 'All ${e['capacity']} places are taken', style: TextStyle(color: c.onSurfaceVariant)),
          if ('${e['invited']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${e['invited']} invited you.')),
        ],
        if (closed.isNotEmpty && !const ['going', 'pending', 'waitlisted'].contains(s)) Padding(padding: const EdgeInsets.only(top: 8), child: Text(closed)),
        if (s == 'going' && ticketed) Padding(padding: const EdgeInsets.only(top: 12), child: wide('My tickets', () => Native.open('$_site/goevents/my/tickets'))),
        if ('${e['pass']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: wide('My entry pass', () => Native.open('${e['pass']}'))),
        if ((free || (s == 'going' && !ended && !ticketed)) && (e['guests_max'] as int? ?? 0) > 0 && !full) ...[
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Guests coming with you')),
            IconButton(tooltip: 'Fewer guests', onPressed: _guests > 0 ? () => setState(() => _guests--) : null, icon: const Icon(Icons.remove_circle_outline)),
            Text('$_guests', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            IconButton(tooltip: 'More guests', onPressed: _guests < (e['guests_max'] as int) ? () => setState(() => _guests++) : null, icon: const Icon(Icons.add_circle_outline)),
          ]),
          if (s == 'going' && _guests != (e['guests'] as int? ?? 0)) wide('Save guests', () => _answer('going')),
        ],
        if (free) ...[
          if (e['approval'] == true) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _note, maxLength: 300, decoration: const InputDecoration(labelText: 'Message to the organizer (optional)', counterText: ''))),
          const SizedBox(height: 12),
          wide(full ? (e['waitlist'] == true ? 'Join the waitlist' : 'This event is full') : e['approval'] == true ? 'Ask to join' : e['register'] == true ? 'Register' : 'I am going', full && e['waitlist'] != true ? null : () => _answer('going')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => _answer(s == 'interested' ? 'cancel' : 'interested'), icon: Icon(s == 'interested' ? Icons.star : Icons.star_border, size: 18), label: const Text('Interested'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: _busy || s == 'not_going' ? null : () => _answer('not_going'), child: const Text('Not going'))),
          ]),
        ],
        if (!ticketed && const ['going', 'pending', 'waitlisted'].contains(s) && !ended) Padding(padding: const EdgeInsets.only(top: 10), child: wide(s == 'going' ? 'I can no longer go' : 'Cancel my request', () async { if (await sure(context, 'Give up your place?', 'Yes')) _answer('cancel'); }, main: false)),
        if (ticketed && closed.isEmpty) ...[
          for (final t in _maps(e['types'])) _ticket(t),
          if (_maps(e['types']).isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Tickets soon')) else wide('Get tickets', _n.values.every((n) => n == 0) ? null : () => _send('buy', {for (final x in _n.entries) if (x.value > 0) 'n[${x.key}]': ['${x.value}'], for (final x in _amt.entries) if ((_n[x.key] ?? 0) > 0) 'amt[${x.key}]': [x.value.text.trim()]})),
        ],
      ],
      if ('${e['manage']}'.isNotEmpty) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: FilledButton.tonalIcon(onPressed: () => Native.open('${e['manage']}'), icon: const Icon(Icons.settings_outlined, size: 18), label: Text('${e['manage']}'.contains('/checkin/') ? 'Open check-in' : 'Manage'))),
          if ('${e['edit']}'.isNotEmpty) ...[const SizedBox(width: 8), Expanded(child: FilledButton.tonalIcon(onPressed: () => Native.open('${e['edit']}'), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')))],
        ]),
      ],
    ]);
  }

  Widget _ticket(Json t) {
    final id = t['id'] as int, n = _n[id] ?? 0, max = t['max'] as int? ?? 0, c = Theme.of(context).colorScheme, min = t['min'] as int? ?? 1;
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: n > 0 ? _violet : c.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${t['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), Text('${t['price']}', style: TextStyle(color: Look.priceOn(context), fontWeight: FontWeight.w600))])),
          if (max == 0) Flexible(child: Text('${t['closed']}'.isEmpty ? 'Sold out' : '${t['closed']}', style: TextStyle(color: c.onSurfaceVariant)))
          else ...[
            IconButton(tooltip: 'Fewer', onPressed: n > 0 ? () => setState(() => _n[id] = n <= min ? 0 : n - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
            Text('$n', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            IconButton(tooltip: 'More', onPressed: n < max ? () => setState(() => _n[id] = n == 0 ? min.clamp(1, max) : n + 1) : null, icon: const Icon(Icons.add_circle_outline)),
          ],
        ]),
        if ('${t['text']}'.isNotEmpty) Text('${t['text']}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
        for (final p in (t['perks'] as List? ?? [])) Row(children: [const Icon(Icons.check, size: 15, color: Color(0xFF15803D)), const SizedBox(width: 6), Expanded(child: Text('$p', style: const TextStyle(fontSize: 13)))]),
        if (t['donation'] == true && n > 0) Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: _amt.putIfAbsent(id, () => TextEditingController(text: '${(t['least'] as num? ?? 0) > 0 ? t['least'] : ''}')), keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true, labelText: 'Amount for each ticket', prefixText: '₱ '))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = _e, c = Theme.of(context).colorScheme;
    if (e.isEmpty) return Scaffold(appBar: AppBar(title: const Text('Event')), body: Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!))));
    Widget info(IconData i, String t, String s, [VoidCallback? f, String? b]) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, color: Look.on(context, _violet)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w600)), if (s.isNotEmpty) Text(s, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))])), if (f != null) TextButton(onPressed: f, child: Text(b ?? 'Open'))]));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text('${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
        IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => shareLink(context, '${e['url']}', title: '${e['title']}')),
        IconButton(tooltip: e['saved'] == true ? 'Remove from saved' : 'Save event', icon: Icon(e['saved'] == true ? Icons.bookmark : Icons.bookmark_border), onPressed: _token.isEmpty ? null : () => _save(context, e, _token, () { if (mounted) setState(() {}); })),
        PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => v == 'updates' ? Native.push(SitePage(Uri.parse('${e['url']}').path, title: '${e['title']}')) : Native.open('${e['url']}/$v'), itemBuilder: (_) => [const PopupMenuItem(value: 'updates', child: Text('Updates and all details')), if (e['list'] == true) const PopupMenuItem(value: 'people', child: Text('Who is going')), const PopupMenuItem(value: 'report', child: Text('Report event'))]),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          Stack(children: [Pic('${e['image']}', height: 230), Positioned(left: 14, top: 14, child: _Leaf(e)), if ('${e['badge'] ?? ''}'.isNotEmpty) Positioned(right: 14, top: 14, child: Badge2('${e['badge']}', Colors.black54))]),
          const SizedBox(height: 12),
          _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if ('${e['category'] ?? e['word']}'.isNotEmpty) Text('${e['category'] ?? e['word']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Look.on(context, _violet))),
            Text('${e['title']}', style: const TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            info(Icons.schedule, '${e['when_long'] ?? e['when']}', '${e['soon']}', '${e['calendar'] ?? ''}'.isEmpty ? null : () => Native.open('${e['calendar']}'), 'Add'),
            info(e['online'] == true ? Icons.videocam_outlined : Icons.place_outlined, '${e['address'] ?? e['place']}', '${e['km']}', e['lat'] == null ? null : () => Native.open('https://www.google.com/maps/search/?api=1&query=${e['lat']},${e['lng']}'), 'Map'),
            if ('${e['join'] ?? ''}'.isNotEmpty) info(Icons.link, 'Join online', '${e['notes']}', () => Native.open('${e['join']}'), 'Join'),
            if ('${e['going']}'.isNotEmpty) info(Icons.people_outline, '${e['going']}', '', e['list'] == true ? () => Native.open('${e['url']}/people') : null, 'See'),
            InkWell(onTap: '${e['host_url']}'.isEmpty ? null : () => Native.open('${e['host_url']}'), child: Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Avatar('${e['host_pic']}', 20), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Hosted by', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)), Text('${e['host']}', style: const TextStyle(fontWeight: FontWeight.w700))])), if (e['host_ok'] == true) const Icon(Icons.verified, size: 18, color: Color(0xFF1D9BF0))]))),
          ])),
          if (_full) _box(_join()) else Padding(padding: const EdgeInsets.all(20), child: Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!)))),
          if ('${e['about'] ?? ''}'.isNotEmpty) _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('About this event', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), const SizedBox(height: 8), SelectableText('${e['about']}', style: const TextStyle(height: 1.5))])),
          if ((e['photos'] as List? ?? []).isNotEmpty) ...[headline('Photos'), SizedBox(height: 130, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final (i, p) in (e['photos'] as List).indexed) Padding(padding: const EdgeInsets.only(right: 8), child: GestureDetector(onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList([for (final x in e['photos'] as List) '$x'], i))), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 180, child: Pic('$p', height: 130, parts: 2)))))])), const SizedBox(height: 12)],
          if ((e['facts'] as List? ?? []).isNotEmpty) _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final f in (e['facts'] as List).whereType<List>()) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${f[0]}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)), Text('${f[1]}', style: const TextStyle(fontWeight: FontWeight.w600))]))])),
          if (_more.isNotEmpty) ...[headline('More events'), SizedBox(height: 288, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 5), children: [for (final x in _more) EventCard(x, _token, key: ObjectKey(x), small: true)]))],
        ]),
      ),
    );
  }
}
