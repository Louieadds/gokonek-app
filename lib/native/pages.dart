import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'api.dart';
import 'ask.dart';
import 'chat.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'menu.dart' show TileGrid;
import 'more.dart';
import 'pagecare.dart';
import 'people.dart';
import 'place.dart';
import 'site.dart';
import 'spaceedit.dart';
import 'widgets.dart';

const _green = Color(0xFF15803D), _red = Color(0xFFB91C1C), _gold = Color(0xFFB45309), _navy = Color(0xFF1E3A8A);
const _roles = pageRoles, _tell = tellPage;
String _nameOf(Json space) => Uri.parse('${space['url']}').pathSegments.last;

/// Pages: discover with quick tabs, near me, the ones I like, and the ones I help run.
class PagesPage extends StatefulWidget {
  final int at;
  final String tab;
  const PagesPage({super.key, this.at = 0, this.tab = ''});
  @override
  State<PagesPage> createState() => _PagesPageState();
}

class _PagesPageState extends State<PagesPage> {
  final _q = TextEditingController();
  late int _tab = widget.at;
  late String _chip = widget.tab;
  int _cat = 0;
  bool _verified = false, _open = false;
  (double, double)? _here;
  List<Json> _cats = [], _ideas = [];
  Json _n = {};
  late Paged _data = _make();
  static const _views = ['', 'liked', 'manage'];

  bool get _find => _q.text.trim().isNotEmpty || _cat > 0 || _verified || _open;
  Paged _make() => Paged('pages',
      query: {
        't': 'discover', 'cards': '1', if (_tab > 0) 'view': _views[_tab], if (_chip.isNotEmpty) 'tab': _chip, if (_cat > 0) 'cat': '$_cat', if (_verified) 'verified': '1', if (_open) 'open': '1', if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(),
        if (_chip == 'near' && _here != null) ...{'lat': '${_here!.$1}', 'lng': '${_here!.$2}'},
      },
      saveAs: _chip.isEmpty && !_find ? 'pages2_$_tab' : null,
      onFirst: (j) { final l = maps(j['cats']); if (l.isNotEmpty) _cats = l; _ideas = maps(j['ideas']); if (j['counts'] is Map) _n = mapOf(j['counts']); })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() { _data.dispose(); _q.dispose(); super.dispose(); }

  void _clear() { _q.clear(); _cat = 0; _verified = _open = false; _again(); }

  /// The place is asked only when Nearby is tapped, and is not saved.
  Future<void> _near() async {
    final p = await whereAmI();
    if (!mounted) return;
    if (p == null) return Native.say(context, 'Allow location for GoKonek in your phone settings, then try again.');
    _here = p;
    _chip = 'near';
    _again();
  }

  Future<void> _create([int cat = 0]) async {
    final name = await Native.push<String>(SpaceNewPage('page', category: cat));
    if (name == null || !mounted) return;
    _tab = 2; _chip = ''; _again();
    await Native.push(SpacePage('page', name));
  }

  Future<void> _category() async {
    final v = await chooseOne(context, 'Categories', [['0', 'All'], for (final c in _cats) ['${c['id']}', '${c['name']}${whole(c['count']) > 0 ? ' (${c['count']})' : ''}']], '$_cat');
    if (v == null) return;
    _cat = int.tryParse(v) ?? 0;
    _again();
  }

  Widget _none() {
    if (_find) return Nothing(icon: Icons.search_off, title: 'No pages found', text: 'Try another word or fewer filters.', button: 'Show all', onTap: _clear);
    if (_chip == 'near') return const Nothing(icon: Icons.location_on_outlined, title: 'No pages with a pin near you yet', text: 'Pages show here after their owner puts them on the map.');
    if (_chip == 'invites') return const Nothing(icon: Icons.mail_outline, title: 'No invitations', text: 'Pages your friends invite you to like will show here.');
    if (_tab == 1) return Nothing(icon: Icons.thumb_up_outlined, title: 'You have not liked a page yet', button: 'Discover pages', onTap: () { _tab = 0; _chip = ''; _again(); });
    return Nothing(icon: Icons.flag_outlined, title: _tab == 2 ? 'You have no page yet' : 'No pages here yet', text: _tab == 2 ? 'Create one for your business, club or work.' : '', button: 'Create Page', onTap: _create);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Pages')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Create Page')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (context, _) => Column(children: [
            TopTabs([('Discover', 0), ('Liked Pages', whole(_n['invites'])), ('My Pages', 0)], _tab, (i) { _tab = i; _chip = ''; _q.clear(); _cat = 0; _verified = _open = false; _again(); }),
            if (_tab == 0) Hero2(id: 'pages', title: 'Pages', text: 'Follow shops, creators and communities', color: Look.blue, hint: 'Search for pages', search: _q, go: _again),
            if (_tab == 0) Pills([
              for (final (k, l) in const [('', 'All'), ('near', 'Nearby'), ('popular', 'Popular'), ('active', 'Most Active'), ('rated', 'Top Rated'), ('friends', "Friends' Pages")]) (l, _chip == k, () { if (k == 'near') { _near(); } else { _chip = k; _again(); } }),
            ]),
            if (_tab == 0) Pills([
              (_cat > 0 ? '${_cats.where((c) => c['id'] == _cat).firstOrNull?['name'] ?? 'Category'}' : 'Categories', _cat > 0, _category),
              ('Open now', _open, () { _open = !_open; _again(); }),
              ('Verified', _verified, () { _verified = !_verified; _again(); }),
            ]),
            if (_tab == 1) Pills([('Liked', _chip.isEmpty, () { _chip = ''; _again(); }), (whole(_n['invites']) > 0 ? 'Invitations (${_n['invites']})' : 'Invitations', _chip == 'invites', () { _chip = 'invites'; _again(); })]),
            headline(_find ? 'Search Results' : _tab == 1 ? (_chip == 'invites' ? 'Invitations' : 'Liked Pages') : _tab == 2 ? 'Pages I help run' : _chip == 'near' ? 'Near you' : 'Discover',
                all: _find ? 'Clear' : _chip == 'near' && _data.items.any((x) => x['pin'] is List) ? 'Map' : null,
                onAll: () => _find ? _clear() : Native.push(_PinsPage([for (final x in _data.items) if (x['pin'] is List) x], _here!))),
            if (_data.loaded && _data.items.isEmpty && !_data.busy) _none(),
            if (_tab == 0 && _chip.isEmpty && !_find && _ideas.isNotEmpty) boxed(context, [
              const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text('Start a page', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              for (final i in _ideas) ListTile(dense: true, leading: CircleAvatar(backgroundColor: Look.blue.withValues(alpha: .12), child: Icon(Icons.flag_outlined, color: Look.on(context, Look.blue))), title: Text('${i['name']}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)), subtitle: Text('${i['text']}'), trailing: const Icon(Icons.chevron_right), onTap: () => _create(whole(i['id']))),
            ], pad: const EdgeInsets.symmetric(vertical: 6)),
          ])),
          item: (_, x, __) => PageCard(x, key: ObjectKey(x)),
        ),
      );
}

