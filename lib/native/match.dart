import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'place.dart';
import 'talk.dart';
import 'widgets.dart';
import 'stars.dart';

const _rose = Color(0xFFE11D62), _good = Color(0xFF15803D), _star = Color(0xFF2563EB);
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Map _map(dynamic m) => m is Map ? m : const {}; // PHP sends an empty map as []
bool _yes(dynamic v) => v == true || v == 1 || v == '1';

/// GoMatch: Discover, Likes, Matches and Messages. Nothing of it is kept on the phone.
class MatchPage extends StatefulWidget {
  final int at;
  const MatchPage({super.key, this.at = 0});
  @override
  State<MatchPage> createState() => _MatchPageState();
}

class _MatchPageState extends State<MatchPage> {
  late int _tab = widget.at;
  Json _j = {}, _left = {};
  Map _n = {};
  List<Json> _cards = [];
  final _seen = <int>{};
  String? _error;
  bool _more = false, _busy = false, _boot = true, _acting = false;

  Map get _cfg => _map(_j['cfg']);
  bool get _sample => _cfg['sample'] == true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _error = null; _boot = _j.isEmpty; });
    try {
      final j = await GkApi.matchPage('discover');
      if (!mounted) return;
      setState(() { _j = j; _n = _map(j['badges']); _cards = _maps(_cfg['cards']); _left = Map<String, dynamic>.from(_map(_cfg['remaining'])); _seen.clear(); _more = !_sample; _boot = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e is GkError ? e.message : 'No connection. Tap to try again'; _boot = false; });
    }
  }

  Future<void> _refill() async {
    if (_busy || !_more || _sample || _cards.length > 3) return;
    _busy = true;
    try {
      final j = await GkApi.match('cards', {'exclude': [for (final x in _cards) x['id'], ..._seen.toList().reversed.take(60)].join(',')});
      final l = _maps(j['cards']).where((x) => !_cards.any((y) => y['id'] == x['id'])).toList();
      if (mounted) setState(() { _cards.addAll(l); _more = l.isNotEmpty; });
    } catch (_) {/* the next swipe tries again */} finally { _busy = false; }
  }

  /// True when the website took it, so the card may go.
  Future<bool> _act(Json x, String what) async {
    if (x['sample'] == true) return true;
    var note = '';
    if (what == 'superlike' && _cfg['superlike_message'] == true) {
      final t = await askText(context, 'Super Like ${x['name']}', button: 'Send', max: 200, hint: 'Add a short message (optional)');
      if (t == null || !mounted) return false;
      note = t;
    }
    try {
      final j = await GkApi.match(what, {'target': '${x['id']}', if (note.isNotEmpty) 'message': note});
      if (!mounted) return true;
      if (what == 'superlike') starBurst(context);
      setState(() => _left = Map<String, dynamic>.from(_map(j['remaining'])));
      if (j['matched'] == true) _matched(_map(j['match']));
      return true;
    } catch (e) {
      if (!mounted) return false;
      Native.say(context, e);
      return e is GkError && (e.code == 'not_available' || e.code == 'already');
    }
  }

  void _gone(Json x) { setState(() { _cards.remove(x); if (x['id'] is int) _seen.add(x['id'] as int); }); _refill(); }
  Future<void> _tap(String what) async {
    if (_cards.isEmpty || _acting) return;
    final x = _cards.first;
    _acting = true;
    HapticFeedback.selectionClick();
    try { if (await _act(x, what) && mounted && _cards.contains(x)) _gone(x); } finally { _acting = false; }
  }

  Future<void> _back() async {
    try {
      final j = await GkApi.match('rewind');
      if (mounted) setState(() => _left = Map<String, dynamic>.from(_map(j['remaining'])));
      await _load();
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  void _matched(Map m) => showDialog<void>(context: context, builder: (d) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(22, 26, 22, 8),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.favorite, color: _rose, size: 44),
          const SizedBox(height: 10),
          const Text("It's a match!", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Face('${m['photo'] ?? ''}', 48),
          const SizedBox(height: 10),
          Text('You and ${m['name']} like each other.', textAlign: TextAlign.center),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Keep looking')), FilledButton(onPressed: () { Navigator.pop(d); if (m['id'] is int) Native.push(MatchChatPage(m['id'] as int, name: '${m['name']}', photo: '${m['photo'] ?? ''}')); }, child: const Text('Say hello'))],
      ));

  Future<void> _filters() async {
    final f = await Native.push<bool>(_FiltersPage(_cfg));
    if (f == true) _load();
  }

  Future<void> _open(Json x) async {
    final a = await Native.push<String>(PersonPage(x, reasons: _map(_cfg['reasons'])));
    if (a == null || !mounted) return;
    if (a == 'gone' || await _act(x, a)) { if (mounted) _gone(x); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text('${_j['title'] ?? 'GoMatch'}'), actions: [
          IconButton(tooltip: 'My dating profile', icon: const Icon(Icons.account_circle_outlined), onPressed: () => Native.push(const MatchProfilePage()).then((_) { if (mounted) _load(); })),
          IconButton(tooltip: 'Privacy & safety', icon: const Icon(Icons.shield_outlined), onPressed: () => Native.push(const MatchSafetyPage()).then((_) { if (mounted) _load(); })),
          if (_j['premium'] == true && !StoreRules.isBlocked(Uri(path: '/gomatch/premium'))) IconButton(tooltip: 'Premium', icon: const Icon(Icons.workspace_premium_outlined), onPressed: () => Native.openWeb('${AppConfig.site}/gomatch/premium')),
        ]),
        body: _boot
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _j.isEmpty
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center))))
                : Column(children: [
                    TopTabs([('Discover', 0), ('Likes', _num('likes')), ('Matches', _num('matches')), ('Messages', _num('chat'))], _tab, (i) => setState(() { _tab = i; if (i == 2) _n = {..._n, 'matches': 0}; })),
                    Expanded(child: switch (_tab) { 0 => _discover(context), 1 => LikesList(_j, key: const ValueKey('likes')), 2 => const MatchesList(key: ValueKey('matches')), _ => const ThreadsList(key: ValueKey('chats')) }),
                  ]),
      );

  int _num(String k) => _n[k] is int ? _n[k] as int : 0;

  Widget _discover(BuildContext context) {
    final st = '${_cfg['state']}', status = '${_j['status']}', c = Theme.of(context).colorScheme;
    Widget go(String t, String s, String b, VoidCallback f) => ListView(children: [Nothing(icon: Icons.favorite_outline, title: t, text: s, button: b, onTap: f)]);
    void mine() => Native.push(const MatchProfilePage()).then((_) { if (mounted) _load(); });
    if (st != 'ready' && !_sample) {
      if (status == 'paused') return go('Your dating profile is paused', 'Nobody new sees you while it is paused.', 'Show my profile again', () async { try { await GkApi.match('resume'); _load(); } catch (e) { if (context.mounted) Native.say(context, e); } });
      if (status == 'suspended') return go('Your dating profile is suspended', 'Open Privacy & safety to see why and to ask for a second look.', 'Privacy & safety', () => Native.push(const MatchSafetyPage()));
      return go(st == 'no_profile' ? 'Meet someone new' : 'Finish your dating profile', 'Add your photos and a few words about you. Your GoKonek friends do not see you here unless you allow it.', st == 'no_profile' ? 'Set up my profile' : 'Continue', mine);
    }
    return Column(children: [
      if (_sample) Material(color: c.secondaryContainer, child: InkWell(onTap: mine, child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 8, 8), child: Row(children: [Expanded(child: Text('Sample people. Finish your profile to see real members.', style: TextStyle(fontSize: 13, color: c.onSecondaryContainer))), const Icon(Icons.chevron_right)])))),
      Expanded(
        child: _cards.isEmpty
            ? ListView(children: [
                Nothing(icon: Icons.travel_explore, title: 'No one new right now', text: 'Come back later, or change your filters to see more people.', button: 'Change filters', onTap: _filters),
                Center(child: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Look again'))),
              ])
            : Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                child: Stack(children: [
                  if (_cards.length > 1) Positioned.fill(child: IgnorePointer(child: _Card(_cards[1], key: ValueKey('b${_cards[1]['id']}')))),
                  Positioned.fill(
                    child: Dismissible(
                      key: ValueKey(_cards.first['id']),
                      background: const _Mark(Icons.favorite, _good, Alignment.centerLeft),
                      secondaryBackground: const _Mark(Icons.close, _rose, Alignment.centerRight),
                      confirmDismiss: (d) => _act(_cards.first, d == DismissDirection.startToEnd ? 'like' : 'pass'),
                      onDismissed: (_) => _gone(_cards.first),
                      child: _Card(_cards.first, onOpen: () => _open(_cards.first)),
                    ),
                  ),
                ]),
              ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Round('Go back one', Icons.replay, const Color(0xFFB45309), 48, _sample ? null : _back),
            _Round('Pass', Icons.close, _rose, 60, _cards.isEmpty ? null : () => _tap('pass')),
            _Round('Super Like (${_left['superlikes'] ?? 0} left)', Icons.star, _star, 48, _cards.isEmpty ? null : () => _tap('superlike')),
            _Round('Like', Icons.favorite, _good, 60, _cards.isEmpty ? null : () => _tap('like')),
            _Round('Filters', Icons.tune, c.onSurfaceVariant, 48, _filters),
          ]),
        ),
      ),
    ]);
  }
}

