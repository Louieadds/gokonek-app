import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'pick_map.dart';
import 'video.dart';
import 'widgets.dart';
import 'files.dart';

const _ajax = '/includes/ajax/ads/campaign.php';
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
List<List> _rows(dynamic l) => [for (final x in (l as List? ?? [])) if (x is List) x];
Future<Json> _get(String t, [Map<String, String> q = const {}]) async {
  final j = await GkApi.get('ads', {'t': t, ...q});
  if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}', j['verify'] == true ? 'verify' : '');
  return j;
}

/// Money the way the site writes it: ₱1,250.00
String adMoney(String symbol, num n) {
  final p = n.toStringAsFixed(2).split('.');
  return '$symbol${p[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},')}.${p[1]}';
}

/// The most an ad can cost and what that buys. [price] is for one result; 0 when the ad has no price of its own.
({double total, int many, bool always}) adPlan({required bool daily, required bool ongoing, required double amount, required int days, required double each}) {
  final always = daily && ongoing, total = daily ? amount * (always ? 1 : days) : amount;
  return (total: total, many: each > 0 ? (total / each + 1e-6).floor() : 0, always: always);
}

const _stateColors = {'active': Color(0xFF15803D), 'scheduled': Color(0xFF1D4ED8), 'paused': Color(0xFFB45309), 'pending': Color(0xFF7C3AED), 'declined': Color(0xFFB91C1C)};
Widget _box(BuildContext c, List<Widget> l) => Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), padding: const EdgeInsets.all(16), decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l)));
Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)));
Widget _small(BuildContext c, String t) => Text(t, style: TextStyle(fontSize: 13, height: 1.4, color: Theme.of(c).colorScheme.onSurfaceVariant));

/// Shown instead of a page that did not load; a member who is not verified yet gets the way to do it.
Widget _sorry(Object e, VoidCallback again) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.campaign_outlined, size: 44),
      const SizedBox(height: 12),
      Text(e is GkError ? e.message : 'No connection. Please try again.', textAlign: TextAlign.center),
      const SizedBox(height: 14),
      if (e is GkError && e.code == 'verify') FilledButton(onPressed: () => Native.open('${AppConfig.site}/settings/verification'), child: const Text('Get verified')) else FilledButton.tonal(onPressed: again, child: const Text('Try again')),
    ])));

/// My ads: how they do, pause, resume, change, copy, delete.
class AdsPage extends StatefulWidget {
  final String at;
  const AdsPage({super.key, this.at = ''});
  @override
  State<AdsPage> createState() => _AdsPageState();
}

class _AdsPageState extends State<AdsPage> {
  Json? _top;
  List<Json> _l = [];
  late String _s = widget.at;
  int _page = 0;
  bool _more = false, _busy = false;
  Object? _bad;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (_s.isEmpty) {
      final j = await Saved.read('ads');
      if (mounted && _top == null && j != null) setState(() { _top = j; _l = _maps(j['items']); });
    }
    await _load();
  }

  Future<void> _load({bool next = false}) async {
    if (_busy && next) return;
    final s = _s;
    setState(() { _busy = true; _bad = null; });
    try {
      final j = await _get('list', {if (s.isNotEmpty) 's': s, if (next) 'page': '${_page + 1}'});
      if (!mounted || s != _s) return;
      if (!next && s.isEmpty) Saved.write('ads', j).ignore();
      setState(() { _page = next ? _page + 1 : 0; if (!next) _top = j; _l = [if (next) ..._l, ..._maps(j['items'])]; _more = j['more'] == true; });
    } catch (e) {
      if (mounted && s == _s) { if (_top == null) { setState(() => _bad = e); } else { Native.say(context, e); } }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _tab(String s) { setState(() { _s = s; _l = []; _more = false; }); _load(); }
  Future<void> _new([int? id]) async { if (await Native.push<bool>(AdFormPage(id: id)) == true && mounted) _tab(''); }

  Future<void> _do(String act, Json a) async {
    if (act == 'delete' && !await sure(context, 'Delete this ad?', 'Delete', text: 'Its numbers are deleted too. This cannot be undone.')) return;
    if (!mounted) return;
    try {
      final j = await GkApi.post(_ajax, {'do': act, 'id': '${a['id']}'});
      if (!mounted) return;
      if (act == 'copy') { final id = int.tryParse('${j['id']}'); if (id != null) await _new(id); }
      await _load();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  void _menu(Json a) => showModalBottomSheet<void>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (x) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (icon, t, go) in <(IconData, String, VoidCallback)>[
          (Icons.bar_chart, 'Report', () => Native.open('${AppConfig.site}/ads?report=${a['id']}')),
          if (a['goal'] == 'lead') (Icons.assignment_outlined, 'Forms received', () => Native.push(LeadsPage(a['id'] as int))),
          (Icons.edit_outlined, 'Edit', () => _new(a['id'] as int)),
          (Icons.copy_outlined, 'Make a copy', () => _do('copy', a)),
          if ('${a['talk']}'.isNotEmpty) (Icons.mode_comment_outlined, 'Reactions and comments', () => Native.open('${a['talk']}')),
          (Icons.delete_outline, 'Delete', () => _do('delete', a)),
        ]) ListTile(leading: Icon(icon), title: Text(t), onTap: () { Navigator.pop(x); go(); }),
      ])));

  Widget _num(String n, String t) => Expanded(child: Column(children: [Text(n, maxLines: 1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), Text(t, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant))]));

  Widget _ad(Json a) {
    final c = Theme.of(context).colorScheme, st = '${a['state']}', third = a['third'] as List, col = Look.on(context, _stateColors[st] ?? const Color(0xFF64748B));
    return Container(margin: const EdgeInsets.fromLTRB(10, 0, 10, 10), clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: Material(type: MaterialType.transparency, child: InkWell(
      onTap: () => Native.open('${AppConfig.site}/ads?report=${a['id']}'),
      child: Padding(padding: const EdgeInsets.all(13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 64, height: 64, child: '${a['image']}'.startsWith('http') ? Pic('${a['image']}', height: 64, parts: 5) : ColoredBox(color: c.surfaceContainerHighest, child: Icon('${a['video']}'.isEmpty ? Icons.campaign_outlined : Icons.play_circle_outline, color: c.primary)))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${(_top?['names'] as Map?)?[st] ?? st}${a['sample'] == true ? ' · Sample' : ''}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: col)),
            Text('${a['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w700)),
            _small(context, '${a['kind']} · ${a['when']}'),
          ])),
          IconButton(tooltip: 'More for this ad', onPressed: () => _menu(a), icon: const Icon(Icons.more_vert)),
        ]),
        if ('${a['why']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${a['why']}', style: TextStyle(color: c.error, fontSize: 13.5))),
        if (a['broke'] == true) Row(children: [Expanded(child: Text('Not showing: your wallet is empty.', style: TextStyle(color: c.error, fontSize: 13.5))), TextButton(onPressed: () => Native.open('${AppConfig.site}/wallet'), child: const Text('Add funds'))]),
        const SizedBox(height: 12),
        Row(children: [_num(count(a['views'] as int), 'Views'), _num(count(a['clicks'] as int), 'Clicks'), _num('${third[0]}', '${third[1]}')]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: ((a['percent'] as num) / 100).clamp(0, 1).toDouble(), minHeight: 6)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${a['spent']}', style: const TextStyle(fontWeight: FontWeight.w700)), if ('${a['budget']}'.isNotEmpty) TextSpan(text: ' of ${a['budget']}'), if ('${a['daily']}'.isNotEmpty) TextSpan(text: '\n${a['daily']} per day')]), style: const TextStyle(fontSize: 13, height: 1.4))),
          if (st == 'active' || st == 'scheduled') OutlinedButton.icon(onPressed: () => _do('stop', a), icon: const Icon(Icons.pause, size: 18), label: const Text('Pause'))
          else if (st == 'paused') FilledButton.icon(onPressed: () => _do('resume', a), icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Resume'))
          else if (st == 'declined') FilledButton(onPressed: () => _new(a['id'] as int), child: const Text('Change it')),
        ]),
      ])),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final t = _top;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Ads Manager')),
      floatingActionButton: t == null ? null : FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: const Text('Create Ad')),
      body: t == null
          ? (_bad == null ? const Center(child: CircularProgressIndicator()) : _sorry(_bad!, _load))
          : RefreshIndicator(onRefresh: _load, child: NotificationListener<ScrollNotification>(
              onNotification: (n) { if (_more && !_busy && n.metrics.extentAfter < 500) _load(next: true); return false; },
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 96), children: [
                _box(context, [
                  Row(children: [_num('${t['wallet']}', 'Wallet'), _num('${t['running']}', 'Running now'), _num('${t['spent']}', 'Spent on all ads')]),
                  const SizedBox(height: 8),
                  Align(child: TextButton.icon(onPressed: () => Native.open('${AppConfig.site}/wallet'), icon: const Icon(Icons.account_balance_wallet_outlined, size: 18), label: const Text('Add funds'))),
                ]),
                Pills([for (final x in _rows(t['tabs'])) ('${x[1]} ${x[2]}', _s == '${x[0]}', () => _tab('${x[0]}'))]),
                for (final a in _l) _ad(a),
                if (_busy && _l.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
                if (!_busy && _l.isEmpty) Padding(padding: const EdgeInsets.all(28), child: Column(children: [const Icon(Icons.campaign_outlined, size: 44), const SizedBox(height: 10), const Text('Your first ad takes about 2 minutes', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text(t['review'] == true ? 'Choose what to promote, set a budget, and we show it after a quick check.' : 'Choose what to promote and set a budget. It runs as soon as you publish.', textAlign: TextAlign.center)])),
                if (_more && _busy && _l.isNotEmpty) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
              ]),
            )),
    );
  }
}

