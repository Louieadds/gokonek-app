import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import 'api.dart';
import 'form.dart';
import 'join.dart';
import 'look.dart';
import 'more.dart';
import 'save.dart';
import 'share_out.dart';
import 'spaceedit.dart';
import 'place.dart';
import 'widgets.dart';

/// A member, group or page as on the website: cover, round picture, a few lines and one button.
class SocialCard extends StatefulWidget {
  final Json x;
  final VoidCallback? hide;
  final String hideWord;
  const SocialCard(this.x, {super.key, this.hide, this.hideWord = 'Remove from suggestions'});
  @override
  State<SocialCard> createState() => _SocialCardState();
}

class _SocialCardState extends State<SocialCard> {
  bool _busy = false;

  Future<void> _do(String action, String next) async {
    setState(() => _busy = true);
    try {
      if (action == 'group-join') {
        widget.x['state'] = await joinGroup(context, widget.x['id'] as int) ?? widget.x['state'];
      } else {
        await GkApi.connect(action, widget.x['id'] as int);
        widget.x['state'] = next;
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.x, c = Theme.of(context).colorScheme, b = actionOf(x), user = x['kind'] == 'user', s = '${x['state']}', cover = '${x['cover'] ?? ''}';
    final admin = x['admin'] == true, asks = x['asks'] as int? ?? 0, friends = x['friends'] as int? ?? 0, mutual = x['mutual'] as int? ?? 0;
    Widget line(IconData i, String t, {Color? color}) => Padding(padding: const EdgeInsets.only(top: 2), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(i, size: 13, color: color ?? c.onSurfaceVariant), const SizedBox(width: 4), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: color ?? c.onSurfaceVariant)))]));
    final lines = <Widget>[
      if (user) ...[
        if ('${x['city'] ?? ''}'.isNotEmpty) line(Icons.place_outlined, '${x['city']}'),
        if ('${x['work'] ?? ''}'.isNotEmpty) line(Icons.work_outline, '${x['work']}'),
        if (mutual > 0) line(Icons.people_outline, '$mutual mutual friend${mutual == 1 ? '' : 's'}', color: c.primary),
        if ('${x['city'] ?? ''}${x['work'] ?? ''}'.isEmpty && mutual == 0) line(Icons.alternate_email, '${x['sub']}'.replaceFirst('@', '')),
      ] else ...[
        line('${x['sub']}'.contains('Public') || x['kind'] == 'page' ? Icons.public : Icons.lock_outline, '${x['sub']}'),
        if (friends > 0) line(Icons.people_outline, '$friends friend${friends == 1 ? ' is a member' : 's are members'}', color: c.primary) else if ('${x['cat'] ?? ''}'.isNotEmpty) line(Icons.sell_outlined, '${x['cat']}'),
      ],
    ];
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => Native.open('${x['url']}'),
          child: Stack(children: [
            Positioned.fill(bottom: null, child: SizedBox(height: 74, child: cover.isEmpty ? const DecoratedBox(decoration: BoxDecoration(gradient: Look.fade)) : Pic(cover, height: 74, parts: 2))),
            Positioned.fill(
              top: 36,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(children: [
                  CircleAvatar(radius: 37, backgroundColor: c.surface, child: Avatar('${x['image']}', 34)),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [Flexible(child: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))), if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 3), child: Icon(Icons.verified, size: 15, color: Color(0xFF1D9BF0)))]),
                  ...lines.take(2),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: admin
                        ? FilledButton.tonal(style: FilledButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => Native.open('${x['url']}${asks > 0 ? '/settings/requests' : ''}'), child: Text(asks > 0 ? '$asks request${asks == 1 ? '' : 's'}' : 'Open'))
                        : b == null
                            ? OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => Native.open('${x['url']}'), child: Text(s == 'friends' ? 'Friends' : s == 'in' ? (x['kind'] == 'group' ? 'Joined' : 'Liked') : 'View'))
                            : b.$3 == 'none' || b.$3 == '' || b.$3 == 'follow'
                                ? OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: _busy ? null : () => _do(b.$2, b.$3), child: Text(b.$1, maxLines: 1))
                                : FilledButton.icon(style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)), onPressed: _busy ? null : () => _do(b.$2, b.$3), icon: Icon(user ? Icons.person_add_alt : x['kind'] == 'group' ? Icons.group_add_outlined : Icons.thumb_up_outlined, size: 17), label: Text(b.$1, maxLines: 1)),
                  ),
                ]),
              ),
            ),
            if (x['new'] == true) const Positioned(left: 8, top: 8, child: Badge2('New', Color(0xFF15803D))),
            if (widget.hide != null) Positioned(right: 0, top: 0, child: IconButton(tooltip: widget.hideWord, onPressed: widget.hide, icon: const CircleAvatar(radius: 13, backgroundColor: Color(0x99000000), child: Icon(Icons.close, size: 16, color: Colors.white)))),
          ]),
        ),
      ),
    );
  }
}