class _Mark extends StatelessWidget {
  final IconData i;
  final Color c;
  final Alignment at;
  const _Mark(this.i, this.c, this.at);
  @override
  Widget build(BuildContext context) => Align(alignment: at, child: Padding(padding: const EdgeInsets.all(20), child: CircleAvatar(radius: 34, backgroundColor: c, child: Icon(i, size: 38, color: Colors.white))));
}

class _Round extends StatelessWidget {
  final String tip;
  final IconData i;
  final Color c;
  final double s;
  final VoidCallback? onTap;
  const _Round(this.tip, this.i, this.c, this.s, this.onTap);
  @override
  Widget build(BuildContext context) => IconButton(tooltip: tip, onPressed: onTap, icon: Icon(i, size: s * .5), style: IconButton.styleFrom(foregroundColor: Look.on(context, c), backgroundColor: Theme.of(context).colorScheme.surface, fixedSize: Size(s, s), elevation: 3, shadowColor: const Color(0x441B2547)));
}

/// A round face from a private photo.
class Face extends StatelessWidget {
  final String url;
  final double r;
  const Face(this.url, this.r, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = PassPic.of(url, r > 30 ? 320 : 160);
    return CircleAvatar(radius: r, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest, foregroundImage: p, onForegroundImageError: p == null ? null : (_, __) {}, child: Icon(Icons.person, size: r, color: Theme.of(context).colorScheme.onSurfaceVariant));
  }
}

String _name(Json x) => '${x['name']}${x['age'] == null ? '' : ', ${x['age']}'}';
String _where(Json x) => [x['city'], x['distance']].where((v) => v != null && '$v'.isNotEmpty).join(' · ');

class _Card extends StatefulWidget {
  final Json x;
  final VoidCallback? onOpen;
  const _Card(this.x, {super.key, this.onOpen});
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  int _i = 0;
  @override
  void didUpdateWidget(_Card o) { super.didUpdateWidget(o); if (o.x['id'] != widget.x['id']) _i = 0; }
  @override
  Widget build(BuildContext context) {
    final x = widget.x, ph = [for (final p in (x['photos'] as List? ?? [])) '$p'], ints = _maps(x['interests']);
    if (_i >= ph.length) _i = 0;
    return Container(
      decoration: Look.card(context, r: 20),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        if (ph.isNotEmpty) PassPic(ph[_i], height: double.infinity),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xD9000000)]))),
        Row(children: [
          Expanded(child: Semantics(label: 'Previous photo', button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () { if (_i > 0) setState(() => _i--); }))),
          Expanded(child: Semantics(label: 'Next photo', button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () { if (_i < ph.length - 1) setState(() => _i++); }))),
        ]),
        if (ph.length > 1) Positioned(top: 8, left: 12, right: 12, child: Row(children: [for (var i = 0; i < ph.length; i++) Expanded(child: Container(height: 3.5, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: i == _i ? Colors.white : Colors.white38, borderRadius: BorderRadius.circular(2))))])),
        if (x['sample'] == true) const Positioned(top: 20, left: 14, child: Badge2('Sample', Color(0xFF6D28D9))),
        Positioned(
          left: 16, right: 8, bottom: 14,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: IgnorePointer(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(_name(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800))),
                if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.verified, color: Color(0xFF60A5FA), size: 21)),
                if (x['active_recently'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: CircleAvatar(radius: 5, backgroundColor: Color(0xFF4ADE80))),
              ]),
              if (_where(x).isNotEmpty) _white(Icons.place_outlined, _where(x)),
              if ('${x['intention'] ?? ''}'.isNotEmpty) _white(Icons.favorite_outline, '${x['intention']}'),
              if (ints.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final i in ints.take(4)) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: i['shared'] == true ? _rose : Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text('${i['label']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)))])),
            ]))),
            if (widget.onOpen != null) IconButton(tooltip: 'About ${x['name']}', onPressed: widget.onOpen, icon: const Icon(Icons.info, color: Colors.white, size: 30)),
          ]),
        ),
      ]),
    );
  }

  Widget _white(IconData i, String t) => Padding(padding: const EdgeInsets.only(top: 3), child: Row(children: [Icon(i, color: Colors.white, size: 15), const SizedBox(width: 5), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13.5)))]));
}

/// Report with a reason. True when it was sent.
Future<bool> _report(BuildContext context, Map reasons, String action, Map<String, String> who) async {
  final r = await chooseOne(context, 'Why are you reporting this?', [for (final e in reasons.entries) ['${e.key}', '${e.value}']], '');
  if (r == null || !context.mounted) return false;
  final t = await askText(context, 'Tell us more (optional)', button: 'Send report', max: 1000);
  if (t == null || !context.mounted) return false;
  try {
    final j = await GkApi.match(action, {...who, 'reason': r, 'details': t});
    if (context.mounted) Native.say(context, '${j['message'] ?? 'Report sent.'}');
    return true;
  } catch (e) {
    if (context.mounted) Native.say(context, e);
    return false;
  }
}