/// The people who sent the form of one ad.
class LeadsPage extends StatefulWidget {
  final int id;
  const LeadsPage(this.id, {super.key});
  @override
  State<LeadsPage> createState() => _LeadsPageState();
}

class _LeadsPageState extends State<LeadsPage> {
  Json? _j;
  Object? _bad;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { final j = await _get('leads', {'id': '${widget.id}'}); if (mounted) setState(() { _j = j; _bad = null; }); } catch (e) { if (mounted) setState(() => _bad = e); }
  }

  Future<void> _del(Json x) async {
    if (!await sure(context, 'Delete this form?', 'Delete')) return;
    try { await GkApi.post(_ajax, {'do': 'lead_delete', 'id': '${x['id']}'}); if (mounted) setState(() => (_j!['items'] as List).removeWhere((y) => y['id'] == x['id'])); } catch (e) { if (mounted) Native.say(context, e); }
  }

  @override
  Widget build(BuildContext context) {
    final j = _j, l = _maps(j?['items']);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Forms received'), actions: [
        if (l.isNotEmpty) PopupMenuButton<String>(tooltip: 'Download', icon: const Icon(Icons.download_outlined), onSelected: (k) => openFile(context, '${j!['export']}$k'), itemBuilder: (_) => const [PopupMenuItem(value: 'pdf', child: Text('PDF')), PopupMenuItem(value: 'docx', child: Text('Word')), PopupMenuItem(value: 'xlsx', child: Text('Excel'))]),
      ]),
      body: j == null
          ? (_bad == null ? const Center(child: CircularProgressIndicator()) : _sorry(_bad!, () { setState(() => _bad = null); _load(); }))
          : RefreshIndicator(onRefresh: _load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 30), children: [
              _box(context, [Text('${j['title']}', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)), const SizedBox(height: 4), _small(context, l.isEmpty ? 'No one has sent the form yet.' : 'Use these details only to answer the people who sent them. You can delete them any time.')]),
              for (final x in l) _box(context, [
                Row(children: [
                  Expanded(child: InkWell(onTap: '${x['user']}'.isEmpty ? null : () => Native.open('${AppConfig.site}/${x['user']}'), child: Text('${x['name']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)))),
                  IconButton(tooltip: 'Delete', onPressed: () => _del(x), icon: const Icon(Icons.delete_outline)),
                ]),
                _small(context, ['${x['when']}', '${x['city']}'].where((s) => s.isNotEmpty).join(' · ')),
                if ('${x['answer']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_small(context, '${j['question']}'), Text('${x['answer']}')])),
                Wrap(spacing: 8, children: [
                  if ('${x['phone']}'.isNotEmpty) ActionChip(avatar: const Icon(Icons.phone, size: 17), label: Text('${x['phone']}'), onPressed: () => Native.open('tel:${x['phone']}')),
                  if ('${x['email']}'.isNotEmpty) ActionChip(avatar: const Icon(Icons.copy, size: 17), label: Text('${x['email']}', overflow: TextOverflow.ellipsis), onPressed: () { Clipboard.setData(ClipboardData(text: '${x['email']}')); Native.say(context, 'Email copied'); }),
                ]),
              ]),
            ])),
    );
  }
}

/// Create or change an ad in four steps: what, how it looks, who sees it, how much.
class AdFormPage extends StatefulWidget {
  final int? id;
  /// A post, event or GoBusiness listing chosen before this page opened.
  final String post, event, shop;
  const AdFormPage({super.key, this.id, this.post = '', this.event = '', this.shop = ''});
  @override
  State<AdFormPage> createState() => _AdFormPageState();
}

class _AdFormPageState extends State<AdFormPage> {
  Json? _j;
  Object? _bad;
  int _step = 0, _round = 0;
  bool _busy = false, _picking = true;
  String? _wrong;
  final _scroll = ScrollController();
  bool get _edit => widget.id != null;

  // the answers
  String _pick = '', _url = '', _post = '', _page = '', _group = '', _event = '', _shop = '';
  final Json _phone = {'n': 'goal_phone', 'type': 'tel', 'label': 'Phone number', 'hint': '0917 000 0000', 'help': 'Everyone who sees the ad can see this number.', 'max': 20, 'v': ''};
  final Json _ask = {'n': 'goal_ask', 'type': 'many', 'label': 'What should people fill in? Their name is always asked.', 'opts': [['phone', 'Phone number'], ['email', 'Email'], ['city', 'City']], 'v': <dynamic>['phone']};
  final Json _question = {'n': 'q', 'type': 'text', 'label': 'Your own question (optional)', 'hint': 'What laptop problem do you have?', 'max': 120, 'v': ''};
  final Json _thanks = {'n': 't', 'type': 'text', 'label': 'Message after they send it (optional)', 'hint': 'Thank you! We will call you today.', 'max': 160, 'v': ''};
  final Json _headline = {'n': 'h', 'type': 'text', 'label': 'Headline', 'hint': 'Short and clear', 'max': 80, 'v': '', 'help': 'Best: 40 letters or less. Small places cut long headlines.'};
  final Json _text = {'n': 'x', 'type': 'long', 'label': 'Text', 'hint': 'Tell people about what you offer', 'max': 200, 'v': '', 'help': 'Best: 90 letters or less. Reels show only the first lines.'};
  final Json _cta = {'n': 'c', 'type': 'pick', 'label': 'Button', 'v': 'learn_more', 'opts': [['learn_more', 'Learn More'], ['shop_now', 'Shop Now'], ['sign_up', 'Sign Up'], ['watch_more', 'Watch More'], ['contact_us', 'Contact Us'], ['book_now', 'Book Now'], ['buy_now', 'Buy Now']]};
  final _files = <String, List<String>?>{'image': null, 'video': null, 'reel_image': null, 'reel_video': null}; // [saved name, address or phone path]
  final _products = <String>[];
  final _versions = <Json>[];
  String _where = 'ph', _city = '';
  List? _pin;
  double _radius = 25;
  List<String> _countries = [], _interests = [], _groups = [], _places = [];
  int _min = 0, _max = 0;
  String _gender = 'all', _relation = 'all', _words = '';
  bool _auto = true, _allPlaces = true, _byView = false, _daily = true, _ongoing = false, _later = false;
  final Json _name = {'n': 'n', 'type': 'text', 'label': 'Name of this ad (optional)', 'help': 'Only you can see this name.', 'max': 60, 'v': ''};
  final _money = TextEditingController(text: '50');
  int _days = 7, _reach = 0;
  DateTime? _start, _end; // Philippine time
  Timer? _wait;