/// The choices on top of People, Groups and Pages.
class TopTabs extends StatelessWidget {
  final List<(String, int)> l; // name, number beside it
  final int at;
  final ValueChanged<int> onTap;
  const TopTabs(this.l, this.at, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      color: c.surface,
      height: 48,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
        for (final (i, x) in l.indexed)
          InkWell(
            onTap: () => onTap(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: i == at ? c.primary : Colors.transparent))),
              child: Row(children: [Text(x.$1, style: TextStyle(fontWeight: i == at ? FontWeight.w700 : FontWeight.w500, color: i == at ? c.primary : c.onSurface)), if (x.$2 > 0) Padding(padding: const EdgeInsets.only(left: 6), child: Badge(label: Text('${x.$2}')))]),
            ),
          ),
      ]),
    );
  }
}

/// Said when a list is empty, with one thing to do.
class Nothing extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final String? button;
  final VoidCallback? onTap;
  const Nothing({super.key, required this.icon, required this.title, this.text = '', this.button, this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: Look.card(context),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      child: Column(children: [
        CircleAvatar(radius: 32, backgroundColor: c.primary.withValues(alpha: .12), child: Icon(icon, size: 32, color: c.primary)),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
        if (text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant))),
        if (button != null) Padding(padding: const EdgeInsets.only(top: 14), child: FilledButton(onPressed: onTap, child: Text(button!))),
      ]),
    );
  }
}

Widget headline(String t, {String? all, VoidCallback? onAll}) => Padding(padding: const EdgeInsets.fromLTRB(14, 10, 4, 4), child: Row(children: [Expanded(child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), if (all != null) TextButton(onPressed: onAll, child: Text(all)) else const SizedBox(height: 36)]));

class PeoplePage extends StatefulWidget {
  final int at;
  const PeoplePage({super.key, this.at = 0});
  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  final _q = TextEditingController();
  late int _tab = widget.at;
  String _chip = '';
  Map<String, String> _f = {};
  Json _info = {};
  late Paged _data = _make();
  static const _t = ['suggest', 'requests', 'sent', 'friends'];

  bool get _find => _tab == 0 && (_q.text.trim().isNotEmpty || _f.isNotEmpty);
  Paged _make() => Paged('people',
      query: {'t': _find ? 'find' : _t[_tab], if (_find) ...{..._f, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()} else if (_tab == 0 && _chip.isNotEmpty) 'tab': _chip},
      saveAs: _find || _chip.isNotEmpty ? null : 'people_${_t[_tab]}',
      onFirst: (j) { if (j.containsKey('requests')) _info = j; })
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