/// One page in the list: cover, name, stars, how far, open or closed, and one button.
class PageCard extends StatefulWidget {
  final Json x;
  const PageCard(this.x, {super.key});
  @override
  State<PageCard> createState() => _PageCardState();
}

class _PageCardState extends State<PageCard> {
  bool _busy = false;
  Future<void> _like() async {
    final x = widget.x, on = x['state'] == 'in';
    setState(() => _busy = true);
    try { await GkApi.connect(on ? 'page-unlike' : 'page-like', x['id'] as int); x['state'] = on ? '' : 'in'; } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.x, c = Theme.of(context).colorScheme, open = mapOf(x['open']), role = '${x['role'] ?? ''}', cover = '${x['cover'] ?? ''}', friends = whole(x['friends']);
    final small = TextStyle(fontSize: 12.5, height: 1.4, color: c.onSurfaceVariant);
    final where = [for (final k in const ['cat', 'place']) if ('${x[k] ?? ''}'.isNotEmpty) '${x[k]}'].join(' · ');
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Material(type: MaterialType.transparency, child: InkWell(onTap: () => Native.open('${x['url']}'), child: Column(children: [
        if (cover.isNotEmpty) Pic(cover, height: 104),
        Padding(padding: const EdgeInsets.all(12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar('${x['image']}', 25),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            NameLine({'name': x['title'], 'verified': x['verified']}),
            if (where.isNotEmpty) Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
            Text([if ('${x['rate'] ?? ''}'.isNotEmpty) '★ ${x['rate']} (${x['reviews']})', '${x['sub']}', if ('${x['km'] ?? ''}'.isNotEmpty) '${x['km']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
            if (open.isNotEmpty) Text('${open['text']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small.copyWith(fontWeight: FontWeight.w600, color: Look.on(context, open['open'] == true ? _green : _red))),
            if (friends > 0) Text('$friends friend${friends == 1 ? ' likes' : 's like'} this', style: small.copyWith(color: c.primary)),
          ])),
          const SizedBox(width: 8),
          role.isNotEmpty
              ? Badge2(_roles[role] ?? 'Team', _navy)
              : x['state'] == 'in' ? OutlinedButton(onPressed: _busy ? null : _like, child: const Text('Liked')) : FilledButton(onPressed: _busy ? null : _like, child: const Text('Like')),
        ])),
      ]))),
    );
  }
}

/// The pages near the member, on a map.
class _PinsPage extends StatelessWidget {
  final List<Json> l;
  final (double, double) me;
  const _PinsPage(this.l, this.me);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pages near you')),
        body: FlutterMap(
          options: MapOptions(initialCenter: LatLng(me.$1, me.$2), initialZoom: 12, minZoom: 4, maxZoom: 18, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest, interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)),
          children: [
            if (GkApi.sample == null) TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.gokonek.app'),
            MarkerLayer(markers: [
              Marker(point: LatLng(me.$1, me.$2), width: 22, height: 22, child: const CircleAvatar(backgroundColor: Colors.white, child: CircleAvatar(radius: 8, backgroundColor: Look.blue))),
              for (final x in l) Marker(point: LatLng(((x['pin'] as List)[0] as num).toDouble(), ((x['pin'] as List)[1] as num).toDouble()), width: 52, height: 52, child: Semantics(label: '${x['title']}', button: true, child: GestureDetector(onTap: () => Native.open('${x['url']}'), child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Look.blue, width: 3)), child: Avatar('${x['image']}', 23))))),
            ]),
            if (GkApi.sample == null) const SimpleAttributionWidget(source: Text('OpenStreetMap contributors', style: TextStyle(fontSize: 11))),
          ],
        ),
      );
}

/// The business part of a page: open or closed, how to reach it, offers, prices and questions; for its team also the tools.
class PageBusiness extends StatelessWidget {
  final Json s, b;
  final VoidCallback reload;
  const PageBusiness(this.s, this.b, {super.key, required this.reload});

  int get _id => s['id'] as int;
  void _hit(String kind) => _tell('hit', _id, {'kind': kind}).ignore();