  // goal, kind of ad, picture, title, what it does
  static const _cards = <(String, String, String, IconData, String, String)>[
    ('post', 'post', '', Icons.rocket_launch_outlined, 'A post', 'Show your post to more people'), ('product', 'url', 'product', Icons.shopping_bag_outlined, 'Products', 'Show your products side by side'),
    ('url', 'url', '', Icons.link, 'Website', 'Send people to a link'), ('message', 'url', 'message', Icons.chat_outlined, 'Messages', 'People chat with you'), ('call', 'url', 'call', Icons.call_outlined, 'Calls', 'People call your number'),
    ('like', 'page', 'like', Icons.thumb_up_outlined, 'Page likes', 'Get more people to like your page'), ('page', 'page', '', Icons.flag_outlined, 'Your page', 'Get more people to your page'),
    ('join', 'group', 'join', Icons.groups_outlined, 'Group members', 'Get more people to join your group'), ('group', 'group', '', Icons.groups_outlined, 'Your group', 'Bring in new members'),
    ('event', 'event', 'event', Icons.event_outlined, 'Your event', 'Get more people interested in your event'), ('eventvisit', 'event', '', Icons.event_outlined, 'Event page', 'Get more people to open your event'),
    ('lead', 'url', 'lead', Icons.assignment_outlined, 'Forms', 'People send you their name and number'), ('video', 'url', 'video', Icons.play_circle_outline, 'Video views', 'More people watch your video'),
    ('app', 'url', 'app', Icons.install_mobile_outlined, 'App installs', 'Send people to your app'), ('gobusiness', 'gobusiness', '', Icons.business_center_outlined, 'GoBusiness', 'Promote a business listing'),
  ];
  static const _pays = {'like': 'for each new page like', 'join': 'for each new member', 'event': 'for each person who presses Interested', 'message': 'for each person who messages you', 'call': 'for each person who presses Call Now', 'lead': 'for each form you receive', 'video': 'for each time someone watches 15 seconds, or the whole video if it is shorter'};