  Future<void> _place() async {
    final p = await whereAmI();
    if (!mounted) return;
    if (p == null) return Native.say(context, 'Allow location for GoKonek in your phone settings, then try again.');
    try {
      await GkApi.post('/includes/ajax/users/location.php', {'latitude': '${p.$1}', 'longitude': '${p.$2}'});
      _again();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<void> _hide(Json x) async {
    final at = _data.items.indexOf(x);
    if (at < 0) return;
    final d = _data;
    d.items.removeAt(at);
    d.changed();
    Future<void> send(String what) => GkApi.post('/content/plugins/gk-invite/ajax.php', {'id': '${x['id']}', 'do': what}, headers: {'Origin': AppConfig.site});
    try {
      await send('hide');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: const Text('Removed from your suggestions'), action: SnackBarAction(label: 'Undo', onPressed: () { d.items.insert(at.clamp(0, d.items.length), x); d.changed(); send('undo').ignore(); })));
    } catch (e) {
      d.items.insert(at.clamp(0, d.items.length), x);
      d.changed();
      if (mounted) Native.say(context, e);
    }
  }

  Future<void> _decline(Json x) async {
    final d = _data;
    try { await GkApi.connect('friend-decline', x['id'] as int); d.items.remove(x); d.changed(); if (mounted) Native.say(context, 'Request removed'); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _filter() async {
    final city = TextEditingController(text: _f['city'] ?? '');
    var km = double.tryParse(_f['km'] ?? '') ?? 5000;
    final v = {..._f};
    final genders = [for (final g in (_info['genders'] as List? ?? [])) if (g is List) ('${g[0]}', '${g[1]}')];
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget pick(String title, String k, List<(String, String)> l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(spacing: 8, children: [for (final (a, b) in [('', 'Any'), ...l]) ChoiceChip(label: Text(b), selected: (v[k] ?? '') == a, onSelected: (_) => set(() => a.isEmpty ? v.remove(k) : v[k] = a))]),
          ]);
      return SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Find people', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Text('Distance: ${km >= 5000 ? 'Anywhere' : 'within ${km.round()} km'}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Slider(min: 25, max: 5000, divisions: 199, value: km, onChanged: (x) => set(() => km = x)),
          TextField(controller: city, decoration: const InputDecoration(labelText: 'City')),
          if (genders.isNotEmpty) pick('Gender', 'gender', genders),
          pick('Relationship', 'rel', const [('single', 'Single'), ('relationship', 'In a relationship'), ('married', 'Married'), ('complicated', "It's complicated"), ('separated', 'Separated'), ('divorced', 'Divorced'), ('widowed', 'Widowed')]),
          pick('Online', 'online', const [('online', 'Online now'), ('offline', 'Offline')]),
          pick('Verified', 'ok', const [('verified', 'Verified'), ('unverified', 'Not verified')]),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: OutlinedButton(onPressed: () { city.clear(); set(() { v.clear(); km = 5000; }); }, child: const Text('Clear'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Search')))]),
        ])),
      ));
    }));
    if (ok != true || !mounted) return;
    km >= 5000 ? v.remove('km') : v['km'] = '${km.round()}';
    city.text.trim().isEmpty ? v.remove('city') : v['city'] = city.text.trim();
    _f = v;
    _again();
  }

  Widget _empty() {
    if (_find) return const Nothing(icon: Icons.person_search_outlined, title: 'No people available for your search', text: 'Try fewer filters or a wider distance.');
    if (_tab == 1) return Nothing(icon: Icons.mail_outline, title: 'No new requests', button: 'Discover people', onTap: () { _tab = 0; _again(); });
    if (_tab == 2) return Nothing(icon: Icons.outbox_outlined, title: 'You have no pending requests', button: 'Discover people', onTap: () { _tab = 0; _again(); });
    if (_tab == 3) return Nothing(icon: Icons.people_outline, title: 'No friends yet', button: 'Discover people', onTap: () { _tab = 0; _again(); });
    if (_chip == 'nearby') return Nothing(icon: Icons.location_on_outlined, title: _info['no_place'] == true ? 'Turn on your location to see people nearby' : 'No one within 100 km yet', text: _info['no_place'] == true ? 'Your exact location is never shown to other members.' : 'Invite friends from your area.', button: 'Use my location', onTap: _place);
    if (_chip == 'city' && '${_info['city'] ?? ''}'.isEmpty) return Nothing(icon: Icons.location_city, title: 'Add your city to see people from the same place', button: 'Add my city', onTap: () => Native.open('${AppConfig.site}/settings/profile/location'));
    return Nothing(icon: Icons.people_outline, title: 'No one here yet', text: 'Invite your friends to join you here.', button: _chip.isEmpty ? null : 'See everyone', onTap: () { _chip = ''; _again(); });
  }

  /// The code of the invite link, to scan from this phone, and as a poster to print.
  Future<void> _qr(String url) => showModalBottomSheet<void>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 18), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Scan to join GoKonek', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Container(color: Colors.white, padding: const EdgeInsets.all(10), child: SizedBox(width: 230, height: 230, child: Pic(url, height: 230, fit: BoxFit.contain))),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () { Navigator.pop(c); savePhoto(context, url); }, child: const Text('Save the code'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () { Navigator.pop(c); savePhoto(context, '$url&poster=1'); }, child: const Text('Save a poster'))),
        ]),
      ]))));

  /// The member picks one friend, then sends the text from the phone's own messages app.
  Future<void> _text(String link) async {
    final x = await Native.pickContact!(), number = '${x?['number'] ?? ''}'.replaceAll(RegExp(r'[^0-9+]'), '');
    if (number.isEmpty) return;
    if (!await Native.launch('sms:$number?body=${Uri.encodeComponent('Join me on GoKonek: $link')}') && mounted) Native.say(context, 'No messages app on this phone. Copy the link instead.');
  }

  Widget _invite(BuildContext context) {
    final c = Theme.of(context).colorScheme, link = '${_info['link'] ?? ''}', v = _info['invite'] as Map?, next = v?['next'] as Map?;
    if (link.isEmpty) return const SizedBox();
    return Container(
      decoration: Look.card(context),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: Material(type: MaterialType.transparency, child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: CircleAvatar(backgroundColor: c.primary.withValues(alpha: .12), child: Icon(Icons.send_outlined, color: c.primary, size: 20)),
          title: const Text('Invite Friends', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(v == null ? 'Share your link' : '${v['joined']} joined · ${v['verified']} verified'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (next != null) ...[ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(minHeight: 8, value: ((next['pct'] as num?) ?? 0) / 100)), const SizedBox(height: 6), Text('${next['icon']} ${next['left']} more verified for the badge ${next['name']}'), const SizedBox(height: 8)],
            if ('${v?['amount'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('You get ${v!['amount']} for each verified friend.', style: const TextStyle(fontWeight: FontWeight.w700))),
            if ('${v?['earned'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Earned so far: ${v!['earned']}')),
            const Text('It counts when a real friend signs up from your link and gets verified. Fake or duplicate accounts do not count.', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: c.surfaceContainerHighest), child: Text(link, maxLines: 1, overflow: TextOverflow.ellipsis))),
              const SizedBox(width: 8),
              FilledButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: link)); if (context.mounted) Native.say(context, 'Link copied'); }, icon: const Icon(Icons.copy, size: 18), label: const Text('Copy')),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: FilledButton.tonalIcon(onPressed: () => shareLink(context, link, title: 'Join me on GoKonek'), icon: const Icon(Icons.ios_share, size: 18), label: const Text('Share'))),
              if ('${v?['qr'] ?? ''}'.isNotEmpty) ...[const SizedBox(width: 8), Expanded(child: OutlinedButton.icon(onPressed: () => _qr('${v!['qr']}'), icon: const Icon(Icons.qr_code_2, size: 20), label: const Text('QR code')))],
            ]),
            if (Native.pickContact != null) SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => _text(link), icon: const Icon(Icons.contacts_outlined, size: 19), label: const Text('Text a friend from my contacts'))),
          ],
        ),
      )),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('People')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          columns: 2,
          empty: '',
          header: ListenableBuilder(
            listenable: _data,
            builder: (context, _) => Column(children: [
              TopTabs([('Discover', 0), ('Friend Requests', _info['requests'] as int? ?? 0), ('Sent', _info['sent'] as int? ?? 0), ('Friends', 0)], _tab, (i) { _tab = i; _again(); }),
              if (_tab == 0) ...[
                Hero2(id: 'people', title: 'People', text: 'Find friends and meet new people', color: Look.blue, hint: 'Search people', search: _q, go: _again),
                Pills([
                  (_f.isEmpty ? 'Filters' : 'Filters (${_f.length})', _f.isNotEmpty, _filter),
                  for (final (k, l) in const [('', 'All'), ('nearby', 'Nearby'), ('new', 'New Members'), ('verified', 'Verified'), ('city', 'Same City')]) (l, !_find && _chip == k, () { _q.clear(); _f = {}; _chip = k; _again(); }),
                ]),
                if (!_find && _chip.isEmpty) _invite(context),
              ],
              headline(_find ? 'Search Results' : const ['People You May Know', 'Friend Requests', 'Friend Requests Sent', 'Your friends'][_tab], all: _find ? 'Clear' : null, onAll: () { _q.clear(); _f = {}; _again(); }),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) _empty(),
            ]),
          ),
          item: (_, x, __) => SocialCard(x, key: ObjectKey(x), hide: _tab == 0 && !_find && _info['hide'] == true ? () => _hide(x) : _tab == 1 && x['state'] == 'asked_me' ? () => _decline(x) : null, hideWord: _tab == 1 ? 'Decline' : 'Remove from suggestions'),
        ),
      );
}