/// Everything a member wrote about themself. Answers like, pass, superlike or gone (reported or blocked).
class PersonPage extends StatelessWidget {
  final Json x;
  final Map reasons;
  final bool choose;
  const PersonPage(this.x, {super.key, this.reasons = const {}, this.choose = true});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, ph = [for (final p in (x['photos'] as List? ?? [])) '$p'], sample = x['sample'] == true;
    Widget box(Widget w) => Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), padding: const EdgeInsets.all(16), decoration: Look.card(context), child: w);
    Widget row(IconData i, String t) => Padding(padding: const EdgeInsets.only(top: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, size: 18, color: c.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text(t))]));
    Widget photo(String p) => Container(margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: AspectRatio(aspectRatio: 4 / 5, child: PassPic(p, height: double.infinity)));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text('${x['name']}'), actions: [
        if (!sample && reasons.isNotEmpty) PopupMenuButton<String>(tooltip: 'More', onSelected: (v) async {
          if (v == 'report') { if (await _report(context, reasons, 'report', {'target': '${x['id']}'}) && context.mounted) Navigator.of(context).pop('gone'); return; }
          if (!await sure(context, 'Block ${x['name']}?', 'Block', text: 'You will not see each other anywhere on GoKonek.') || !context.mounted) return;
          try { await GkApi.match('block', {'target': '${x['id']}'}); if (context.mounted) Navigator.of(context).pop('gone'); } catch (e) { if (context.mounted) Native.say(context, e); }
        }, itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('Report')), PopupMenuItem(value: 'block', child: Text('Block'))]),
      ]),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        if (ph.isNotEmpty) photo(ph.first),
        box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Flexible(child: Text(_name(x), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))), if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.verified, color: Color(0xFF1D9BF0), size: 20))]),
          if (_where(x).isNotEmpty) row(Icons.place_outlined, _where(x)),
          if ('${x['intention'] ?? ''}'.isNotEmpty) row(Icons.favorite_outline, 'Looking for: ${x['intention']}'),
          if ('${x['bio'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('${x['bio']}', style: const TextStyle(fontSize: 15.5, height: 1.45))),
        ])),
        for (final p in _maps(x['prompts'])) box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p['q']}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)), const SizedBox(height: 4), Text('${p['a']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.35))])),
        if (_maps(x['interests']).isNotEmpty) box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Interests', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final i in _maps(x['interests'])) Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: i['shared'] == true ? _rose : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)), child: Text('${i['label']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: i['shared'] == true ? Colors.white : c.onSurface)))]),
          if (_maps(x['interests']).any((i) => i['shared'] == true)) Padding(padding: const EdgeInsets.only(top: 8), child: Text('The pink ones are yours too.', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
        ])),
        for (final p in ph.skip(1)) photo(p),
      ]),
      bottomNavigationBar: !choose ? null : Material(color: c.surface, elevation: 8, child: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _Round('Pass', Icons.close, _rose, 56, () => Navigator.of(context).pop('pass')),
        _Round('Super Like', Icons.star, _star, 48, () => Navigator.of(context).pop('superlike')),
        _Round('Like', Icons.favorite, _good, 56, () => Navigator.of(context).pop('like')),
      ])))),
    );
  }
}

/// A list the website gives in parts.
class _Lot extends StatefulWidget {
  final String action;
  final Widget Function(BuildContext, Json, VoidCallback again) item;
  final Widget Function(Json first) none;
  final int columns;
  const _Lot(this.action, {super.key, required this.item, required this.none, this.columns = 2});
  @override
  State<_Lot> createState() => _LotState();
}

class _LotState extends State<_Lot> {
  List<Json> _l = [];
  Json _first = {};
  bool _busy = false, _more = false, _done = false;
  String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load([bool next = false]) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final j = await GkApi.match(widget.action, {if (next) 'offset': '${_l.length}'});
      if (!mounted) return;
      setState(() { if (!next) { _l = []; _first = j; } _l.addAll(_maps(j['items'])); _more = j['more'] == true; _done = true; });
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
    if (mounted) setState(() => _busy = false);
  }
  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
          if (_done && _l.isEmpty) SliverToBoxAdapter(child: widget.none(_first)),
          if (widget.columns == 1) SliverList.builder(itemCount: _l.length, itemBuilder: (c, i) => widget.item(c, _l[i], _load))
          else SliverPadding(padding: const EdgeInsets.all(10), sliver: SliverGrid.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .74), itemCount: _l.length, itemBuilder: (c, i) => widget.item(c, _l[i], _load))),
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(20), child: Center(child: _error != null ? TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)) : _busy ? const CircularProgressIndicator() : _more ? OutlinedButton(onPressed: () => _load(true), child: const Text('Show more')) : const SizedBox()))),
        ]),
      );
}

/// A photo with a name on it.
class _Tile extends StatelessWidget {
  final Json x;
  final VoidCallback onTap;
  final Widget? corner;
  const _Tile(this.x, this.onTap, {this.corner});
  @override
  Widget build(BuildContext context) {
    final ph = x['photos'] as List? ?? [];
    return Material(
      borderRadius: BorderRadius.circular(16), clipBehavior: Clip.antiAlias, color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: InkWell(onTap: onTap, child: Stack(fit: StackFit.expand, children: [
        if (ph.isNotEmpty) PassPic('${ph.first}', height: double.infinity, parts: 2),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xCC000000)]))),
        Positioned(left: 10, right: 10, bottom: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_name(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          if (_where(x).isNotEmpty) Text(_where(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ])),
        if (x['like_type'] == 'superlike') const Positioned(left: 8, top: 8, child: CircleAvatar(radius: 14, backgroundColor: _star, child: Icon(Icons.star, size: 17, color: Colors.white))),
        if (x['is_new'] == true) const Positioned(left: 8, top: 8, child: Badge2('New', _rose)),
        if (corner != null) Positioned(right: 0, top: 0, child: corner!),
      ])),
    );
  }
}

class LikesList extends StatefulWidget {
  final Json page;
  const LikesList(this.page, {super.key});
  @override
  State<LikesList> createState() => _LikesListState();
}

class _LikesListState extends State<LikesList> {
  bool _sent = false;
  Map get _reasons => _map(_map(widget.page['cfg'])['reasons']);

  Future<void> _open(BuildContext context, Json x, VoidCallback again) async {
    final a = await Native.push<String>(PersonPage(x, reasons: _reasons, choose: !_sent));
    if (a == null) return;
    if (a != 'gone') {
      try {
        final j = await GkApi.match(a, {'target': '${x['id']}'});
        if (j['matched'] == true) { final m = _map(j['match']); if (m['id'] is int) Native.push(MatchChatPage(m['id'] as int, name: '${m['name']}', photo: '${m['photo'] ?? ''}')); }
      } catch (e) { if (context.mounted) Native.say(context, e); }
    }
    again();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Pills([('Liked you', !_sent, () => setState(() => _sent = false)), ('You liked', _sent, () => setState(() => _sent = true))]),
        Expanded(child: _sent
            ? _Lot('likes_sent', key: const ValueKey('sent'),
                none: (_) => const Nothing(icon: Icons.favorite_outline, title: 'No open likes', text: 'People you like will wait here until they answer.'),
                item: (context, x, again) => _Tile(x, () => _open(context, x, again), corner: IconButton(tooltip: 'Take back this like', icon: const CircleAvatar(radius: 14, backgroundColor: Color(0x99000000), child: Icon(Icons.close, size: 17, color: Colors.white)), onPressed: () async {
                  if (!await sure(context, 'Take back your like?', 'Take back')) return;
                  try { await GkApi.match('unlike', {'target': '${x['id']}'}); again(); } catch (e) { if (context.mounted) Native.say(context, e); }
                })))
            : _Lot('likes_received', key: const ValueKey('got'),
                none: (f) {
                  final n = f['total'] as int? ?? 0;
                  if (n == 0) return const Nothing(icon: Icons.favorite_outline, title: 'No likes yet', text: 'More photos and a few words about you help people notice you.');
                  return Nothing(icon: Icons.lock_outline, title: '$n ${n == 1 ? 'person likes' : 'people like'} you', text: 'You match with them when you like them in Discover.${widget.page['premium'] == true ? ' Premium members see who they are.' : ''}', button: widget.page['premium'] == true ? 'See Premium' : null, onTap: () => Native.openWeb('${AppConfig.site}/gomatch/premium'));
                },
                item: (context, x, again) => _Tile(x, () => _open(context, x, again)))),
      ]);
}