  Future<void> _message(BuildContext context) async {
    try {
      final r = await _tell('chat', _id);
      Native.push(ChatPage(chat: whole(r['cid']), name: '${s['title']}', avatar: '${s['avatar']}'));
    } catch (e) { if (context.mounted) Native.say(context, e); }
    _hit('chat');
  }

  Future<void> _out(BuildContext context, String kind, String url, String none) async {
    _hit(kind);
    if (!await Native.launch(url) && context.mounted) Native.say(context, none);
  }

  Future<void> _leave(BuildContext context) async {
    if (!await sure(context, 'Leave the team of this page?', 'Leave', text: 'You will no longer see its messages and requests.')) return;
    try { await _tell('leave', _id); if (Native.as.value['id'] == _id) { Native.as.value = {}; } else { reload(); } } catch (e) { if (context.mounted) Native.say(context, e); }
  }

  Widget _offers(BuildContext context, List<Json> l) => boxed(context, [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: boxTitle('${l.first['part']}')),
        SizedBox(height: 176, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          for (final x in l) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: SizedBox(width: 138, child: InkWell(borderRadius: BorderRadius.circular(10), onTap: () => Native.open('${x['url']}'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: Pic('${x['image']}', height: 104, parts: 3)),
            const SizedBox(height: 6),
            Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w600)),
            if ('${x['price']}'.isNotEmpty) Text('${x['price']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
          ])))),
        ])),
      ], pad: const EdgeInsets.symmetric(vertical: 14));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, role = '${s['role'] ?? ''}', team = role.isNotEmpty, admin = role == 'admin', status = mapOf(b['status']), week = maps(b['week']), pin = b['pin'], name = _nameOf(s), title = '${s['title']}';
    final phone = '${b['phone']}', wa = '${b['whatsapp']}', reviews = whole(b['reviews']), ask = mapOf(b['requests']), n = whole(ask['new']), see = mapOf(b['insights']), services = pairs(b['services']), faq = pairs(b['faq']), like = maps(b['similar']);
    final acts = <(IconData, String, Color, VoidCallback)>[
      if (!team && b['chat'] is Map) (Icons.chat_bubble_outline, 'Message', Look.blue, () => _message(context)),
      if (!team && b['quote'] == true) (Icons.request_quote_outlined, 'Get a quote', _gold, () => Native.push(QuotePage(_id, title, [for (final x in services) '${x[0]}']))),
      if (phone.isNotEmpty) (Icons.call_outlined, 'Call', _green, () => _out(context, 'call', 'tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}', 'This phone cannot make calls.')),
      if (wa.isNotEmpty) (Icons.phone_in_talk_outlined, 'WhatsApp', const Color(0xFF1FA855), () => _out(context, 'whatsapp', 'https://wa.me/$wa', 'WhatsApp is not on this phone.')),
      if ('${b['map']}'.isNotEmpty) (Icons.near_me_outlined, 'Directions', const Color(0xFF7C3AED), () { _hit('map'); Native.outside('${b['map']}'); }),
      if ('${b['web']}'.isNotEmpty) (Icons.language, 'Website', _navy, () { _hit('web'); Native.open('${b['web']}'); }),
      if (mapOf(b['action'])['url'] case final String u when u.isNotEmpty) (Icons.touch_app_outlined, '${mapOf(b['action'])['text']}', Look.blue, () => Native.outside(u)),
      if ('${b['email']}'.isNotEmpty) (Icons.mail_outline, 'Email', _red, () => _out(context, 'email', 'mailto:${b['email']}', 'No email app on this phone.')),
    ];
    Widget tool(IconData i, String t, VoidCallback f, {String? sub, Widget? end}) => ListTile(dense: true, leading: Icon(i, color: c.primary), title: Text(t, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)), subtitle: sub == null ? null : Text(sub), trailing: end ?? const Icon(Icons.chevron_right), onTap: f);
    void go(Widget w) => Native.push(w).then((_) => reload());
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(children: [
      if (team) boxed(context, [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text('You are ${const {'admin': 'an admin', 'editor': 'an editor'}[role] ?? 'a moderator'} of this page', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        if (see.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text('Last 7 days: ${see['view']} visits, ${see['contact']} taps on your buttons', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))),
        if (s['post'] == true && Native.as.value['id'] != _id) tool(Icons.switch_account_outlined, 'Use GoKonek as this page', () => useAs({'id': _id, 'name': title, 'picture': s['avatar']}), sub: 'Post, comment, like and message as the page'),
        tool(Icons.request_quote_outlined, 'Quote requests', () => go(PageRequestsPage(name)), end: n > 0 ? Badge(label: Text('$n')) : null),
        tool(Icons.tune, 'Manage', () => go(PageManagePage(name)), sub: admin ? 'Hidden comments, blocked people, replies, history' : 'Hidden comments, blocked and muted people'),
        if (admin) tool(Icons.storefront_outlined, 'Business Details', () => go(PageDetailsPage(name)), sub: 'Contacts, hours, prices, pin on the map'),
        if (admin) tool(Icons.group_outlined, 'Page Team', () => go(PageTeamPage(name)), sub: '${maps(b['team']).length} on the team'),
        if (maps(b['switches']).isNotEmpty) tool(Icons.inventory_2_outlined, 'Show my posts on this page', () => go(PageShowPage(_id, maps(b['switches'])))),
        if (admin) tool(Icons.person_add_alt, 'Invite people', () => go(PageInvitePage(name))),
        if (!admin) tool(Icons.logout, 'Leave the team', () => _leave(context)),
      ], pad: const EdgeInsets.symmetric(vertical: 6)),
      if (acts.isNotEmpty || status.isNotEmpty || reviews > 0 || '${b['place']}'.isNotEmpty || pairs(b['social']).isNotEmpty) boxed(context, [
        if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(Icons.schedule, size: 18, color: Look.on(context, status['open'] == true ? _green : _red)), const SizedBox(width: 8), Expanded(child: Text('${status['text']}', style: TextStyle(fontWeight: FontWeight.w700, color: Look.on(context, status['open'] == true ? _green : _red))))])),
        if ('${b['place']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(Icons.place_outlined, size: 18, color: c.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text(['${b['place']}', if ('${b['km']}'.isNotEmpty) '${b['km']}'].join(' · ')))])),
        InkWell(onTap: () => Native.push(SitePage('/pages/$name/reviews', title: 'Reviews')), child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(Icons.star_outline, size: 18, color: Look.on(context, _gold)), const SizedBox(width: 8), Expanded(child: Text(reviews == 0 ? 'No reviews yet' : '${b['rate']} of 5, $reviews review${reviews == 1 ? '' : 's'}')), const Icon(Icons.chevron_right, size: 20)]))),
        if (acts.isNotEmpty) TileGrid(acts),
        if (pairs(b['social']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, runSpacing: 4, children: [for (final x in pairs(b['social'])) ActionChip(avatar: const Icon(Icons.link, size: 18), label: Text('${x[0]}'), onPressed: () => Native.outside('${x[1]}'))])),
      ]),
      for (final l in (b['offers'] as List? ?? const [])) if (l is List && l.isNotEmpty) _offers(context, maps(l)),
      if (services.isNotEmpty) boxed(context, [
        boxTitle('Services and prices'),
        for (final x in services) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x[0]}', style: const TextStyle(fontWeight: FontWeight.w600)), if (x.length > 2 && '${x[2]}'.isNotEmpty) Text('${x[2]}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))])),
          if (x.length > 1 && '${x[1]}'.isNotEmpty) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Padding(padding: const EdgeInsets.only(left: 10), child: Text('${x[1]}', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800, color: Look.priceOn(context))))),
        ])),
      ]),
      if (pin is List && pin.length == 2) boxed(context, [
        InkWell(onTap: () { _hit('map'); Native.outside('${b['map']}'); }, child: SizedBox(height: 150, child: IgnorePointer(child: FlutterMap(
          options: MapOptions(initialCenter: LatLng((pin[0] as num).toDouble(), (pin[1] as num).toDouble()), initialZoom: 15, backgroundColor: c.surfaceContainerHighest),
          children: [
            if (GkApi.sample == null) TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.gokonek.app'),
            MarkerLayer(markers: [Marker(point: LatLng((pin[0] as num).toDouble(), (pin[1] as num).toDouble()), width: 42, height: 42, alignment: Alignment.topCenter, child: Icon(Icons.location_on, size: 42, color: c.error))]),
            if (GkApi.sample == null) const SimpleAttributionWidget(source: Text('OpenStreetMap contributors', style: TextStyle(fontSize: 10))),
          ],
        )))),
      ], pad: EdgeInsets.zero),
      if (week.isNotEmpty || faq.isNotEmpty) boxed(context, [Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: Column(children: [
        if (week.isNotEmpty) ExpansionTile(leading: const Icon(Icons.calendar_month_outlined), title: const Text('Opening hours', style: TextStyle(fontWeight: FontWeight.w700)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12), children: [
          for (final d in week) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Expanded(child: Text('${d['name']}', style: TextStyle(fontWeight: d['today'] == true ? FontWeight.w800 : null))), Text('${d['text']}', style: TextStyle(fontWeight: d['today'] == true ? FontWeight.w800 : null))])),
        ]),
        for (final x in faq) ExpansionTile(leading: const Icon(Icons.help_outline), title: Text('${x[0]}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), expandedCrossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.length > 1 ? '${x[1]}' : '', style: const TextStyle(height: 1.45))]),
      ]))], pad: const EdgeInsets.symmetric(vertical: 4)),
      if (like.isNotEmpty) boxed(context, [
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text('Similar pages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        for (final x in like) ListTile(leading: Avatar('${x['picture']}', 20), title: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${x['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => Native.open('${x['url']}')),
      ], pad: const EdgeInsets.symmetric(vertical: 6)),
    ]));
  }
}