/// Groups: discover with quick tabs and categories, the ones I joined, and mine.
class SpacesPage extends StatefulWidget {
  final int at;
  const SpacesPage({super.key, this.at = 0});
  @override
  State<SpacesPage> createState() => _SpacesPageState();
}

class _SpacesPageState extends State<SpacesPage> {
  final _q = TextEditingController();
  late int _tab = widget.at;
  String _chip = '', _privacy = '';
  int _cat = 0;
  List<Map> _cats = [];
  Map _n = {};
  late Paged _data = _make();
  static const _t = ['discover', 'mine', 'managed'];

  Paged _make() => Paged('groups',
      query: {'t': _t[_tab], if (_chip.isNotEmpty) 'tab': _chip, if (_cat > 0) 'cat': '$_cat', if (_privacy.isNotEmpty) 'privacy': _privacy, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()},
      saveAs: _chip.isEmpty && _cat == 0 && _privacy.isEmpty && _q.text.trim().isEmpty ? 'groups_${_t[_tab]}' : null,
      onFirst: (j) { final l = (j['cats'] as List? ?? []).whereType<Map>().toList(); if (l.isNotEmpty) _cats = l; if (j['counts'] is Map) _n = j['counts'] as Map; })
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

  Future<void> _create([int cat = 0]) async {
    final name = await Native.push<String>(SpaceNewPage('group', category: cat));
    if (name == null || !mounted) return;
    _tab = 2; _chip = ''; _again();
    await Native.push(SpacePage('group', name));
  }