class MatchesList extends StatefulWidget {
  const MatchesList({super.key});
  @override
  State<MatchesList> createState() => _MatchesListState();
}

class _MatchesListState extends State<MatchesList> {
  @override
  void initState() { super.initState(); Future.delayed(const Duration(seconds: 2), () { if (mounted) GkApi.match('matches_seen').then((_) {}, onError: (_) {}); }); }
  @override
  Widget build(BuildContext context) => _Lot('matches_list',
        none: (_) => const Nothing(icon: Icons.favorite, title: 'No matches yet', text: 'When you and someone like each other, they show here.'),
        item: (context, x, again) => _Tile(x, () => Native.push(MatchChatPage(x['match_id'] as int, name: '${x['name']}', photo: '${(x['photos'] as List? ?? ['']).firstOrNull ?? ''}')).then((_) => again()),
            corner: PopupMenuButton<String>(tooltip: 'More', icon: const CircleAvatar(radius: 14, backgroundColor: Color(0x99000000), child: Icon(Icons.more_horiz, size: 18, color: Colors.white)), onSelected: (v) async {
              if (v == 'see') { Native.push(PersonPage(x, choose: false)); return; }
              if (!await sure(context, 'Unmatch ${x['name']}?', 'Unmatch', text: 'Your chat closes for both of you.')) return;
              try { await GkApi.match('unmatch', {'match': '${x['match_id']}'}); again(); } catch (e) { if (context.mounted) Native.say(context, e); }
            }, itemBuilder: (_) => const [PopupMenuItem(value: 'see', child: Text('See profile')), PopupMenuItem(value: 'un', child: Text('Unmatch'))])));
}

class ThreadsList extends StatelessWidget {
  const ThreadsList({super.key});
  @override
  Widget build(BuildContext context) => _Lot('chat_threads', columns: 1,
        none: (_) => const Nothing(icon: Icons.chat_bubble_outline, title: 'No messages yet', text: 'You can write to someone after you match.'),
        item: (context, x, again) {
          final c = Theme.of(context).colorScheme, n = x['unread'] as int? ?? 0, k = '${x['last_kind']}';
          final last = x['new_match'] == true ? 'New match. Say hello!' : '${x['last_mine'] == true ? 'You: ' : ''}${k == 'photo' ? 'Photo' : k == 'hidden' ? 'Hidden message' : x['last']}';
          return Material(color: c.surface, child: ListTile(
            leading: Face('${x['photo'] ?? ''}', 25),
            title: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w600)),
            subtitle: Text(last, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: n > 0 ? FontWeight.w700 : null, color: x['new_match'] == true ? Look.on(context, _rose) : null)),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(ago(since(x['at'])), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)), if (n > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Badge(backgroundColor: _rose, label: Text('$n')))]),
            onTap: () => Native.push(MatchChatPage(x['match_id'] as int, name: '${x['name']}', photo: '${x['photo'] ?? ''}')).then((_) => again()),
          ));
        });
}

/// A GoMatch conversation. New messages are looked for every few seconds while it is on the screen.
class MatchChatPage extends StatefulWidget {
  final int match;
  final String name, photo;
  const MatchChatPage(this.match, {super.key, this.name = '', this.photo = ''});
  @override
  State<MatchChatPage> createState() => _MatchChatPageState();
}