/// Get a quote: what, when, and a number to call. It arrives in the messages of the page.
class QuotePage extends StatefulWidget {
  final int id;
  final String title;
  final List<String> services;
  const QuotePage(this.id, this.title, this.services, {super.key});
  @override
  State<QuotePage> createState() => _QuotePageState();
}

class _QuotePageState extends State<QuotePage> with Asks {
  @override
  void initState() {
    super.initState();
    if (widget.services.isNotEmpty) ask('service', 'pick', 'For', opts: [['', 'Something else'], for (final s in widget.services) [s, s]]);
    ask('details', 'long', 'What do you need?', req: true, max: 1000);
    ask('date', 'date', 'Date (optional)');
    ask('phone', 'tel', 'Phone (optional)', max: 40);
  }

  void _go() {
    if (!check({'details': val('details').length < 5 ? 'Tell the page what you need' : null})) return;
    submit(() async {
      await _tell('quote', widget.id, {'service': val('service'), 'details': val('details'), 'date': val('date'), 'phone': val('phone')});
      if (!mounted) return;
      Native.say(context, 'Request sent. The reply comes to your Messages.');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Get a quote')),
        bottomNavigationBar: save('Send request', _go),
        body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          boxed(context, [Text(widget.title, style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)), const SizedBox(height: 14), for (final n in asks.keys) q(n)]),
        ]),
      );
}