  Map get _goals => _j?['goals'] is Map ? _j!['goals'] as Map : {};
  bool _open((String, String, String, IconData, String, String) c) => c.$1 == 'gobusiness' ? _rows(_j?['shops']).isNotEmpty || _shop.isNotEmpty : c.$3.isEmpty ? c.$1 == 'url' || c.$1 == 'post' || c.$1 == _pick || !_goals.containsKey(const {'page': 'like', 'group': 'join', 'eventvisit': 'event'}[c.$1]) : _goals.containsKey(c.$3);
  (String, String, String, IconData, String, String)? get _card => _cards.where((c) => c.$1 == _pick).firstOrNull;
  String get _goal => _card?.$3 ?? '';
  String get _type => _card?.$2 ?? '';
  double _d(String k) => (_j?[k] as num? ?? 0).toDouble();
  double get _price => ((_goals[_goal] as Map?)?['price'] as num? ?? 0).toDouble();
  bool get _simple => _auto && _j?['auto'] == true;
  String get _bid => _price > 0 ? (_byView && !_simple ? 'view' : 'result') : (_byView && !_simple ? 'view' : 'click');
  double get _each => _bid == 'view' ? _d('view') : _bid == 'result' ? _price : _d('click');
  double get _amount => double.tryParse(_money.text.replaceAll(',', '').trim()) ?? 0;
  String _peso(num n) => adMoney('${_j?['symbol'] ?? '₱'}', n);
  static DateTime get _now => DateTime.now().toUtc().add(const Duration(hours: 8)); // the site's ads run on Philippine time
  DateTime get _from => _edit || _later ? (_start ?? _now.add(const Duration(days: 1))) : _now;
  DateTime get _to => _edit ? (_end ?? _now) : _from.add(Duration(days: _days));

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _wait?.cancel(); _money.dispose(); _scroll.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _bad = null);
    try {
      final j = await _get('form', {if (_edit) 'id': '${widget.id}'});
      if (!mounted) return;
      _j = j;
      _reach = (j['reach'] as num? ?? 0).toInt();
      _auto = j['auto'] == true;
      _places = [for (final p in _rows(j['places'])) '${p[0]}'];
      _countries = ['${j['ph']}'];
      final n = j['now'];
      if (n is Map) {
        _fill(Map<String, dynamic>.from(n));
      } else if (widget.post.isNotEmpty) { _pick = 'post'; _post = '${AppConfig.site}/posts/${widget.post}'; _picking = false; }
      else if (widget.event.isNotEmpty) { _pick = _goals.containsKey('event') ? 'event' : 'eventvisit'; _event = widget.event; _picking = false; }
      else if (widget.shop.isNotEmpty) { _pick = 'gobusiness'; _setShop(widget.shop); _picking = false; }
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _bad = e);
    }
  }

  void _fill(Json n) {
    List<String> s(String k) => [for (final x in (n[k] as List? ?? [])) '$x'];
    List<String>? f(dynamic x) => x is List && x.length > 1 ? ['${x[0]}', '${x[1]}'] : null;
    final g = '${n['goal']}', t = '${n['type']}';
    _pick = _cards.where((c) => g.isNotEmpty ? c.$3 == g : c.$2 == t && c.$3.isEmpty).firstOrNull?.$1 ?? 'url';
    _picking = false;
    _url = '${n['url']}'; _post = '${n['post']}'; _page = '${n['page']}'; _group = '${n['group']}'; _event = '${n['event']}'; _shop = '${n['shop']}';
    _phone['v'] = '${n['phone']}'; _ask['v'] = <dynamic>[...s('ask')]; _question['v'] = '${n['question']}'; _thanks['v'] = '${n['thanks']}'; _headline['v'] = '${n['title']}'; _text['v'] = '${n['text']}'; _cta['v'] = '${n['cta']}'; _name['v'] = '${n['name']}';
    _products.addAll(s('products'));
    for (final k in _files.keys.toList()) { _files[k] = f(n[k]); }
    for (final v in _maps(n['versions'])) { _versions.add(_version('${v['id']}', '${v['title']}', '${v['text']}', f(v['image']))); }
    _where = '${n['where']}'; _countries = s('countries'); _city = '${n['city']}'; _radius = (n['radius'] as num).toDouble().clamp(1, 100).toDouble();
    if (n['lat'] is num && n['lng'] is num) _pin = [n['lat'], n['lng']];
    _min = n['min'] as int; _max = n['max'] as int; _gender = '${n['gender']}'; _relation = '${n['relationship']}'; _interests = s('interests'); _groups = s('groups'); _words = '${n['words']}';
    final all = _places.length;
    _places = s('places'); _allPlaces = _places.length >= all;
    _auto = _auto && n['mode'] == 'auto'; _byView = n['bidding'] == 'view'; _daily = n['budget_type'] == 'daily'; _ongoing = n['ongoing'] == true;
    final b = n['budget'] as num; _money.text = b == b.roundToDouble() ? '${b.round()}' : '$b';
    _start = DateTime.tryParse('${n['start']}Z'); _end = DateTime.tryParse('${n['end']}Z');
  }

  Json _version(String id, String t, String x, List<String>? img) => {'id': id, 't': <String, dynamic>{'n': 'vt', 'type': 'text', 'label': 'Headline', 'max': 80, 'v': t}, 'x': <String, dynamic>{'n': 'vx', 'type': 'long', 'label': 'Text', 'max': 200, 'v': x}, 'img': img};
  void _setShop(String code) {
    _shop = code;
    final s = _rows(_j?['shops']).where((x) => x[0] == code).firstOrNull;
    if (s != null && '${_headline['v']}'.isEmpty) { _headline['v'] = '${s[1]}'; if ('${_text['v']}'.isEmpty) _text['v'] = '${s[3]}'; }
  }

  void _choose(String k) => setState(() {
        _pick = k; _picking = false; _wrong = null;
        if (!_edit && const ['learn_more', 'sign_up', 'watch_more'].contains(_cta['v'])) _cta['v'] = const {'lead': 'sign_up', 'video': 'watch_more'}[_goal] ?? 'learn_more';
      });

  String _link() { final v = _url.trim(); return v.isEmpty || RegExp(r'^https?://', caseSensitive: false).hasMatch(v) ? v : 'https://$v'; }

  String? _check(int n) {
    final t = _type, g = _goal, u = Uri.tryParse(_link());
    switch (n) {
      case 0:
        if (_picking || t.isEmpty) return 'Choose what you want to promote.';
        if (g == 'call' && !RegExp(r'^\+?\d{7,15}$').hasMatch('${_phone['v']}'.replaceAll(RegExp(r'[^\d+]'), ''))) return 'Enter the phone number people will call.';
        if (g == 'lead' && (_ask['v'] as List).isEmpty && '${_question['v']}'.trim().isEmpty) return 'Choose what your form will ask.';
        if (g == 'product' && _products.isEmpty) return 'Choose at least one product.';
        if (g == 'app' && !const ['play.google.com', 'apps.apple.com'].contains(u?.host.toLowerCase())) return 'Paste the Google Play or App Store link of your app.';
        if (t == 'url' && g.isEmpty && !(u?.host ?? '').contains('.')) return 'Enter the website link you want to promote.';
        if (t == 'post' && !RegExp(r'/posts/\d+/?$').hasMatch(_post.trim())) return 'Choose a post or paste its link.';
        if (t == 'page' && _page.isEmpty) return 'Choose the page you want to promote.';
        if (t == 'group' && _group.isEmpty) return 'Choose the group you want to promote.';
        if (t == 'event' && _event.isEmpty) return 'Choose the event you want to promote.';
        if (t == 'gobusiness' && _shop.isEmpty) return 'Choose a GoBusiness listing.';
      case 1:
        if (t == 'post' || g == 'product') return null;
        if ('${_headline['v']}'.trim().isEmpty) return 'Add a headline.';
        if (g == 'video' && _files['video'] == null) return 'Add the video you want people to watch.';
        if (_files['image'] == null && _files['video'] == null && _cover().isEmpty) return 'Add a photo or a video.';
      case 2:
        if (t != 'post' && !_simple && !_allPlaces && _places.isEmpty) return 'Choose at least one place to show your ad.';
        if (_where == 'near' && _city.trim().isEmpty && _pin == null) return 'Type a city, or tap the map to place your pin.';
        if (_where == 'countries' && _countries.isEmpty) return 'Choose at least one country.';
        if (_words.split(',').where((w) => w.trim().isNotEmpty).length > 10) return 'Use up to 10 keywords.';
      case 3:
        if (_amount < [_d('click'), _d('view'), _price].reduce((a, b) => a > b ? a : b)) return 'Enter your budget.';
        final least = _d(_daily ? 'min_daily' : 'min_total');
        if (_amount < least) return 'The lowest budget is ${_peso(least)}.';
        if (_edit && !(_daily && _ongoing) && !_to.isAfter(_from.isAfter(_now) ? _from : _now)) return 'The end must be after the start and after today.';
        if (!_edit && _amount > _d('wallet')) return 'Your wallet has ${_peso(_d('wallet'))}. Add funds or lower the budget.';
    }
    return null;
  }

  void _go(int n) {
    FocusScope.of(context).unfocus();
    for (var i = _step; i < n; i++) { final w = _check(i); if (w != null) { setState(() { _step = i; _wrong = w; }); return Native.say(context, w); } }
    setState(() { _step = n; _wrong = null; });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (n == 2) _count();
  }

  String _stamp(DateTime d) => d.toIso8601String().substring(0, 16);
  List<String> get _lands => _where == 'ph' ? ['${_j!['ph']}'] : _countries;
  Map<String, List<String>> _audience() => {
        'countries[]': _lands, 'gender': [_simple ? 'all' : _gender], 'relationship': [_simple ? 'all' : _relation], 'city': [_where == 'near' ? _city.split(',').first.trim() : ''], 'lat': [_where == 'near' && _pin != null ? '${_pin![0]}' : ''], 'lng': [_where == 'near' && _pin != null ? '${_pin![1]}' : ''],
        'radius': [_where == 'near' ? '${_radius.round()}' : '0'], if (!_simple) ...{'interests[]': _interests, 'groups[]': _groups}, 'age_min': ['$_min'], 'age_max': ['$_max'],
      };

  /// How many people this audience has, a moment after the last change.
  void _count() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 600), () async {
      try {
        final j = await GkApi.submit({'url': '${AppConfig.site}$_ajax', 'kind': 'site'}, {'do': ['potential_reach'], ..._audience()}, const {});
        if (mounted && j['value'] is num) setState(() => _reach = (j['value'] as num).toInt());
      } catch (_) {/* the last number stays */}
    });
  }

  void _aud(VoidCallback f) { setState(f); _count(); }

  Map<String, List<String>> _values() {
    final post = _type == 'post', g = _goal, a = _audience();
    String f(String k) => _files[k]?[0] ?? '';
    final title = '${_headline['v']}'.trim(), named = '${_name['v']}'.trim();
    final auto = [title, if (post) '${_rows(_j!['posts']).where((p) => p[0] == _post).firstOrNull?[1] ?? ''}', if (g == 'product') '${_chosen().firstOrNull?[1] ?? ''}', _card!.$5].firstWhere((s) => s.isNotEmpty);
    return {
      'campaign_goal': [g], 'campaign_timezone': ['Asia/Manila'], 'campaign_mode': [_simple ? 'auto' : 'manual'], 'ads_type': [_type], 'ads_url': [_link()], 'ads_post_url': [_post.trim()], 'ads_page': [_page.isEmpty ? 'none' : _page], 'ads_group': [_group.isEmpty ? 'none' : _group], 'ads_event': [_event.isEmpty ? 'none' : _event],
      if (_type == 'gobusiness') 'ads_gobusiness': [_shop], 'goal_phone': ['${_phone['v']}'], 'goal_ask[]': [for (final x in _ask['v'] as List) '$x'], 'goal_question': ['${_question['v']}'], 'goal_thanks': ['${_thanks['v']}'], 'ads_products[]': _products,
      'ads_title': [title], 'ads_description': ['${_text['v']}'.trim()], 'ads_cta': ['${_cta['v']}'], 'ads_image': [post || g == 'video' ? '' : f('image')], 'ads_video': [post ? '' : f('video')], 'ads_reel_image': [f('reel_image')], 'ads_reel_video': [f('reel_video')],
      if (!post && g != 'product') ...{'ver_id[]': [for (final v in _versions) '${v['id']}'], 'ver_title[]': [for (final v in _versions) '${v['t']['v']}'], 'ver_text[]': [for (final v in _versions) '${v['x']['v']}'], 'ver_image[]': [for (final v in _versions) (v['img'] as List?)?.first as String? ?? '']},
      'audience_countries[]': a['countries[]']!, 'audience_city': a['city']!, 'audience_lat': a['lat']!, 'audience_lng': a['lng']!, 'audience_radius': a['radius']!, 'audience_age_min': ['$_min'], 'audience_age_max': ['$_max'], 'audience_gender': a['gender']!, 'audience_relationship': a['relationship']!, 'audience_interests[]': _simple ? [] : _interests, 'audience_groups[]': _simple ? [] : _groups, 'audience_keywords': [_words.trim()],
      'ads_placement[]': _allPlaces || _simple ? [for (final p in _rows(_j!['places'])) '${p[0]}'] : _places,
      'campaign_bidding': [_bid], 'campaign_budget_type': [_daily ? 'daily' : 'lifetime'], _daily ? 'campaign_daily_budget' : 'campaign_budget': ['$_amount'], 'campaign_ongoing': [_daily && _ongoing ? '1' : '0'], 'campaign_start_date': [_stamp(_from)], 'campaign_end_date': [_stamp(_to)],
      'campaign_title': [named.isNotEmpty ? named : auto.length > 60 ? auto.substring(0, 60) : auto],
    };
  }

  int get _span { final h = _to.difference(_from).inMinutes; return h <= 0 ? 1 : (h / 1440).ceil(); }

  Future<void> _publish() async {
    if (_busy) return;
    for (var i = 0; i < 4; i++) { final w = _check(i); if (w != null) { setState(() { _step = i; _wrong = w; }); return Native.say(context, w); } }
    final p = adPlan(daily: _daily, ongoing: _ongoing, amount: _amount, days: _span, each: _each);
    if (!await sure(context, _edit ? 'Save this ad?' : 'Publish this ad?', _edit ? 'Save' : 'Publish', text: 'The most you will pay: ${_peso(p.total)}${p.always ? ' a day, until you stop it' : ''}, from your wallet.${_j!['review'] == true ? ' We check the ad first.' : ''}')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await GkApi.submit({'url': '${AppConfig.site}$_ajax?do=${_edit ? 'edit&id=${widget.id}' : 'create'}', 'kind': 'site'}, _values(), const {});
      if (!mounted) return;
      Native.say(context, _edit ? 'Your ad is saved.' : _j!['review'] == true ? 'Your ad is sent. We check it first.' : 'Your ad is published.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) { setState(() => _wrong = '$e'); Native.say(context, e); }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /* ---- parts of the screen ---- */
  Widget _ask1(Json f) => Question(f, key: ValueKey('${f['n']}${identityHashCode(f)}$_pick$_round'), changed: () => setState(() {}));
  Widget _line(String label, String v, ValueChanged<String> set, {String? hint, String? help, TextInputType? kind}) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextFormField(key: ValueKey('$label$_round'), initialValue: v, onChanged: set, keyboardType: kind, decoration: InputDecoration(labelText: label, hintText: hint, helperText: help, helperMaxLines: 3, border: const OutlineInputBorder())));
  Widget _one(String label, List<List> opts, String v, ValueChanged<String> set) {
    final at = opts.where((o) => '${o[0]}' == v).firstOrNull;
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: InkWell(onTap: () async { final x = await chooseOne(context, label, opts, v); if (x != null) set(x); }, child: InputDecorator(decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: const Icon(Icons.expand_more)), isEmpty: at == null, child: Text(at == null ? '' : '${at[1]}', maxLines: 1, overflow: TextOverflow.ellipsis))));
  }

  Widget _several(String label, List<List> opts, List<String> on, VoidCallback changed) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, children: [
          for (final k in on) InputChip(label: Text('${opts.where((o) => '${o[0]}' == k).firstOrNull?[1] ?? k}'), onDeleted: () { on.remove(k); changed(); }),
          ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Add'), onPressed: () async { final x = await chooseOne(context, label, opts.where((o) => !on.contains('${o[0]}')).toList(), ''); if (x != null) { on.add(x); changed(); } }),
        ]),
      ]));

  /// Two or three choices with a short explanation; one is on.
  Widget _choice(List<(String, String, bool, VoidCallback)> l) {
    final c = Theme.of(context).colorScheme;
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(children: [
      for (final x in l) Padding(padding: const EdgeInsets.only(bottom: 8), child: Semantics(selected: x.$3, button: true, child: InkWell(borderRadius: BorderRadius.circular(12), onTap: x.$4, child: Container(
        width: double.infinity, padding: const EdgeInsets.all(13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: x.$3 ? c.primary.withValues(alpha: .08) : null, border: Border.all(width: x.$3 ? 2 : 1, color: x.$3 ? c.primary : c.outlineVariant)),
        child: Row(children: [Icon(x.$3 ? Icons.radio_button_checked : Icons.radio_button_off, color: x.$3 ? c.primary : c.onSurfaceVariant), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.$1, style: const TextStyle(fontWeight: FontWeight.w700)), _small(context, x.$2)]))]),
      )))),
    ]));
  }

  Widget _thumb(String url, IconData i, double s) => ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: s, height: s, child: url.startsWith('http') ? Pic(url, height: s, parts: 5) : ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest, child: Icon(i, color: Theme.of(context).colorScheme.onSurfaceVariant))));
  List<List> _chosen() => [for (final k in _products) ..._rows(_j?['products']).where((p) => p[0] == k)];
  String _cover() => _type == 'gobusiness' ? '${_rows(_j?['shops']).where((x) => x[0] == _shop).firstOrNull?[2] ?? ''}' : '';

  Future<void> _file(bool video, void Function(List<String>?) set) async {
    final x = video ? await ImagePicker().pickVideo(source: ImageSource.gallery) : await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
    if (x == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final s = await GkApi.upload(x.path, x.path.split('/').last, handle: video ? 'x-video' : 'x-image', type: video ? 'video' : 'photos');
      if (mounted) setState(() => set([s, x.path]));
    } catch (e) {
      if (mounted) Native.say(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _media(String label, bool video, List<String>? at, void Function(List<String>?) set, {bool tall = false}) {
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      InkWell(onTap: _busy ? null : () => _file(video, set), borderRadius: BorderRadius.circular(12), child: Container(
        height: tall ? 170 : 110, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: at == null ? c.primary : c.outlineVariant), color: c.surfaceContainerHighest.withValues(alpha: .5)),
        child: Stack(fit: StackFit.expand, children: [
          if (at != null && !video) at[1].startsWith('http') ? Pic(at[1], height: 110, parts: 2) : localPic(at[1])
          else Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(at != null ? Icons.check_circle : video ? Icons.videocam_outlined : Icons.add_a_photo_outlined, color: c.primary), const SizedBox(height: 4), Text(at != null ? 'Video added' : video ? 'Choose video' : 'Choose photo', style: TextStyle(fontSize: 12.5, color: c.primary))])),
          if (at != null) Positioned(right: 0, top: 0, child: IconButton(tooltip: 'Remove', onPressed: () => setState(() => set(null)), icon: const CircleAvatar(radius: 13, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 16, color: Colors.white)))),
        ]),
      )),
    ]);
  }

  Widget _fold(String t, List<Widget> l, {bool open = false}) => Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(key: PageStorageKey('ad$t'), tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(top: 8), initiallyExpanded: open, title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)), children: l));

  List<Widget> _what() {
    final c = Theme.of(context).colorScheme, j = _j!;
    if (_picking) {
      return [
        _title('What do you want to promote?'),
        for (final x in _cards) if (_open(x)) InkWell(onTap: () => _choose(x.$1), borderRadius: BorderRadius.circular(12), child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: x.$1 == _pick ? c.primary : c.outlineVariant)), child: Row(children: [
          CircleAvatar(backgroundColor: c.primary.withValues(alpha: .1), child: Icon(x.$4, color: c.primary)), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.$5, style: const TextStyle(fontWeight: FontWeight.w700)), _small(context, x.$6)])), Icon(Icons.chevron_right, color: c.onSurfaceVariant),
        ]))),
      ];
    }
    final x = _card!, g = _goal, t = _type;
    Widget own(String label, String key, String v, ValueChanged<String> set) => _rows(j[key]).isEmpty ? _small(context, 'You do not manage one yet.') : _one(label, _rows(j[key]), v, (s) => setState(() => set(s)));
    return [
      Row(children: [CircleAvatar(backgroundColor: c.primary.withValues(alpha: .1), child: Icon(x.$4, color: c.primary)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.$5, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)), _small(context, x.$6)])), TextButton(onPressed: () => setState(() => _picking = true), child: const Text('Change'))]),
      const SizedBox(height: 16),
      if (t == 'url' && const ['', 'video', 'app'].contains(g)) _line(g == 'video' ? 'Link (optional)' : g == 'app' ? 'App link' : 'Website link', _url, (v) => _url = v, hint: 'https://', kind: TextInputType.url, help: g == 'video' ? 'Leave it empty to send people to your profile.' : g == 'app' ? 'Paste the Google Play or App Store link of your app.' : 'People who press your ad will open this link.'),
      if (g == 'message') _small(context, 'People who press Send Message will open a chat with you here on GoKonek. You pay when they really send the first message.'),
      if (g == 'call') _ask1(_phone),
      if (g == 'lead') ...[_ask1(_ask), _ask1(_question), _ask1(_thanks)],
      if (g == 'product') ...[
        Text('Choose up to 10 products', style: const TextStyle(fontWeight: FontWeight.w600)),
        if (_rows(j['products']).isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: _small(context, 'You have no public products yet. Add one in the Marketplace first, then come back here.')),
        for (final p in _rows(j['products'])) CheckboxListTile(contentPadding: EdgeInsets.zero, value: _products.contains(p[0]), secondary: _thumb('${p[2]}', Icons.shopping_bag_outlined, 48), title: Text('${p[1]}', maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text('${p[3]}'), onChanged: (y) { if (y == true && _products.length >= 10) return Native.say(context, 'Choose up to 10 products.'); setState(() => y == true ? _products.add('${p[0]}') : _products.remove(p[0])); }),
      ],
      if (t == 'post') ...[
        if (_rows(j['posts']).isNotEmpty) const Text('Choose one of your public posts', style: TextStyle(fontWeight: FontWeight.w600)),
        for (final p in _rows(j['posts'])) ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 4), selected: _post == p[0], leading: _thumb('${p[2]}', Icons.notes, 48), title: Text('${p[1]}', maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text('${p[3]}'), trailing: Icon(_post == p[0] ? Icons.radio_button_checked : Icons.radio_button_off), onTap: () => setState(() { _post = '${p[0]}'; _round++; })),
        const SizedBox(height: 12),
        _line('Or paste a post link', _post, (v) => _post = v, hint: '${AppConfig.site}/posts/123', kind: TextInputType.url),
      ],
      if (t == 'page') own('Which page?', 'pages', _page, (s) => _page = s),
      if (t == 'group') own('Which group?', 'groups', _group, (s) => _group = s),
      if (t == 'event') own('Which event?', 'events', _event, (s) => _event = s),
      if (t == 'gobusiness') _one('Which listing?', _rows(j['shops']), _shop, (s) => setState(() { _setShop(s); _round++; })),
    ];
  }

  List<Widget> _looks() {
    final g = _goal;
    if (_type == 'post') return [_title('Your ad'), _small(context, 'Your post will be shown as it is, with a Sponsored label. Its likes and comments stay with it.')];
    return [
      _title('Your ad'),
      if (g == 'product') Padding(padding: const EdgeInsets.only(bottom: 14), child: _small(context, 'The photos, names and prices come from your products. They change here when you edit the product.'))
      else ...[
        Row(children: [if (g != 'video') ...[Expanded(child: _media('Photo', false, _files['image'], (x) => _files['image'] = x)), const SizedBox(width: 10)], Expanded(child: _media(g == 'video' ? 'Your video' : 'Or a video', true, _files['video'], (x) => _files['video'] = x))]),
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 14), child: _small(context, 'Best photo: wide, 1200 x 628. Best video: MP4, 15 to 30 seconds.')),
        _ask1(_headline),
      ],
      _ask1(_text),
      if (const ['', 'lead', 'video'].contains(g)) _ask1(_cta),
      _fold('Another photo or video for Reels (optional)', [
        _small(context, 'Tall, 1080 x 1920, fills the screen in Reels. Leave it empty to use the photo or video above.'),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: _media('Video for Reels', true, _files['reel_video'], (x) => _files['reel_video'] = x, tall: true)), const SizedBox(width: 10), Expanded(child: _media('Or a photo', false, _files['reel_image'], (x) => _files['reel_image'] = x, tall: true))]),
        const SizedBox(height: 8),
      ], open: _files['reel_image'] != null || _files['reel_video'] != null),
      if (g != 'product' && (_j!['versions'] as num) > 0) _fold('Other versions (optional)', [
        _small(context, 'Try another headline, text or photo. The version that people press more is shown more. Empty boxes use the first version.'),
        const SizedBox(height: 10),
        for (final (i, v) in _versions.indexed) Column(key: ObjectKey(v), crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text('Version ${i + 2}', style: const TextStyle(fontWeight: FontWeight.w700))), TextButton(onPressed: () => setState(() => _versions.remove(v)), child: const Text('Remove'))]),
          if (g != 'video') Padding(padding: const EdgeInsets.only(bottom: 12), child: _media('Photo', false, (v['img'] as List?)?.cast<String>(), (x) => v['img'] = x)),
          _ask1(v['t'] as Json), _ask1(v['x'] as Json),
        ]),
        if (_versions.length < (_j!['versions'] as num)) OutlinedButton.icon(onPressed: () => setState(() => _versions.add(_version('', '', '', null))), icon: const Icon(Icons.add), label: const Text('Add a version')),
      ], open: _versions.isNotEmpty),
    ];
  }

  String _who() {
    final land = _rows(_j!['countries']);
    String few(Iterable<String> l) => l.length > 3 ? '${l.take(3).join(', ')} and ${l.length - 3} more' : l.join(', ');
    var t = 'People${_min > 0 || _max > 0 ? ' aged ${_min > 0 ? _min : 18}${_max > 0 ? ' to $_max' : ' and older'}' : ''}';
    final city = _city.split(',').first.trim();
    if (_where == 'near') return city.isEmpty && _pin == null ? '$t. Choose a place first.' : _pin != null ? '$t within ${_radius.round()} km of ${city.isEmpty ? 'your pin' : city}.' : '$t in $city.';
    return '$t in ${few([for (final k in _lands) '${land.where((o) => o[0] == k).firstOrNull?[1] ?? ''}'])}.';
  }

  List<Widget> _people() {
    final j = _j!, ages = [for (var n = 18; n <= 65; n++) ['$n', '$n']];
    return [
      _title('Who should see it?'),
      _choice([
        ('Whole Philippines', 'Everyone in the country', _where == 'ph', () => _aud(() => _where = 'ph')),
        ('Near a place', 'Best for a shop or service', _where == 'near', () => _aud(() { _where = 'near'; if (_countries.isEmpty) _countries = ['${j['ph']}']; })),
        ('Other countries', 'Choose one or more', _where == 'countries', () => _aud(() => _where = 'countries')),
      ]),
      if (_where == 'countries') _several('Countries', _rows(j['countries']), _countries, () => _aud(() {})),
      if (_where == 'near') ...[
        _line('City or address', _city, (v) { _city = v; _count(); }, hint: 'Tagaytay'),
        PointPick('Or put a pin on the map', _pin, (p) => _aud(() => _pin = p as List?)),
        const SizedBox(height: 12),
        Text('How far from the pin? ${_radius.round()} km', style: const TextStyle(fontWeight: FontWeight.w600)),
        Slider(value: _radius, min: 1, max: 100, divisions: 99, label: '${_radius.round()} km', onChanged: (v) => setState(() => _radius = v), onChangeEnd: (_) => _count()),
      ],
      Row(children: [
        Expanded(child: _one('Youngest', [['0', 'Any age'], ...ages], '$_min', (v) => _aud(() => _min = int.parse(v)))), const SizedBox(width: 10),
        Expanded(child: _one('Oldest', [...ages.take(47), ['0', '65+']], '$_max', (v) => _aud(() => _max = int.parse(v)))),
      ]),
      Padding(padding: const EdgeInsets.only(bottom: 14), child: _small(context, 'If you choose an age, members who have not saved their birthday will not see the ad.')),
      Container(width: double.infinity, padding: const EdgeInsets.all(13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .6)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Who will see it', style: TextStyle(fontWeight: FontWeight.w700)), Text(_who()), const SizedBox(height: 4), Text('People you can reach: ${count(_reach)}', style: const TextStyle(fontWeight: FontWeight.w600))])),
      const SizedBox(height: 14),
      if (_simple) OutlinedButton.icon(onPressed: () => _aud(() => _auto = false), icon: const Icon(Icons.tune), label: const Text('More options'))
      else ...[
        if (_rows(j['genders']).isNotEmpty) _one('Gender', [['all', 'All'], ..._rows(j['genders'])], _gender, (v) => _aud(() => _gender = v)),
        if (j['relationship'] == true) _one('Relationship', const [['all', 'All'], ['single', 'Single'], ['relationship', 'In a relationship'], ['married', 'Married'], ['complicated', "It's complicated"], ['separated', 'Separated'], ['divorced', 'Divorced'], ['widowed', 'Widowed']], _relation, (v) => _aud(() => _relation = v)),
        _several('Interests', _rows(j['interests']), _interests, () => _aud(() {})),
        if (_rows(j['all_groups']).isNotEmpty) _several('Members of these groups', _rows(j['all_groups']), _groups, () => _aud(() {})),
        if (_type != 'post') ...[
          const Text('Where to show it', style: TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 8),
          _choice([('Automatic (recommended)', 'Everywhere on GoKonek, for more views', _allPlaces, () => setState(() => _allPlaces = true)), ('I will choose', 'Pick the places yourself', !_allPlaces, () => setState(() => _allPlaces = false))]),
          if (!_allPlaces) Padding(padding: const EdgeInsets.only(bottom: 14), child: Wrap(spacing: 8, children: [for (final p in _rows(j['places'])) FilterChip(label: Text('${p[1]}'), selected: _places.contains(p[0]), onSelected: (y) => setState(() => y ? _places.add('${p[0]}') : _places.remove(p[0])))])),
        ],
        if (j['auto'] == true) TextButton(onPressed: () => _aud(() { _auto = true; _byView = false; }), child: const Text('Let GoKonek choose for me')),
      ],
      _fold('Keywords for Search (optional)', [_line('Keywords', _words, (v) => _words = v, hint: 'laptop repair, printer, Tagaytay', help: 'Up to 10, with a comma between them. In Search your ad shows only when people look for these. Leave it empty to show it in every search.')], open: _words.isNotEmpty),
    ];
  }

  Future<void> _when(DateTime at, ValueChanged<DateTime> set) async {
    final d = await showDatePicker(context: context, initialDate: DateTime(at.year, at.month, at.day), firstDate: DateTime(2024), lastDate: DateTime(at.year + 3));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: at.hour, minute: at.minute));
    if (t != null && mounted) setState(() => set(DateTime.utc(d.year, d.month, d.day, t.hour, t.minute)));
  }

  static String _nice(DateTime d) => '${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.day}, ${d.year}, ${d.hour % 12 == 0 ? 12 : d.hour % 12}:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  Widget _date(String label, DateTime at, ValueChanged<DateTime> set) => Padding(padding: const EdgeInsets.only(bottom: 14), child: InkWell(onTap: () => _when(at, set), child: InputDecorator(decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: const Icon(Icons.calendar_today, size: 20)), child: Text(_nice(at)))));

  List<Widget> _budget() {
    final g = _goal, always = _daily && _ongoing;
    return [
      _title('How much and how long?'),
      Padding(padding: const EdgeInsets.only(bottom: 14), child: _small(context, _bid == 'result' ? 'You pay ${_peso(_price)} ${_pays[g] ?? 'for each result'}. Views are free.' : _bid == 'click' ? 'You pay only when someone presses your ad: ${_peso(_d('click'))} for each click.' : 'You pay ${_peso(_d('view'))} for each view.')),
      if (!_simple) _choice([
        if (_price > 0) ('Results', '${_peso(_price)} ${_pays[g] ?? ''}', !_byView, () => setState(() => _byView = false)) else ('Clicks', '${_peso(_d('click'))} for each click', !_byView, () => setState(() => _byView = false)),
        ('Views', '${_peso(_d('view'))} for each view', _byView, () => setState(() => _byView = true)),
      ]),
      SizedBox(width: double.infinity, child: SegmentedButton<bool>(segments: const [ButtonSegment(value: true, label: Text('Per day')), ButtonSegment(value: false, label: Text('Total'))], selected: {_daily}, onSelectionChanged: (s) => setState(() => _daily = s.first))),
      const SizedBox(height: 12),
      TextField(controller: _money, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: _daily ? 'Budget per day' : 'Total budget', prefixText: '${_j!['symbol']} ', border: const OutlineInputBorder())),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [for (final n in const [20, 50, 100, 300, 500]) ActionChip(label: Text('${_j!['symbol']}$n'), onPressed: () => setState(() => _money.text = '$n'))]),
      const SizedBox(height: 14),
      if (_daily && _j!['can_ongoing'] == true) _choice([(_edit ? 'Until a date' : 'A number of days', 'It stops by itself', !_ongoing, () => setState(() => _ongoing = false)), ('Until I stop it', 'It keeps running each day', _ongoing, () => setState(() => _ongoing = true))]),
      if (_edit) ...[_date('Starts', _from, (d) => _start = d), if (!always) _date('Ends', _to, (d) => _end = d)]
      else ...[
        if (!always) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [
          const Expanded(child: Text('How many days?', style: TextStyle(fontWeight: FontWeight.w600))),
          IconButton.outlined(tooltip: 'Fewer days', onPressed: _days > 1 ? () => setState(() => _days--) : null, icon: const Icon(Icons.remove)),
          SizedBox(width: 48, child: Text('$_days', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          IconButton.outlined(tooltip: 'More days', onPressed: _days < 365 ? () => setState(() => _days++) : null, icon: const Icon(Icons.add)),
        ])),
        _choice([('Now', _j!['review'] == true ? 'As soon as it is approved' : 'Right after you publish', !_later, () => setState(() => _later = false)), ('Later', 'Choose a date and time', _later, () => setState(() { _later = true; _start ??= _now.add(const Duration(days: 1)); }))]),
        if (_later) _date('Start', _from, (d) => _start = d),
        if (!always) Padding(padding: const EdgeInsets.only(bottom: 14), child: _small(context, 'Ends ${_nice(_to)}')),
      ],
      _ask1(_name),
      _fold('What is not allowed in ads', [for (final t in const ['Scams, fake promos and prices that are not true', 'Gambling, illegal drugs, weapons and fake documents', 'Nudity, sexual services, violence and hate', 'Photos, logos or names that you may not use', 'Medicine or loans without the license they need']) Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t')))]),
    ];
  }

  /// How the ad looks in the feed.
  Widget _preview() {
    final c = Theme.of(context).colorScheme, me = _j!['me'] as Map, post = _type == 'post', g = _goal, mine = _rows(_j!['posts']).where((p) => p[0] == _post).firstOrNull, prods = g == 'product' ? _chosen() : const <List>[];
    final text = post ? '${mine?[1] ?? 'Your post'}' : '${_text['v']}'.trim(), head = '${_headline['v']}'.trim(), img = post ? '${mine?[2] ?? ''}' : g == 'video' ? '' : _files['image']?[1] ?? _cover(), vid = post ? '' : _files['video']?[1] ?? '';
    final cta = const ['', 'lead', 'video'].contains(g) ? '${(_cta['opts'] as List).firstWhere((o) => (o as List)[0] == _cta['v'], orElse: () => ['', 'Learn More'])[1]}' : '${(_goals[g] as Map)['button']}';
    final outside = g.isEmpty && _type == 'url' || g == 'app' || (g == 'video' && _url.isNotEmpty), site = outside ? (Uri.tryParse(_link())?.host ?? '').replaceFirst('www.', '') : Uri.parse(AppConfig.site).host;
    return _box(context, [
      const Text('How it looks in the feed', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Row(children: [Avatar('${me['avatar']}', 38), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${me['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), _small(context, 'Sponsored')]))]),
      Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(text.isEmpty ? 'Your text' : text, style: TextStyle(color: text.isEmpty ? c.onSurfaceVariant : null))),
      if (prods.isNotEmpty) SizedBox(height: 178, child: ListView(scrollDirection: Axis.horizontal, children: [for (final p in prods) Container(width: 130, margin: const EdgeInsets.only(right: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_thumb('${p[2]}', Icons.shopping_bag_outlined, 120), Text('${p[1]}', maxLines: 1, overflow: TextOverflow.ellipsis), Text('${p[3]}', style: const TextStyle(fontWeight: FontWeight.w700))]))]))
      else if (img.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(height: 180, width: double.infinity, child: img.startsWith('http') ? Pic(img, height: 180) : localPic(img)))
      else if (vid.isNotEmpty) InkWell(onTap: vid.startsWith('http') ? () => openVideo(context, vid) : null, child: Container(height: 150, decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(10)), child: const Center(child: Icon(Icons.play_circle_outline, color: Colors.white, size: 46))))
      else if (!post) Container(height: 110, alignment: Alignment.center, decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)), child: _small(context, 'Your photo or video')),
      if (!post) Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_small(context, site.isEmpty ? 'yourwebsite.com' : site), Text(prods.isNotEmpty ? '${prods.first[1]}' : head.isEmpty ? 'Your headline' : head, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))])),
        const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9), decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)), child: Text(cta, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
      ])),
    ]);
  }

  Widget _sum() {
    final p = adPlan(daily: _daily, ongoing: _ongoing, amount: _amount, days: _span, each: _each), wallet = _d('wallet');
    Widget r(String a, String b, {bool big = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [Expanded(child: Text(a)), Text(b, style: TextStyle(fontWeight: FontWeight.w800, fontSize: big ? 18 : 14.5))]));
    return _box(context, [
      r('People you can reach', count(_reach)),
      r(_bid == 'view' ? 'Views' : _bid == 'result' ? '${(_goals[_goal] as Map)['counts']}' : 'Clicks', 'Up to ${count(p.many)}${p.always ? ' a day' : ''}'),
      if (_daily) r('Runs', p.always ? 'Until you stop it' : '$_span ${_span == 1 ? 'day' : 'days'}'),
      r('Most you will pay', '${_peso(p.total)}${p.always ? ' a day' : ''}', big: true),
      r('Your wallet', _peso(wallet)),
      if (wallet < (_daily ? _amount : p.total)) Row(children: [Expanded(child: Text('Your wallet is not enough for this budget.', style: TextStyle(color: Theme.of(context).colorScheme.error))), TextButton(onPressed: () => Native.open('${AppConfig.site}/wallet'), child: const Text('Add funds'))]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, ready = _j != null;
    return PopScope(
      canPop: _step == 0 || !ready,
      onPopInvokedWithResult: (did, _) { if (!did) setState(() { _step--; _wrong = null; }); },
      child: Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text(_edit ? 'Edit Ad' : 'Create Ad')),
        body: !ready
            ? (_bad == null ? const Center(child: CircularProgressIndicator()) : _sorry(_bad!, _load))
            : Column(children: [
                Material(color: c.surface, child: Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Step ${_step + 1} of 4: ${const ['What to promote', 'Your ad', 'Who sees it', 'Budget'][_step]}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Row(children: [for (var i = 0; i < 4; i++) Expanded(child: InkWell(onTap: i < _step || _edit ? () => _go(i) : null, child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Container(height: 5, margin: const EdgeInsets.only(right: 4), decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: i <= _step ? c.primary : c.surfaceContainerHighest)))))]),
                ]))),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(child: ListView(controller: _scroll, keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.only(bottom: 24), children: [
                  if (_wrong != null) _box(context, [Text(_wrong!, style: TextStyle(color: c.error, fontWeight: FontWeight.w600))]),
                  _box(context, switch (_step) { 0 => _what(), 1 => _looks(), 2 => _people(), _ => _budget() }),
                  if (_step == 1 || _step == 3) _preview(),
                  if (_step == 3) _sum(),
                ])),
                if (!(_step == 0 && _picking)) Material(color: c.surface, child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                  if (_step > 0) ...[Expanded(child: OutlinedButton(onPressed: () => setState(() { _step--; _wrong = null; }), child: const Text('Back'))), const SizedBox(width: 10)],
                  Expanded(flex: 2, child: FilledButton(onPressed: _busy ? null : _step < 3 ? () => _go(_step + 1) : _publish, child: Text(_step < 3 ? 'Next' : _edit ? 'Save Changes' : 'Publish'))),
                ])))),
              ]),
      ),
    );
  }
}