class _MatchChatPageState extends State<MatchChatPage> with WidgetsBindingObserver {
  final _t = TextEditingController();
  List<Json> _m = [];
  Json _peer = {}, _gate = {}, _cfg = {};
  bool _more = false, _busy = false, _done = false, _sending = false;
  int _seen = 0;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
    Talk.now.check(); // opened from "is calling you"
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.resumed) _load(); }
  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); _tick?.cancel(); _t.dispose(); super.dispose(); }

  Future<void> _start() async {
    await _load();
    try { final j = await GkApi.matchPage('chat'); if (mounted) setState(() => _cfg = Map<String, dynamic>.from(_map(j['cfg']))); } catch (_) {}
  }

  Future<void> _load() async {
    final life = WidgetsBinding.instance.lifecycleState;
    if (_busy || !mounted || (life != null && life != AppLifecycleState.resumed)) return;
    if (_done && (ModalRoute.of(context)?.isCurrent == false || Native.front.value == -2)) return;
    _busy = true;
    try {
      final last = _m.isEmpty ? 0 : _m.last['id'] as int;
      final j = await GkApi.match('chat_messages', {'match': '${widget.match}', if (last > 0) 'after': '$last', if (!_done) 'peer': '1'});
      if (!mounted) return;
      setState(() {
        final have = {for (final x in _m) x['id']};
        _m.addAll(_maps(j['items']).where((x) => have.add(x['id'])));
        if (last == 0) _more = j['more'] == true;
        _seen = j['seen_upto'] as int? ?? 0;
        _gate = Map<String, dynamic>.from(_map(j['gate']));
        if (j['peer'] is Map) _peer = Map<String, dynamic>.from(j['peer'] as Map);
        _done = true; _error = null;
      });
    } catch (e) { if (mounted && !_done) setState(() => _error = e is GkError ? e.message : 'No connection. Trying again…'); } finally { _busy = false; }
  }

  /// The website decides who may call; it says why when it is not possible.
  void _call(bool video) {
    final c = _map(_map(_cfg['calls'])['can']);
    if (c['can'] == false) return Native.say(context, '${c['text'] ?? ''}'.isNotEmpty ? '${c['text']}' : const {'premium': 'Calls are a GoMatch Premium feature.', 'minutes': 'You used all your call minutes for this month.', 'site': 'Calls are paused until next month. You can still chat.'}[c['why']] ?? 'Calls are not available right now.');
    Talk.now.callMatch(context, widget.match, '${_peer['name'] ?? widget.name}', '${_peer['photo'] ?? widget.photo}', video);
  }

  Future<void> _older() async {
    try {
      final j = await GkApi.match('chat_messages', {'match': '${widget.match}', 'before': '${_m.first['id']}'});
      if (mounted) setState(() { _m = [..._maps(j['items']), ..._m]; _more = j['more'] == true; });
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  void _add(Json j) { final m = Map<String, dynamic>.from(_map(j['message'])); setState(() { if (m['id'] != null && !_m.any((x) => x['id'] == m['id'])) _m.add(m); if (m['gate'] is Map) _gate = Map<String, dynamic>.from(m['gate'] as Map); }); }

  Future<void> _send([bool confirm = false]) async {
    final text = _t.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    var ask = false;
    try {
      final j = await GkApi.match('chat_send', {'match': '${widget.match}', 'body': text, if (confirm) 'confirm': '1'});
      if (!mounted) return;
      _t.clear();
      _add(j);
    } catch (e) {
      if (mounted && e is GkError && e.code == 'are_you_sure') { ask = true; } else if (mounted) { Native.say(context, e); }
    }
    if (mounted) setState(() => _sending = false);
    if (ask && mounted && await sure(context, 'Send this message?', 'Send anyway', text: 'It may be hurtful to them.')) await _send(true);
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (x == null || !mounted) return;
    setState(() => _sending = true);
    try { final j = await GkApi.match('chat_photo', {'match': '${widget.match}'}, ('photo', x.path)); if (mounted) _add(j); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _menu(String v) async {
    final id = {'match': '${widget.match}'}, name = '${_peer['name'] ?? widget.name}';
    try {
      switch (v) {
        case 'see': if (_peer['card'] is Map) Native.push(PersonPage(Map<String, dynamic>.from(_peer['card'] as Map), choose: false));
        case 'report': await _report(context, _map(_cfg['reasons']), 'chat_report', id);
        case 'block':
          if (!await sure(context, 'Block $name?', 'Block', text: 'You will not see each other anywhere on GoKonek.')) return;
          await GkApi.match('chat_block', id);
          if (mounted) Navigator.of(context).pop();
        case 'un':
          if (!await sure(context, 'Unmatch $name?', 'Unmatch', text: 'This chat closes for both of you.')) return;
          await GkApi.match('chat_unmatch', id);
          if (mounted) Navigator.of(context).pop();
      }
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, l = _m.reversed.toList(), can = _gate['can'] != false;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(onTap: () => _menu('see'), child: Row(children: [Face('${_peer['photo'] ?? widget.photo}', 18), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${_peer['name'] ?? (widget.name.isEmpty ? 'GoMatch' : widget.name)}', maxLines: 1, overflow: TextOverflow.ellipsis), if (_peer['paused'] == true) Text('Taking a break', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.onSurfaceVariant))]))])),
        actions: [
          if (_cfg['calls'] is Map) IconButton(tooltip: 'Call', icon: const Icon(Icons.call_outlined), onPressed: () => _call(false)),
          if (_map(_cfg['calls'])['video'] == true) IconButton(tooltip: 'Video call', icon: const Icon(Icons.videocam_outlined), onPressed: () => _call(true)),
          PopupMenuButton<String>(tooltip: 'More', onSelected: _menu, itemBuilder: (_) => [
          if (_peer['card'] is Map) const PopupMenuItem(value: 'see', child: Text('See profile')),
          if (_cfg.isNotEmpty) const PopupMenuItem(value: 'report', child: Text('Report')),
          const PopupMenuItem(value: 'block', child: Text('Block')),
          const PopupMenuItem(value: 'un', child: Text('Unmatch')),
        ])],
      ),
      body: Column(children: [
        Expanded(child: !_done && _m.isEmpty
            ? Center(child: _error == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
            : ListView.builder(reverse: true, padding: const EdgeInsets.all(12), itemCount: l.length + 1, itemBuilder: (_, i) {
                if (i == l.length) return Padding(padding: const EdgeInsets.all(14), child: Column(children: [if (_more) OutlinedButton(onPressed: _older, child: const Text('Older messages')) else Text('You matched${_peer['matched_at'] == null ? '' : ' ${ago(since(_peer['matched_at']))} ago'}'.replaceFirst('Just now ago', 'just now'), style: TextStyle(color: c.onSurfaceVariant)), const SizedBox(height: 6), Text('Stay safe: never send money to someone you have not met.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))]));
                return _bubble(context, l[i], i == 0);
              })),
        Material(color: c.surface, elevation: 6, child: SafeArea(top: false, child: !can
            ? Padding(padding: const EdgeInsets.all(16), child: Row(children: [Icon(Icons.schedule, color: c.onSurfaceVariant), const SizedBox(width: 10), Expanded(child: Text('${_gate['text']}'))]))
            : Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 6), child: Row(children: [
                if (_cfg['photos'] is Map) IconButton(tooltip: 'Send a photo', icon: Icon(Icons.photo_outlined, color: c.primary), onPressed: _sending ? null : _photo) else const SizedBox(width: 8),
                Expanded(child: TextField(controller: _t, minLines: 1, maxLines: 5, maxLength: _cfg['max'] as int? ?? 1000, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(isDense: true, hintText: 'Message', filled: true, suffixIcon: IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined), onPressed: () => pickEmoji(context, _t)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                IconButton(tooltip: 'Send', icon: _sending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.send, color: c.primary), onPressed: _sending ? null : () => _send()),
              ])))),
      ]),
    );
  }

  Widget _bubble(BuildContext context, Json m, bool last) {
    final c = Theme.of(context).colorScheme, me = m['mine'] == true, img = '${m['img'] ?? ''}', hid = m['hidden'] == true;
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78), child: Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        if (img.isNotEmpty) GestureDetector(onTap: () => showDialog<void>(context: context, useSafeArea: false, builder: (d) => Dialog.fullscreen(backgroundColor: Colors.black, child: Stack(children: [Positioned.fill(child: InteractiveViewer(child: Image(image: PassPic.of(img, 1440)!, fit: BoxFit.contain))), SafeArea(child: IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(d)))]))), child: ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 220, height: 260, child: PassPic(img, height: 260, parts: 2))))
        else GestureDetector(
          onTap: hid ? () => setState(() => m['hidden'] = false) : null,
          onLongPress: hid ? null : () async { await Clipboard.setData(ClipboardData(text: '${m['body']}')); if (context.mounted) Native.say(context, 'Copied'); },
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: me ? AppConfig.brand : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)), child: Text(hid ? 'Hidden message. Tap to show' : '${m['body']}', style: TextStyle(fontSize: 15.5, height: 1.3, fontStyle: hid ? FontStyle.italic : null, color: me ? Colors.white : c.onSurface))),
        ),
        if (m['warn'] == true) Padding(padding: const EdgeInsets.only(top: 3), child: Text('Be careful. This message talks about money.', style: TextStyle(fontSize: 12, color: c.error))),
        if (last && me && (m['id'] as int? ?? 0) <= _seen) Text('Seen', style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant)),
      ]))),
    );
  }
}

Widget _title(String t, [String s = '']) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)), if (s.isNotEmpty) Text(s, style: const TextStyle(fontSize: 13))]));
Widget _block(BuildContext c, List<Widget> l) => Container(margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), padding: const EdgeInsets.all(16), decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l)));
Widget _chips(Map opts, Set<String> on, VoidCallback changed, {bool one = false, int max = 99}) => Wrap(spacing: 8, runSpacing: 4, children: [
      for (final e in opts.entries) FilterChip(label: Text('${e.value}'), selected: on.contains('${e.key}'), labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on.contains('${e.key}') ? Colors.white : null), selectedColor: Look.blue, onSelected: (v) { if (v) { if (one) on.clear(); if (on.length >= max) return; on.add('${e.key}'); } else if (!one) { on.remove('${e.key}'); } changed(); }),
    ]);