/// Who asked for a quote, for everyone on the team.
class PageRequestsPage extends StatefulWidget {
  final String name, state;
  const PageRequestsPage(this.name, {super.key, this.state = ''});
  @override
  State<PageRequestsPage> createState() => _PageRequestsPageState();
}

class _PageRequestsPageState extends State<PageRequestsPage> {
  late String _state = widget.state;
  late Paged _data = _make();
  static const _names = {'new': 'New', 'replied': 'Replied', 'done': 'Done'}, _colors = {'new': Color(0xFF1D4ED8), 'replied': _gold, 'done': _green};
  Paged _make() => Paged('page_tools', query: {'t': 'quotes', 'u': widget.name, if (_state.isNotEmpty) 'state': _state})..start();
  @override
  void dispose() { _data.dispose(); super.dispose(); }

  void _to(String s) {
    final old = _data;
    setState(() { _state = s; _data = _make(); });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _set(Json x, String s) async {
    try { await _tell('quote_state', whole(_data.first['id']), {'quote': '${x['id']}', 'state': s}); if (mounted) await _data.refresh(); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _reply(Json x) async {
    await Native.push(whole(x['chat']) > 0 ? ChatPage(chat: whole(x['chat']), to: whole(x['uid']), name: '${x['name']}', avatar: '${x['avatar']}') : ChatPage(to: whole(x['uid']), name: '${x['name']}', avatar: '${x['avatar']}'));
    if (mounted && x['state'] == 'new' && await sure(context, 'Mark this request as replied?', 'Yes') && mounted) _set(x, 'replied');
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Quote requests')),
      body: PagedList(
        _data,
        key: ObjectKey(_data),
        empty: '',
        header: ListenableBuilder(listenable: _data, builder: (context, _) {
          final n = mapOf(_data.first['n']);
          return Column(children: [
            Pills([('All', _state.isEmpty, () => _to('')), for (final e in _names.entries) ('${e.value} (${whole(n[e.key])})', _state == e.key, () => _to(e.key))]),
            if (_data.loaded && _data.items.isEmpty && !_data.busy) const Nothing(icon: Icons.request_quote_outlined, title: 'No requests here', text: 'When someone taps Get a quote on your page, it shows here and in your Messages.'),
          ]);
        }),
        item: (_, x, __) => Padding(padding: const EdgeInsets.only(bottom: 2), child: boxed(context, key: ObjectKey(x), [
          Row(children: [
            Avatar('${x['avatar']}', 21),
            const SizedBox(width: 10),
            Expanded(child: InkWell(onTap: () => openPerson(x), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NameLine(x), Text(ago(x['ago']), style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))]))),
            PopupMenuButton<String>(tooltip: 'Change status', onSelected: (s) => _set(x, s), itemBuilder: (_) => [for (final e in _names.entries) PopupMenuItem(value: e.key, child: Text(e.value))], child: Badge2(_names['${x['state']}'] ?? 'New', _colors['${x['state']}'] ?? _navy)),
          ]),
          const SizedBox(height: 10),
          if ('${x['service']}'.isNotEmpty) Text('${x['service']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          SelectableText('${x['details']}', style: const TextStyle(fontSize: 14.5, height: 1.45)),
          if ('${x['date']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('For ${x['date']}', style: TextStyle(color: c.onSurfaceVariant))),
          const SizedBox(height: 10),
          Row(children: [
            if (whole(x['uid']) > 0) Expanded(child: FilledButton.icon(onPressed: () => _reply(x), icon: const Icon(Icons.chat_bubble_outline, size: 19), label: const Text('Reply'))),
            if ('${x['tel']}'.isNotEmpty) ...[const SizedBox(width: 8), Expanded(child: OutlinedButton.icon(onPressed: () => Native.launch('tel:${x['tel']}'), icon: const Icon(Icons.call_outlined, size: 19), label: const Text('Call')))],
          ]),
        ])),
      ),
    );
  }
}

/// Business Details of a page. The website clears what is not sent, so the whole form is always sent.
class PageDetailsPage extends StatefulWidget {
  final String name;
  const PageDetailsPage(this.name, {super.key});
  @override
  State<PageDetailsPage> createState() => _PageDetailsPageState();
}

class _PageDetailsPageState extends State<PageDetailsPage> with Asks, Loads {
  final _days = <int, List<String>>{}; // day of the week: opens, closes
  final _services = <List<TextEditingController>>[], _faq = <List<TextEditingController>>[];
  static const _week = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  Future<Json> read() => GkApi.get('page_tools', {'t': 'business', 'u': widget.name});

  @override
  void got() {
    if (asks.isNotEmpty) return;
    ask('phone', 'tel', 'Phone', v: '${j!['phone']}', max: 60);
    ask('whatsapp', 'tel', 'WhatsApp', v: '${j!['whatsapp']}', max: 30);
    ask('email', 'email', 'Email', v: '${j!['email']}', max: 120);
    ask('location', 'text', 'Address', v: '${j!['location']}', max: 200, help: 'Everyone can see these on your page. Leave blank what you do not want to show.');
    ask('pin', 'point', 'Your pin on the map', v: j!['pin'] is List ? [...j!['pin'] as List] : null);
    ask('quote', 'yes', 'Customers can send a quote request', v: j!['quote'] == true);
    ask('mode', 'pick', 'Opening hours', v: '${j!['mode']}', opts: const [['', 'Do not show'], ['days', 'Set the hours'], ['always', 'Open 24 hours']]);
    mapOf(j!['hours']).forEach((k, v) { if (v is List && v.length > 1) _days[int.parse(k)] = ['${v[0]}', '${v[1]}']; });
    if (_days.isEmpty) { for (var d = 1; d < 7; d++) { _days[d] = ['09:00', '18:00']; } }
    for (final x in pairs(j!['services'])) { _add(_services, x, 3); }
    for (final x in pairs(j!['faq'])) { _add(_faq, x, 2); }
  }