  Future<void> _category() async {
    final v = await chooseOne(context, 'Categories', [['0', 'All'], for (final c in _cats) ['${c['id']}', '${c['name']}${(c['count'] as int? ?? 0) > 0 ? ' (${c['count']})' : ''}']], '$_cat');
    if (v == null) return;
    _cat = int.tryParse(v) ?? 0;
    _again();
  }

  static IconData _icon(String s) => const {'store': Icons.storefront_outlined, 'map-marker-alt': Icons.place_outlined, 'briefcase': Icons.work_outline, 'chart-line': Icons.show_chart, 'home': Icons.home_outlined, 'tools': Icons.handyman_outlined, 'gamepad': Icons.sports_esports_outlined, 'music': Icons.music_note_outlined, 'film': Icons.movie_outlined, 'camera': Icons.photo_camera_outlined, 'book': Icons.menu_book_outlined, 'utensils': Icons.restaurant_outlined}[s] ?? Icons.groups_outlined;

  @override
  Widget build(BuildContext context) {
    final searching = _q.text.trim().isNotEmpty || _cat > 0 || _privacy.isNotEmpty;
    final name = _cats.where((c) => c['id'] == _cat).firstOrNull?['name'];
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Groups')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Create Group')),
      body: PagedList(
        _data,
        key: ObjectKey(_data),
        columns: 2,
        empty: '',
        header: ListenableBuilder(
          listenable: _data,
          builder: (context, _) => Column(children: [
            TopTabs([('Discover', 0), ('Joined Groups', _n['invites'] as int? ?? 0), ('My Groups', _n['requests'] as int? ?? 0)], _tab, (i) { _tab = i; _chip = ''; _cat = 0; _privacy = ''; _q.clear(); _again(); }),
            Hero2(id: 'groups', title: 'Groups', text: 'Discover groups', color: Look.blue, hint: 'Search for groups', search: _q, go: _again),
            if (_tab == 0)
              Pills([
                (_cat > 0 ? '$name' : 'Categories', _cat > 0, _category),
                for (final (k, l) in const [('', 'All'), ('popular', 'Popular'), ('active', 'Most Active'), ('new', 'New Groups'), ('friends', "Friends' Groups")]) (l, _chip == k, () { _chip = k; _again(); }),
                ('Public only', _privacy == 'public', () { _privacy = _privacy == 'public' ? '' : 'public'; _again(); }),
              ]),
            if (_tab == 1)
              Pills([for (final (k, l, n) in [('', 'Joined', 0), ('invites', 'Invitations', _n['invites'] as int? ?? 0), ('pending', 'Pending', _n['pending'] as int? ?? 0)]) (n > 0 ? '$l ($n)' : l, _chip == k, () { _chip = k; _again(); })]),
            headline(searching ? 'Search Results' : _tab == 0 ? 'Discover' : _tab == 1 ? 'Joined Groups' : 'My Groups', all: searching ? 'Clear' : null, onAll: () { _q.clear(); _cat = 0; _privacy = ''; _again(); }),
            if (_data.loaded && _data.items.isEmpty && !_data.busy) ...[
              if (searching) Nothing(icon: Icons.search_off, title: 'No groups found', text: 'Try another word or fewer filters.')
              else if (_chip == 'invites') const Nothing(icon: Icons.mail_outline, title: 'No invitations', text: 'Groups your friends invite you to will show here.')
              else if (_chip == 'pending') const Nothing(icon: Icons.schedule, title: 'No pending requests', text: 'Closed groups you asked to join will show here.')
              else if (_tab == 1) Nothing(icon: Icons.groups_outlined, title: 'You have not joined a group yet', button: 'Discover groups', onTap: () { _tab = 0; _again(); })
              else Nothing(icon: Icons.groups_outlined, title: _tab == 2 ? 'You have no group yet' : 'No groups here yet', text: _tab == 2 ? 'Create one and invite your friends.' : 'Be the first to start one and invite your friends.', button: 'Create Group', onTap: _create),
              if (!searching && _tab != 1 && _cats.isNotEmpty) ...[
                headline('Ideas for your first group'),
                for (final c in _cats.where((c) => const [19, 20, 22, 23, 34, 37].contains(c['id'])))
                  Container(
                    decoration: Look.card(context),
                    margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: Material(type: MaterialType.transparency, child: ListTile(
                      leading: CircleAvatar(backgroundColor: Look.blue.withValues(alpha: .12), child: Icon(_icon('${c['icon']}'), color: Look.on(context, Look.blue))),
                      title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Start this group'), trailing: const Icon(Icons.chevron_right), onTap: () => _create(c['id'] as int))),
                  ),
              ],
            ],
          ]),
        ),
        item: (_, x, __) => SocialCard(x, key: ObjectKey(x)),
      ),
    );
  }
}