/// Who to show in Discover.
class _FiltersPage extends StatefulWidget {
  final Map cfg;
  const _FiltersPage(this.cfg);
  @override
  State<_FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<_FiltersPage> {
  late final Map f = _map(widget.cfg['filters']), r = _map(widget.cfg['filter_rules']);
  late final double _least = (f['min_allowed'] as int? ?? 18).toDouble();
  late RangeValues _age = RangeValues((f['age_min'] as int? ?? 18).toDouble().clamp(_least, 99), (f['age_max'] as int? ?? 60).toDouble().clamp(_least, 99));
  late final Set<String> _g = {for (final x in f['genders'] as List? ?? []) '$x'}, _i = {for (final x in f['intentions'] as List? ?? []) '$x'}, _t = {for (final x in f['interests'] as List? ?? []) '$x'};
  late final _city = TextEditingController(text: '${f['city'] ?? ''}');
  late bool _ok = f['verified_only'] == true;
  late String _km = '${f['max_km'] ?? 0}', _days = '${f['active_days'] ?? 0}';
  bool _busy = false;
  @override
  void dispose() { _city.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await GkApi.match('filters', {'age_min': '${_age.start.round()}', 'age_max': '${_age.end.round()}', 'genders': _g.join(','), 'intentions': _i.join(','), 'verified_only': _ok ? '1' : '0', 'city': _city.text.trim(), 'max_km': _km, 'active_days': _days, 'interests': _t.join(',')});
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) { if (mounted) { Native.say(context, e); setState(() => _busy = false); } }
  }

  @override
  Widget build(BuildContext context) {
    void up() => setState(() {});
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Filters')),
      body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        _block(context, [_title('Age: ${_age.start.round()} to ${_age.end.round()}'), RangeSlider(values: _age, min: _least, max: 99, divisions: (99 - _least).round(), labels: RangeLabels('${_age.start.round()}', '${_age.end.round()}'), onChanged: (v) => setState(() => _age = v))]),
        _block(context, [_title('Show me', 'Choose none to see everyone.'), _chips(_map(widget.cfg['genders']), _g, up)]),
        _block(context, [_title('Looking for'), _chips(_map(widget.cfg['intentions']), _i, up)]),
        _block(context, [
          _title('Where'),
          TextField(controller: _city, decoration: const InputDecoration(labelText: 'City', hintText: 'Any city')),
          if (r['distance'] == true) ...[const SizedBox(height: 14), if (r['has_location'] == true) _pick({for (final d in r['distances'] as List? ?? []) '$d': d == 0 ? 'Any distance' : 'Within $d km'}, _km, (v) => setState(() => _km = v)) else const Text('Add your location in My dating profile to filter by distance.', style: TextStyle(fontSize: 13))],
        ]),
        if (r['active'] == true) _block(context, [_title('Active'), _pick({for (final d in r['active_days'] as List? ?? []) '$d': d == 0 ? 'Any time' : d == 1 ? 'Today' : 'Last $d days'}, _days, (v) => setState(() => _days = v))]),
        if (r['interests'] == true) _block(context, [_title('Interests', 'Up to ${r['max_interests'] ?? 10}'), _chips({for (final x in _maps(widget.cfg['interest_list'])) '${x['id']}': x['label']}, _t, up, max: r['max_interests'] as int? ?? 10)]),
        _block(context, [SwitchListTile(contentPadding: EdgeInsets.zero, value: _ok, onChanged: (v) => setState(() => _ok = v), title: const Text('Verified members only'))]),
      ]),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: FilledButton(onPressed: _busy ? null : _save, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Saving…' : 'Show people'))))),
    );
  }

  Widget _pick(Map o, String now, ValueChanged<String> f) => Wrap(spacing: 8, runSpacing: 4, children: [for (final e in o.entries) ChoiceChip(label: Text('${e.value}'), selected: '${e.key}' == now, onSelected: (_) => f('${e.key}'))]);
}

/// My dating profile: photos, basics, about me. New members do it from top to bottom.
class MatchProfilePage extends StatefulWidget {
  const MatchProfilePage({super.key});
  @override
  State<MatchProfilePage> createState() => _MatchProfilePageState();
}