  void _add(List<List<TextEditingController>> to, List x, int n) => to.add([for (var i = 0; i < n; i++) TextEditingController(text: i < x.length ? '${x[i]}' : '')]);

  @override
  void dispose() {
    for (final r in [..._services, ..._faq]) { for (final t in r) { t.dispose(); } }
    super.dispose();
  }

  String _clock(String s) { final p = s.split(':'), h = int.tryParse(p[0]) ?? 0; return '${h % 12 == 0 ? 12 : h % 12}:${p.length > 1 ? p[1] : '00'} ${h < 12 ? 'AM' : 'PM'}'; }
  Future<void> _time(int d, int i) async {
    final p = _days[d]![i].split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0));
    if (t != null && mounted) setState(() => _days[d]![i] = '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}');
  }

  void _go() {
    if (val('mode') == 'days' && _days.isEmpty) return Native.say(context, 'Choose at least one open day.');
    if (_faq.any((r) => r[0].text.trim().isEmpty != r[1].text.trim().isEmpty)) return Native.say(context, 'Every question needs an answer.');
    final pin = asks['pin']!['v'];
    submit(() async {
      await _tell('save', whole(j!['id']), {
        for (final n in const ['phone', 'whatsapp', 'email', 'location', 'mode']) n: val(n),
        if (asks['quote']!['v'] == true) 'quote': '1',
        'lat': pin is List ? '${pin[0]}' : '', 'lng': pin is List ? '${pin[1]}' : '',
        if (val('mode') == 'days') for (final e in _days.entries) ...{'open[${e.key}]': '1', 'from[${e.key}]': e.value[0], 'to[${e.key}]': e.value[1]},
        for (final (i, r) in _services.indexed) ...{'s_name[$i]': r[0].text.trim(), 's_price[$i]': r[1].text.trim(), 's_note[$i]': r[2].text.trim()},
        for (final (i, r) in _faq.indexed) ...{'q[$i]': r[0].text.trim(), 'a[$i]': r[1].text.trim()},
      });
      if (!mounted) return;
      Native.say(context, 'Saved. Your page is updated.');
      Navigator.of(context).pop(true);
    });
  }

  Widget _line(TextEditingController t, String label, int max, {int lines = 1}) => Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: t, maxLength: max, minLines: lines, maxLines: lines == 1 ? 1 : 6, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: label, isDense: true, filled: true, counterText: '')));

  Widget _rows(List<List<TextEditingController>> l, List<(String, int, int)> f, String add, int most) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in l) Row(key: ObjectKey(r), crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: Column(children: [for (final (i, x) in f.indexed) _line(r[i], x.$1, x.$2, lines: x.$3)]))),
          IconButton(tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () { setState(() => l.remove(r)); WidgetsBinding.instance.addPostFrameCallback((_) { for (final t in r) { t.dispose(); } }); }),
        ]),
        if (l.length < most) OutlinedButton.icon(onPressed: () => setState(() => _add(l, const [], f.length)), icon: const Icon(Icons.add, size: 20), label: Text(add)),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Business Details')),
        bottomNavigationBar: j == null ? null : save('Save Changes', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          boxed(context, [boxTitle('How customers reach you'), for (final n in const ['phone', 'whatsapp', 'email', 'location', 'quote']) q(n)]),
          boxed(context, [q('pin'), if (asks['pin']!['v'] is List) TextButton.icon(onPressed: () => setState(() { asks['pin']!['v'] = null; round++; }), icon: const Icon(Icons.location_off_outlined, size: 19), label: const Text('Remove the pin'))]),
          boxed(context, [
            q('mode'),
            if (val('mode') == 'days') ...[
              for (final (i, n) in _week.indexed) Row(children: [
                Checkbox(value: _days.containsKey(i + 1), onChanged: (v) => setState(() => v == true ? _days[i + 1] = ['09:00', '18:00'] : _days.remove(i + 1))),
                Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (_days[i + 1] case final List<String> h) ...[TextButton(onPressed: () => _time(i + 1, 0), child: Text(_clock(h[0]))), const Text('-'), TextButton(onPressed: () => _time(i + 1, 1), child: Text(_clock(h[1])))] else const Padding(padding: EdgeInsets.only(right: 12), child: Text('Closed')),
              ]),
              if (_days.containsKey(1)) TextButton(onPressed: () => setState(() { for (var d = 2; d < 8; d++) { _days[d] = [..._days[1]!]; } }), child: const Text("Use Monday's hours every day")),
              Text('Philippine time.', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ]),
          boxed(context, [boxTitle('Services or products with prices'), _rows(_services, const [('Name', 80, 1), ('Price', 40, 1), ('Short note (optional)', 120, 1)], 'Add a service or product', 30)]),
          boxed(context, [boxTitle('Questions customers often ask'), _rows(_faq, const [('Question', 140, 1), ('Answer', 500, 2)], 'Add a question', 10)]),
        ]),
      );
}

/// Who helps run the page, and what each may do.
class PageTeamPage extends StatefulWidget {
  final String name;
  const PageTeamPage(this.name, {super.key});
  @override
  State<PageTeamPage> createState() => _PageTeamPageState();
}