class _MatchProfilePageState extends State<MatchProfilePage> {
  Map _c = {}, _s = {};
  final _name = TextEditingController(), _city = TextEditingController(), _bio = TextEditingController();
  final _ans = <String, TextEditingController>{};
  Set<String> _gender = {}, _want = {}, _ints = {};
  String _birth = '';
  (double, double)? _at;
  bool _clear = false;
  String _busy = '';
  String? _error;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _name.dispose(); _city.dispose(); _bio.dispose(); for (final t in _ans.values) { t.dispose(); } super.dispose(); }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.matchPage('profile');
      if (!mounted) return;
      _c = _map(j['cfg']);
      _fill(_map(_c['state']));
      setState(() {});
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  void _fill(Map s) {
    _s = s;
    final b = _map(s['basics']), a = _map(s['about']);
    _name.text = '${b['display_name'] ?? ''}'; _city.text = '${b['city'] ?? ''}'; _bio.text = '${a['bio'] ?? ''}';
    _birth = '${b['birthdate'] ?? ''}';
    _gender = {if ((b['gender_id'] as int? ?? 0) > 0) '${b['gender_id']}'};
    _want = {if ('${b['intention'] ?? ''}'.isNotEmpty) '${b['intention']}'};
    _ints = {for (final x in a['interests'] as List? ?? []) '$x'};
    final p = _map(a['prompts']);
    for (final t in _ans.values) { t.dispose(); }
    _ans.clear();
    p.forEach((k, v) => _ans['$k'] = TextEditingController(text: '$v'));
  }

  Future<void> _do(String what, Future<Json> Function() f, {bool fill = false}) async {
    setState(() => _busy = what);
    try {
      final j = await f();
      if (!mounted) return;
      if (j['state'] is Map) { if (fill) { _fill(j['state'] as Map); } else { _s = j['state'] as Map; } }
      if ('${j['message'] ?? ''}'.isNotEmpty) Native.say(context, '${j['message']}');
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = '');
  }

  Future<void> _basics() async {
    await _do('basics', () => GkApi.match('profile_basics', {'display_name': _name.text.trim(), 'birthdate': _birth, 'gender_id': _gender.firstOrNull ?? '0', 'intention': _want.firstOrNull ?? '', 'city': _city.text.trim(), if (_at != null) 'lat': '${_at!.$1}', if (_at != null) 'lng': '${_at!.$2}', if (_clear) 'clear_location': '1'}));
    _at = null; _clear = false;
  }

  Future<void> _addPhoto() async {
    final from = await showModalBottomSheet<ImageSource>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)), ListTile(leading: const Icon(Icons.photo_outlined), title: const Text('Choose from the phone'), onTap: () => Navigator.pop(c, ImageSource.gallery))])));
    if (from == null) return;
    final x = await ImagePicker().pickImage(source: from, maxWidth: 1600, maxHeight: 2000, imageQuality: 88);
    if (x != null && mounted) await _do('photos', () => GkApi.match('photo_add', const {}, ('photo', x.path)));
  }

  Future<void> _photoMenu(Json p, List<Json> all) async {
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if ('${p['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.all(14), child: Text('Not approved: ${p['note']}')),
      if (all.first['id'] != p['id']) ListTile(leading: const Icon(Icons.looks_one_outlined), title: const Text('Make this my first photo'), onTap: () => Navigator.pop(c, 'first')),
      ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Remove photo'), onTap: () => Navigator.pop(c, 'del')),
    ])));
    if (v == 'first') await _do('photos', () => GkApi.match('photo_order', {'order': [p['id'], for (final x in all) if (x['id'] != p['id']) x['id']].join(',')}));
    if (v == 'del' && mounted && await sure(context, 'Remove this photo?', 'Remove')) await _do('photos', () => GkApi.match('photo_delete', {'photo': '${p['id']}'}));
  }

  Future<void> _addPrompt() async {
    final l = [for (final p in _maps(_c['prompts'])) if (!_ans.containsKey('${p['id']}')) ['${p['id']}', '${p['q']}']];
    final v = await chooseOne(context, 'Choose a question', l, '');
    if (v != null && mounted) setState(() => _ans[v] = TextEditingController());
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, lim = _map(_c['limits']), b = _map(_s['basics']), ph = _maps(_s['photos']), ready = _s['exists'] == true, status = '${_s['status']}', maxP = _c['max_photos'] as int? ?? 6, minP = _c['min_photos'] as int? ?? 2;
    Widget save(String k, String t, VoidCallback f) => Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: _busy.isEmpty ? f : null, child: Text(_busy == k ? 'Saving…' : t))));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('My dating profile')),
      body: _c.isEmpty
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : _s['underage_locked'] == true
              ? ListView(children: const [Nothing(icon: Icons.block, title: 'GoMatch is for adults only')])
              : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  if (ready) _block(context, [
                    Row(children: [Expanded(child: Text(status == 'active' ? 'Your profile is live' : status == 'paused' ? 'Your profile is paused' : 'Almost there', style: const TextStyle(fontWeight: FontWeight.w800))), Text('${_s['completeness'] ?? 0}%')]),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: ((_s['completeness'] as int? ?? 0) / 100).clamp(0, 1).toDouble(), minHeight: 7, borderRadius: BorderRadius.circular(4)),
                    if (status == 'setup') Padding(padding: const EdgeInsets.only(top: 8), child: Text('Add at least $minP photos and ${lim['interests_min'] ?? 3} interests, then tap Go live.', style: const TextStyle(fontSize: 13))),
                  ]),
                  _block(context, [
                    _title('The basics', 'This name shows instead of your GoKonek name.'),
                    TextField(controller: _name, maxLength: 30, decoration: const InputDecoration(labelText: 'Name')),
                    ListTile(contentPadding: EdgeInsets.zero, title: const Text('Birthday'), subtitle: Text(_birth.isEmpty ? 'Choose' : '$_birth${b['birth_locked'] == true ? ' (cannot be changed here)' : ''}'), trailing: b['birth_locked'] == true ? const Icon(Icons.lock_outline) : const Icon(Icons.calendar_today_outlined), onTap: b['birth_locked'] == true ? null : () async {
                      final n = DateTime.now(), least = _c['min_age'] as int? ?? 18, d = await showDatePicker(context: context, firstDate: DateTime(n.year - 99), lastDate: n, initialDate: DateTime(n.year - least - 5));
                      if (d != null && mounted) setState(() => _birth = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}');
                    }),
                    const Text('I am', style: TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 6),
                    _chips(_map(_c['genders']), _gender, () => setState(() {}), one: true),
                    const SizedBox(height: 12), const Text('I am looking for', style: TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 6),
                    _chips(_map(_c['intentions']), _want, () => setState(() {}), one: true),
                    const SizedBox(height: 14),
                    TextField(controller: _city, decoration: const InputDecoration(labelText: 'City')),
                    SwitchListTile(contentPadding: EdgeInsets.zero, value: _at != null || (b['has_location'] == true && !_clear), title: const Text('Show how far I am'), subtitle: const Text('Only about 1 km exact, never your address.'), onChanged: (v) async {
                      if (!v) { setState(() { _at = null; _clear = true; }); return; }
                      final p = await whereAmI();
                      if (!context.mounted) return;
                      if (p == null) { Native.say(context, 'Turn on location for this app first.'); return; }
                      setState(() { _at = p; _clear = false; });
                    }),
                    save('basics', 'Save basics', _basics),
                  ]),
                  if (ready) _block(context, [
                    _title('Photos (${ph.length}/$maxP)', _c['photo_approval'] == true ? 'Our team checks each photo before others see it.' : 'Tap a photo to move or remove it.'),
                    GridView.count(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: .8, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: [
                      for (final p in ph) ClipRRect(borderRadius: BorderRadius.circular(12), child: InkWell(onTap: _busy.isEmpty ? () => _photoMenu(p, ph) : null, child: Stack(fit: StackFit.expand, children: [PassPic('${p['thumb'] ?? p['url']}', height: double.infinity, parts: 3), if (p['status'] != 'approved') Positioned(left: 4, bottom: 4, child: Badge2(p['status'] == 'rejected' ? 'Not approved' : 'Checking', p['status'] == 'rejected' ? c.error : const Color(0xFF92400E)))]))),
                      if (ph.length < maxP) OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: _busy.isEmpty ? _addPhoto : null, child: _busy == 'photos' ? const CircularProgressIndicator(strokeWidth: 2.5) : const Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add_a_photo_outlined), SizedBox(height: 4), Text('Add')])),
                    ]),
                  ]),
                  if (ready) _block(context, [
                    _title('About me'),
                    TextField(controller: _bio, minLines: 3, maxLines: 8, maxLength: lim['bio'] as int? ?? 500, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'A few words about you')),
                    const SizedBox(height: 8),
                    Text('Interests (${_ints.length}, choose ${lim['interests_min'] ?? 3} to ${lim['interests_max'] ?? 10})', style: const TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 6),
                    _chips({for (final x in _maps(_c['interests'])) '${x['id']}': x['label']}, _ints, () => setState(() {}), max: lim['interests_max'] as int? ?? 10),
                    const SizedBox(height: 12),
                    for (final e in _ans.entries) Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: e.value, minLines: 1, maxLines: 4, maxLength: lim['prompt'] as int? ?? 200, decoration: InputDecoration(labelText: '${_maps(_c['prompts']).where((p) => '${p['id']}' == e.key).firstOrNull?['q'] ?? 'Question'}', suffixIcon: IconButton(tooltip: 'Remove question', icon: const Icon(Icons.close), onPressed: () => setState(() => _ans.remove(e.key)))))),
                    if (_ans.length < (lim['prompts'] as int? ?? 3)) TextButton.icon(onPressed: _addPrompt, icon: const Icon(Icons.add), label: const Text('Answer a question')),
                    save('about', 'Save about me', () => _do('about', () => GkApi.match('profile_about', {'bio': _bio.text.trim(), 'interests': _ints.join(','), 'prompts': jsonEncode({for (final e in _ans.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()})}))),
                  ]),
                  if (status == 'setup') Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 0), child: FilledButton.icon(style: FilledButton.styleFrom(padding: const EdgeInsets.all(14), backgroundColor: _rose, foregroundColor: Colors.white), onPressed: _busy.isEmpty ? () => _do('go', () => GkApi.match('profile_finish')) : null, icon: const Icon(Icons.favorite), label: const Text('Go live'))),
                ]),
    );
  }
}

/// Privacy, verification, blocked people, pause and leave.
class MatchSafetyPage extends StatefulWidget {
  const MatchSafetyPage({super.key});
  @override
  State<MatchSafetyPage> createState() => _MatchSafetyPageState();
}

class _MatchSafetyPageState extends State<MatchSafetyPage> {
  Map _c = {}, _s = {};
  bool _busy = false;
  String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _error = null);
    try { final j = await GkApi.matchPage('settings'); if (mounted) setState(() { _c = _map(j['cfg']); _s = _map(_c['state']); }); } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  Future<void> _do(String a, [Map<String, String> b = const {}, (String, String)? file]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final j = await GkApi.match(a, b, file);
      if (!mounted) return;
      setState(() {
        if (j['state'] is Map) _s = j['state'] as Map;
        if (j['privacy'] is Map) _s = {..._s, 'privacy': j['privacy']};
        if (j['verify'] is Map) _s = {..._s, 'verify': j['verify']};
        if (j['appeal'] is Map) _s = {..._s, 'appeal': j['appeal']};
        if (j['words'] is String) _s = {..._s, 'hidden_words': j['words']};
      });
      if ('${j['message'] ?? ''}'.isNotEmpty) Native.say(context, '${j['message']}');
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _selfie() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, preferredCameraDevice: CameraDevice.front, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
    if (x != null && mounted) await _do('verify_submit', const {}, ('selfie', x.path));
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, st = '${_s['status']}', pv = _map(_s['privacy']), v = _map(_s['verify']), ap = _map(_s['appeal']), pose = _map(v['pose']), last = _map(ap['last']);
    Widget sw(String k, String t, String s) => SwitchListTile(contentPadding: EdgeInsets.zero, value: _yes(pv[k]), title: Text(t), subtitle: Text(s), onChanged: _busy ? null : (on) => _do('privacy_set', {'key': k, 'on': on ? '1' : '0'}));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Privacy & safety')),
      body: _c.isEmpty
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : st == 'none'
              ? ListView(children: const [Nothing(icon: Icons.shield_outlined, title: 'No dating profile yet', text: 'These settings open after you set up your profile.')])
              : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  if (ap['on'] == true && (ap['can'] == true || last.isNotEmpty)) _block(context, [
                    _title(st == 'suspended' ? 'Your profile is suspended' : 'Second look'),
                    if (last.isNotEmpty) Text(last['status'] == 'open' ? 'Your appeal is with our team.' : 'Answer: ${'${last['answer']}'.isEmpty ? last['status'] : last['answer']}'),
                    if (ap['can'] == true) Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton(onPressed: () async { final t = await askText(context, 'Why should we look again?', button: 'Send', max: 1000); if (t != null && t.isNotEmpty) _do('appeal_send', {'message': t}); }, child: const Text('Ask for a second look'))),
                  ]),
                  if (v['enabled'] == true) _block(context, [
                    _title('Blue check', 'A selfie with a pose, to show you are really you. Only our team sees it.'),
                    if (v['status'] == 'verified') const Row(children: [Icon(Icons.verified, color: Color(0xFF1D9BF0)), SizedBox(width: 8), Text('You are verified')])
                    else if (v['status'] == 'pending') const Text('Your selfie is waiting to be checked.')
                    else if (v['blocker'] is Map) Text('${_map(v['blocker'])['message']}')
                    else ...[
                      if ('${v['reason'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Last time: ${v['reason']}', style: TextStyle(color: c.error))),
                      if (pose.isEmpty) FilledButton(onPressed: _busy ? null : () => _do('verify_start'), child: const Text('Get verified'))
                      else ...[Text('${pose['title']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), Text('${pose['text']}'), const SizedBox(height: 10), FilledButton.icon(onPressed: _busy ? null : _selfie, icon: const Icon(Icons.photo_camera_outlined), label: Text(_busy ? 'Sending…' : 'Take the selfie'))],
                    ],
                  ]),
                  _block(context, [
                    _title('Who can see me'),
                    sw('hide_from_friends', 'Hide me from my GoKonek friends', 'You will not see them here either.'),
                    sw('incognito', 'Only people I like can see me', 'You stay out of Discover for others.'),
                    sw('hide_age', 'Hide my age', 'Your age does not show on your card.'),
                    sw('hide_distance', 'Hide my distance', 'Only your city shows.'),
                    sw('show_active', 'Show when I am active', 'A green dot when you were here today.'),
                    if (_c['first_move'] == 'choice') sw('msg_first', 'I send the first message', 'Matches wait until you write.'),
                    if (_c['verified_chat'] == true) sw('verified_msgs', 'Messages from verified members only', 'You need the blue check first.'),
                  ]),
                  if (_c['hidden_words_on'] == true) _block(context, [ListTile(contentPadding: EdgeInsets.zero, title: const Text('Hidden words'), subtitle: Text('${_s['hidden_words'] ?? ''}'.isEmpty ? 'Messages with these words are folded.' : '${_s['hidden_words']}'), trailing: const Icon(Icons.chevron_right), onTap: () async { final t = await askText(context, 'Hidden words', text: '${_s['hidden_words'] ?? ''}', hint: 'word, another word', max: 1000); if (t != null) _do('hidden_words_set', {'words': t}); })]),
                  if (_maps(_s['blocked']).isNotEmpty) _block(context, [_title('Blocked on GoKonek'), for (final p in _maps(_s['blocked'])) ListTile(contentPadding: EdgeInsets.zero, leading: Avatar('${p['picture']}', 20), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), trailing: TextButton(onPressed: () async { if (await sure(context, 'Unblock ${p['name']}?', 'Unblock')) _do('unblock', {'target': '${p['id']}'}); }, child: const Text('Unblock')))]),
                  if (_maps(_s['reports']).isNotEmpty) _block(context, [_title('Reports you sent'), for (final p in _maps(_s['reports'])) ListTile(contentPadding: EdgeInsets.zero, title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text('${p['reason']}'), trailing: Text(p['done'] == true ? 'Checked' : 'Waiting'))]),
                  _block(context, [
                    _title('Take a break'),
                    if (st == 'active') OutlinedButton(onPressed: _busy ? null : () => _do('pause'), child: const Text('Pause my profile')),
                    if (st == 'paused') FilledButton(onPressed: _busy ? null : () => _do('resume'), child: const Text('Show my profile again')),
                    TextButton(style: TextButton.styleFrom(foregroundColor: c.error), onPressed: _busy ? null : () async {
                      final t = await askText(context, 'Delete my dating profile', lines: 1, button: 'Delete', hint: 'Type LEAVE');
                      if (t == null || !context.mounted) return;
                      await _do('leave', {'confirm': t});
                    }, child: const Text('Delete my dating profile')),
                    const Text('Your photos, matches and chats here are deleted. Your GoKonek account stays.', style: TextStyle(fontSize: 12.5)),
                  ]),
                ]),
    );
  }
}