class _PageTeamPageState extends State<PageTeamPage> with Loads {
  final _q = TextEditingController();
  List<Json> _team = [], _found = [], _waiting = [];
  bool _boss = false; // the owner alone decides about Admins
  Timer? _wait;
  int _run = 0;
  bool _busy = false;
  int get _id => whole(mapOf(j?['space'])['id']);
  List<List> get _pick => [['moderator', 'Moderator'], ['editor', 'Editor'], if (_boss) ['admin', 'Admin']];

  @override
  Future<Json> read() async {
    final x = await GkApi.get('space', {'t': 'page', 'u': widget.name});
    if (x['ok'] == true && mapOf(x['space'])['role'] != 'admin') throw const GkError('Only the admins of this page can open this.');
    if (x['ok'] != true) return x;
    final m = await _tell('manage', whole(mapOf(x['space'])['id']));
    _boss = m['owner'] == true;
    _waiting = maps(m['waiting']);
    return x;
  }
  @override
  void got() { _team = maps(mapOf(j!['business'])['team']); _search(); }
  @override
  void dispose() { _wait?.cancel(); _q.dispose(); super.dispose(); }

  Future<void> _search() async {
    final run = ++_run;
    try { final r = await _tell('team_find', _id, {'q': _q.text.trim()}); if (mounted && run == _run) setState(() => _found = maps(r['people'])); } catch (_) {/* the team itself still shows */}
  }

  Future<void> _role(Json p, {bool add = false}) async {
    final v = await chooseOne(context, '${p['name']}', [..._pick, if (!add) ['', 'Remove from team']], '${p['role']}');
    if (v == null || v == p['role'] || !mounted) return;
    if (v.isEmpty && !await sure(context, 'Remove ${p['name']} from the team?', 'Remove')) return;
    if (v == 'admin' && mounted && !await sure(context, 'Make ${p['name']} an admin?', 'Yes', text: 'An Admin can change everything on the page, and invite or remove Editors and Moderators.')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _tell('team', _id, {'user': '${p['id']}', 'role': v});
      if (mounted) { setState(() { _team = maps(r['team']); _waiting = maps(r['waiting']); }); Native.say(context, v.isEmpty ? 'Removed from the team' : r['done'] == 'invited' ? 'Invitation sent. They join after saying yes.' : 'Saved'); }
      await _search();
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _back(Json p) async {
    if (!await sure(context, 'Take back the invitation of ${p['name']}?', 'Take back')) return;
    try { await _tell('invite_cancel', _id, {'user': '${p['id']}'}); if (mounted) setState(() => _waiting.remove(p)); await _search(); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Widget _row(Json p, Widget end) => ListTile(leading: Avatar('${p['picture']}', 21), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('@${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis), trailing: end);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Page Team')),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          boxed(context, [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: boxTitle('On the team (${_team.length})')),
            for (final p in _team) _row(p, p['role'] == 'owner' || (p['role'] == 'admin' && !_boss) ? Text(_roles['${p['role']}']!) : OutlinedButton(onPressed: _busy ? null : () => _role(p), child: Text(_roles['${p['role']}'] ?? 'Role'))),
          ], pad: const EdgeInsets.symmetric(vertical: 12)),
          if (_waiting.isNotEmpty) boxed(context, [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: boxTitle('Waiting for their answer (${_waiting.length})')),
            for (final p in _waiting) ListTile(leading: Avatar('${p['picture']}', 21), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(p['role'] == 'owner' ? 'New owner' : _roles['${p['role']}'] ?? ''), trailing: _boss || (p['role'] != 'admin' && p['role'] != 'owner') ? OutlinedButton(onPressed: _busy ? null : () => _back(p), child: const Text('Take back')) : null),
          ], pad: const EdgeInsets.symmetric(vertical: 12)),
          boxed(context, [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: boxTitle('Invite someone')),
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: TextField(controller: _q, onChanged: (_) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 300), _search); }, decoration: const InputDecoration(isDense: true, filled: true, hintText: 'Friends and people who like this page', prefixIcon: Icon(Icons.search)))),
            for (final p in _found) _row(p, FilledButton.tonal(onPressed: _busy ? null : () => _role(p, add: true), child: const Text('Invite'))),
            if (_found.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text('No one found. They must be your friend or like this page.', style: TextStyle(fontSize: 13.5))),
          ], pad: const EdgeInsets.symmetric(vertical: 12)),
          boxed(context, [
            boxTitle('What each role can do'),
            for (final (n, t) in const [('Moderator', 'Answers messages, reviews and quote requests. Comments as the page, hides and deletes comments, and can mute someone.'), ('Editor', 'All of that, and writes, edits and deletes posts of the page.'), ('Admin', 'All of that, and blocks people, changes the page, sees the history, and invites or removes Editors and Moderators.'), ('Owner', 'Everything. Only the owner adds or removes Admins, and can give the page to a new owner.')])
              Padding(padding: const EdgeInsets.only(bottom: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: const TextStyle(fontWeight: FontWeight.w700)), Text(t, style: const TextStyle(fontSize: 13.5, height: 1.4))])),
            const Text('A new person joins only after accepting. A removed Admin can appeal to GoKonek within 30 days.', style: TextStyle(fontSize: 13.5, height: 1.4)),
          ]),
          if (_boss) boxed(context, [
            boxTitle('Give this page to a new owner'),
            if (_team.any((p) => p['role'] == 'admin')) OutlinedButton(onPressed: () async { if (await Native.push<bool>(PageOwnerPage(_id, '${mapOf(j!['space'])['title']}', [for (final p in _team) if (p['role'] == 'admin') p])) == true) await load(); }, child: const Text('Choose a new owner'))
            else const Text('Make someone an Admin first. Only an Admin of this page can become its owner.', style: TextStyle(height: 1.4)),
          ]),
        ]),
      );
}

/// Which of the owner's own posts show on the page. Only the owner decides.
class PageShowPage extends StatefulWidget {
  final int id;
  final List<Json> l;
  const PageShowPage(this.id, this.l, {super.key});
  @override
  State<PageShowPage> createState() => _PageShowPageState();
}

class _PageShowPageState extends State<PageShowPage> {
  Future<void> _set(Json x, bool on) async {
    setState(() => x['on'] = on);
    try { await _tell('show', widget.id, {'part': '${x['key']}', if (on) 'on': '1'}); } catch (e) { if (mounted) { setState(() => x['on'] = !on); Native.say(context, e); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Show my posts')),
        body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          boxed(context, [
            const Padding(padding: EdgeInsets.fromLTRB(16, 6, 16, 6), child: Text('Choose what customers see on your page. Only posts that everyone can already see are shown.', style: TextStyle(height: 1.4))),
            for (final x in widget.l) SwitchListTile(title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${x['n']} live'), value: x['on'] == true, onChanged: (v) => _set(x, v)),
          ], pad: const EdgeInsets.symmetric(vertical: 8)),
        ]),
      );
}

/// Invite friends with one tap, or people by email.
class PageInvitePage extends StatefulWidget {
  final String name;
  const PageInvitePage(this.name, {super.key});
  @override
  State<PageInvitePage> createState() => _PageInvitePageState();
}

class _PageInvitePageState extends State<PageInvitePage> with Asks, Loads {
  String _said = '';
  Json get _s => mapOf(j?['space']);
  @override
  Future<Json> read() => GkApi.get('space', {'t': 'page', 'u': widget.name});
  @override
  void got() {
    ask('emails', 'long', 'Email addresses', hint: 'One on each line', max: 100000);
    ask('agree', 'yes', 'These people know me or my business, and it is OK to email them');
  }

  void _all() => submit(() async {
        if (_s['state'] != 'in') { await GkApi.connect('page-like', whole(_s['id'])); _s['state'] = 'in'; }
        final r = await _tell('invite_all', whole(_s['id'])), n = whole(r['sent']);
        if (mounted) setState(() => _said = n == 0 ? 'All your friends were invited already.' : '$n friend${n == 1 ? '' : 's'} invited.');
      });

  void _mail() {
    if (!check({'emails': val('emails').contains('@') ? null : 'Add at least one email address', 'agree': asks['agree']!['v'] == true ? null : 'Please tick the box first'})) return;
    submit(() async {
      final r = await _tell('invite_mail', whole(_s['id']), {'emails': val('emails'), 'agree': '1'});
      if (!mounted) return;
      setState(() { asks['emails']!['v'] = ''; round++; });
      Native.say(context, '${r['message'] ?? 'Added to the line'}');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Invite people')),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          boxed(context, [
            boxTitle('Your friends'),
            const Text('Everyone gets one notification to like the page. You like the page first.', style: TextStyle(height: 1.4)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: sending ? null : _all, icon: const Icon(Icons.group_add_outlined), label: const Text('Invite all my friends'))),
            if (_said.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: SayLine(Icons.check_circle_outline, _said, _green)),
          ]),
          if (_s['role'] == 'admin') boxed(context, [
            boxTitle('By email'),
            q('emails'),
            q('agree'),
            SizedBox(width: double.infinity, child: OutlinedButton(onPressed: sending ? null : _mail, child: const Text('Invite by email'))),
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('The emails go out little by little. Each person can say no.', style: TextStyle(fontSize: 12.5))),
          ]),
        ]),
      );
}

/// Uses GoKonek as this page from now on; an empty one is the member again.
void useAs(Json page) => Native.as.value = {...page};

/// Who to be: the member, or one of the pages they may post for.
Future<void> chooseAs(BuildContext context) async {
  try {
    final r = await GkApi.get('page_tools', {'t': 'as'});
    if (r['ok'] != true) throw GkError('${r['error'] ?? 'No connection. Please try again.'}');
    if (!context.mounted) return;
    final l = maps(r['items']), now = Native.as.value['id'];
    if (l.isEmpty) return Native.say(context, 'You have no page to use yet.');
    final v = await showModalBottomSheet<Json>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Use GoKonek as', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      ListTile(leading: Avatar('${Native.me.value['avatar'] ?? ''}', 21), title: Text('${Native.me.value['name'] ?? 'Me'}'), subtitle: const Text('Your own account'), trailing: now == null ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(c, <String, dynamic>{})),
      for (final p in l) ListTile(leading: Avatar('${p['picture']}', 21), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: const Text('Page'), trailing: now == p['id'] ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(c, p)),
      const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 16), child: Text('As a page: new posts, likes and comments on public posts, and messages. In groups and events you are still yourself.', style: TextStyle(fontSize: 13, height: 1.4))),
    ]))));
    if (v != null && v['id'] != now) useAs(v);
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}

/// Stays under every screen while the member uses GoKonek as a page.
class AsBar extends StatelessWidget {
  const AsBar({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Json>(
        valueListenable: Native.as,
        builder: (context, p, _) => p.isEmpty ? const SizedBox.shrink() : Material(
          color: _navy,
          child: Padding(padding: const EdgeInsets.fromLTRB(12, 4, 4, 4), child: Row(children: [
            Avatar('${p['picture'] ?? ''}', 14),
            const SizedBox(width: 10),
            Expanded(child: Text('You are using GoKonek as ${p['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
            TextButton(style: TextButton.styleFrom(foregroundColor: Colors.white), onPressed: () => useAs({}), child: const Text('Switch back')),
          ])),
        ),
      );
}
