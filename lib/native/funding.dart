import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile, openFiles;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../config.dart';
import '../store_rules.dart';
import 'ads.dart' show adMoney;
import 'api.dart';
import 'ask.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'post.dart';
import 'wallet.dart' show AmountBox, fileSize, readAmount;
import 'widgets.dart';

const _green = Color(0xFF15803D), _red = Color(0xFFB91C1C), _gold = Color(0xFF92400E);

Future<Json> _get(String t, [Map<String, String> q = const {}]) => GkApi.get('funding', {'t': t, ...q});

/// How a request stands, in one line. The reason is only for its owner.
SayLine? _state(Json x, {required bool mine}) {
  final note = '${x['note'] ?? ''}'.trim(), why = note.isEmpty ? '' : ': $note';
  if (x['paused'] == true) return SayLine(Icons.pause_circle_outline, mine ? 'Paused while we check$why' : 'Donations are paused while GoKonek checks this request.', _red);
  return switch ('${x['status']}') {
    'pending' => SayLine(Icons.schedule, mine ? "We are checking it. Other members can't see it yet." : "Waiting for approval. Other members can't see it yet.", _gold),
    'declined' => SayLine(Icons.cancel_outlined, 'Not approved$why', _red),
    'refunded' => SayLine(Icons.undo, 'Stopped. The donations went back to the donors${mine ? why : ''}', _red),
    _ => mine ? const SayLine(Icons.check_circle_outline, 'Approved. Members can donate.', _green) : null,
  };
}

class _Raised extends StatelessWidget {
  final Json x;
  const _Raised(this.x);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(minHeight: 8, value: whole(x['pct']) / 100, color: Look.on(context, _green), semanticsLabel: 'Raised')),
        const SizedBox(height: 6),
        Text.rich(TextSpan(children: [TextSpan(text: '${x['raised']}', style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: ' of ${x['goal']} · ${x['donations']} donation${x['donations'] == 1 ? '' : 's'}')]), style: const TextStyle(fontSize: 13.5)),
      ]);
}

/// Funding: requests that GoKonek checked, and the member's own with how each stands.
class FundingPage extends StatefulWidget {
  final bool mine, near;
  final String kind, find;
  const FundingPage({super.key, this.mine = false, this.near = false, this.kind = '', this.find = ''});
  @override
  State<FundingPage> createState() => _FundingPageState();
}

class _FundingPageState extends State<FundingPage> {
  late final _q = TextEditingController(text: widget.find);
  late int _tab = widget.mine ? 1 : 0;
  late String _kind = widget.near ? 'near' : widget.kind;
  List<List> _kinds = [];
  num _fee = 0;
  late Paged _data = _make();

  Paged _make() => Paged('funding',
      query: {'t': 'list', if (_tab == 1) 'view': 'mine' else ...{if (_kind == 'near') 'sort': 'near' else if (_kind.isNotEmpty) 'kind': _kind, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()}},
      onFirst: (j) { _kinds = pairs(j['kinds']); _fee = j['fee'] as num? ?? 0; })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void initState() { super.initState(); FundingSend.sent.addListener(_came); }
  @override
  void dispose() { FundingSend.sent.removeListener(_came); _data.dispose(); _q.dispose(); super.dispose(); }
  void _came() { if (mounted) _data.refresh(); }

  Future<void> _ask() async {
    if (FundingSend.now.value != null) return Native.say(context, 'Your request is still being sent.');
    if (await Native.push<bool>(const FundingFormPage()) == true && mounted) { _tab = 1; _again(); }
  }

  Widget _card(BuildContext context, Json x) {
    final c = Theme.of(context).colorScheme, state = _state(x, mine: _tab == 1);
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Material(type: MaterialType.transparency, child: InkWell(
        onTap: () => Native.push(PostPage(id: x['id'] as int)).then((_) { if (mounted) _data.refresh(); }),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Pic('${x['image']}', height: 160),
          Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (state != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: state),
            Text('${x['kind']}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Look.on(context, _green))),
            Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w800)),
            if ('${x['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${x['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.onSurfaceVariant))),
            const SizedBox(height: 12),
            _Raised(x),
            const SizedBox(height: 10),
            Row(children: [Avatar('${x['avatar']}', 11), const SizedBox(width: 7), Expanded(child: Text('${x['by']} · ${ago(x['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)))]),
          ])),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final find = _kind.isNotEmpty || _q.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Funding')),
      floatingActionButton: FloatingActionButton.extended(backgroundColor: _green, onPressed: _ask, icon: const Icon(Icons.volunteer_activism_outlined), label: const Text('Ask for Help')),
      body: PagedList(
        _data,
        key: ObjectKey(_data),
        empty: '',
        header: ListenableBuilder(listenable: _data, builder: (context, _) => Column(children: [
          TopTabs(const [('Discover', 0), ('My Requests', 0)], _tab, (i) { if (i == _tab) return; _tab = i; _again(); }),
          const FundingBar(),
          if (_tab == 0) ...[
            Hero2(id: 'funding', title: 'Funding', text: 'Help someone in need. GoKonek checks every request first.', color: Look.blue, hint: 'Search a request or a name', search: _q, go: _again),
            Pills([('All', _kind.isEmpty, () { _kind = ''; _again(); }), ('Almost there', _kind == 'near', () { _kind = 'near'; _again(); }), for (final k in _kinds) ('${k[1]}', _kind == '${k[0]}', () { _kind = '${k[0]}'; _again(); })]),
          ],
          const SizedBox(height: 6),
          if (_data.loaded && _data.items.isEmpty && !_data.busy) ...[
            _tab == 1
                ? Nothing(icon: Icons.volunteer_activism_outlined, title: 'You have not asked for help yet', text: 'Prepare a valid ID, proof like a hospital bill, and a 1 minute video at the barangay hall or hospital.', button: 'Ask for Help', onTap: _ask)
                : find ? Nothing(icon: Icons.search_off, title: 'No request found', button: 'See all requests', onTap: () { _kind = ''; _q.clear(); _again(); })
                : const Nothing(icon: Icons.volunteer_activism_outlined, title: 'No request right now', text: 'Requests show here after GoKonek checks them.'),
            boxed(context, [
              boxTitle('How it works'),
              for (final (i, t) in ['A verified member asks for help and sends an ID, proof and a video.', 'A GoKonek admin checks the papers and the video.', 'Only approved requests show here and in the home feed.', 'See something wrong? Open the request and tap Report.', 'If a request is fake, the donations go back to the donors.', if (_fee > 0) 'GoKonek keeps $_fee% of each donation to run the site.'].indexed)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 24, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w800))), Expanded(child: Text(t, style: const TextStyle(height: 1.4)))])),
            ]),
          ],
        ])),
        item: (context, x, _) => _card(context, x),
      ),
    );
  }
}

/// A funding post, above its comments: who it is for, how much was raised, what the check said, and the buttons.
class FundingBox extends StatelessWidget {
  final int id;
  final Json x;
  final VoidCallback reload;
  const FundingBox(this.id, this.x, {super.key, required this.reload});

  Future<void> _cut(BuildContext context, dynamic update) async {
    if (!await sure(context, 'Delete this update?', 'Delete', text: 'Its pictures are deleted too.')) return;
    try {
      await GkApi.post('/includes/ajax/posts/funding-update.php', {'do': 'delete', 'id': '$update'});
      reload();
    } catch (e) { if (context.mounted) Native.say(context, e); }
  }

  @override
  Widget build(BuildContext context) {
    final mine = x['mine'] == true, state = _state(x, mine: mine), ok = x['status'] == 'approved' && x['paused'] != true;
    return Column(children: [
      if ('${x['image']}'.startsWith('http')) Pic('${x['image']}', height: 220),
      boxed(context, [
        Text('${x['title']}', style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [Badge2('${x['kind']}', _green), if ('${x['for']}'.isNotEmpty) Badge2('For ${x['for']}', const Color(0xFF1E3A8A))]),
        const SizedBox(height: 14),
        _Raised(x),
        const SizedBox(height: 14),
        if (state != null) state else if (ok) SayLine(Icons.verified_user_outlined, 'GoKonek checked the papers and the video${'${x['checked']}'.isEmpty ? '' : ' (${x['checked']})'}. Please donate only if you trust the request.', _green),
        if (x['donate'] == true && !StoreRules.iphone) Padding(padding: const EdgeInsets.only(top: 12), child: SizedBox(width: double.infinity, height: 48, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white), onPressed: () async { if (await Native.push<bool>(DonatePage(id, x)) == true) reload(); }, icon: const Icon(Icons.favorite_outline), label: const Text('Donate')))),
        if (x['can_update'] == true) Padding(padding: const EdgeInsets.only(top: 12), child: SizedBox(width: double.infinity, height: 48, child: FilledButton.icon(onPressed: () async { if (await Native.push<bool>(FundingUpdatePage(id)) == true) reload(); }, icon: const Icon(Icons.photo_camera_outlined), label: const Text('Post an update')))),
        if (x['edit'] == true) Padding(padding: const EdgeInsets.only(top: 10), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () async { if (await Native.push<bool>(FundingFormPage(id: id)) == true) reload(); }, icon: const Icon(Icons.edit_outlined, size: 19), label: const Text('Edit request')))),
        if (!mine && x['status'] == 'approved') Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => Native.push(FormPage(modal: 'data/report.php?do=create&handle=post&id=$id', title: 'Report this request')), icon: const Icon(Icons.flag_outlined, size: 19), label: const Text('Report this request'))),
      ]),
      if (maps(x['updates']).isNotEmpty) boxed(context, [
        boxTitle('Updates'),
        for (final u in maps(x['updates'])) Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${u['when']}', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text('${u['text']}', style: const TextStyle(height: 1.4)),
          const SizedBox(height: 8),
          PhotoGrid([for (final p in (u['photos'] as List? ?? const [])) '$p']),
          if (mine) TextButton(onPressed: () => _cut(context, u['id']), child: const Text('Delete update')),
        ])),
      ]),
    ]);
  }
}

/// Donate from the wallet: how much, what reaches the request, one clear question, sent.
class DonatePage extends StatefulWidget {
  final int id;
  final Json x;
  const DonatePage(this.id, this.x, {super.key});
  @override
  State<DonatePage> createState() => _DonatePageState();
}

class _DonatePageState extends State<DonatePage> with Loads {
  final _t = TextEditingController();
  bool _busy = false;
  @override
  Future<Json> read() => GkApi.get('wallet');
  @override
  void dispose() { _t.dispose(); super.dispose(); }

  num get _have => j!['balance'] as num;
  String _m(num n) => adMoney('${j!['symbol']}', n);
  num get _kept => widget.x['refund_fee'] as num? ?? 0; // % that stays with GoKonek when a donation is refunded
  String get _back => _kept > 0 ? 'If GoKonek stops this request, ${(100 - _kept).toString().replaceAll(RegExp(r'\.0+$'), '')}% of your donation comes back to your wallet.' : 'If GoKonek stops this request, the whole amount comes back to your wallet.';
  double get _fee => double.parse((readAmount(_t.text) * (widget.x['fee'] as num? ?? 0) / 100).toStringAsFixed(2));
  String? get _wrong {
    final a = readAmount(_t.text);
    if (_t.text.trim().isEmpty) return null;
    if (a < 1) return 'Enter an amount of at least 1 peso';
    if (a > 1000000) return 'The most you can donate at one time is ${_m(1000000)}';
    return a > _have ? 'You only have ${_m(_have)} in your wallet' : null;
  }

  Future<void> _send() async {
    final a = readAmount(_t.text), who = '${widget.x['for']}'.isEmpty ? 'this request' : '${widget.x['for']}';
    FocusScope.of(context).unfocus();
    if (!await sure(context, 'Donate ${_m(a)} to $who?', 'Donate', text: '${_fee > 0 ? '${_m(a - _fee)} goes to the request and ${_m(_fee)} to GoKonek to run the site. ' : ''}The money leaves your wallet right away.${_kept > 0 ? ' $_back' : ''}') || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await GkApi.post('/includes/ajax/payments/wallet.php?do=wallet_donate', {'post_id': '${widget.id}', 'amount': a.toStringAsFixed(2), 'refund_fee': '$_kept'});
      if (!mounted) return;
      Native.money.value++;
      Native.say(context, 'Thank you. You donated ${_m(a)}.');
      Navigator.of(context).pop(true);
      return;
    } on GkError catch (e) {
      if (mounted) Native.say(context, e.message.replaceAll('Recharge Now', '').trim());
    } catch (_) {
      // no answer came back: it may have been sent, so never invite a second try blindly
      if (mounted) {
        Native.money.value++;
        await showDialog<void>(context: context, builder: (d) => AlertDialog(title: const Text('No answer from GoKonek'), content: const Text('Your donation may already be sent. Check your wallet history before you try again.'), actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));
        if (mounted) await load();
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Donate')),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
          boxed(context, [Text('${widget.x['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)), if ('${widget.x['for']}'.isNotEmpty) Text('For ${widget.x['for']}'), const SizedBox(height: 12), _Raised(widget.x)]),
          boxed(context, [
            boxTitle('How much'),
            AmountBox(t: _t, symbol: '${j!['symbol']}', bad: _wrong, quick: [for (final n in const [50, 100, 500, 1000]) if (n <= _have) n], changed: () => setState(() {})),
            const SizedBox(height: 10),
            Text('In your wallet: ${_m(_have)}', style: const TextStyle(fontWeight: FontWeight.w600)),
            if (_wrong == null && _fee > 0) Text('${_m(readAmount(_t.text) - _fee)} goes to the request, ${_m(_fee)} to GoKonek.', style: const TextStyle(fontSize: 13.5, height: 1.5)),
            if (_have < 1) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton(onPressed: () => Native.open('${AppConfig.site}/wallet/add'), child: const Text('Add funds'))),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 0), child: FilledButton(
            onPressed: _busy || readAmount(_t.text) < 1 || _wrong != null ? null : _send,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: _green, foregroundColor: Colors.white),
            child: _busy ? ring(22) : const Text('Donate'),
          )),
          Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 0), child: Text(_back, style: const TextStyle(fontSize: 13, height: 1.4))),
        ]),
      );
}

/// A request on its way with its papers and video. It goes on while the member looks at other screens.
class FundingSend {
  final String path;
  final Map<String, String> body;
  final List<(String, String, String)> files;
  FundingSend(this.path, this.body, this.files);
  double done = 0;
  String? error;

  static final now = ValueNotifier<FundingSend?>(null);
  static final sent = ValueNotifier<int>(0), _step = ValueNotifier<int>(0);
  static void forget() => now.value = null;

  Future<void> go() async {
    error = null;
    done = 0;
    now.value = this;
    _step.value++;
    try {
      await GkApi.postFiles(path, body, files, onProgress: (p) { done = p; _step.value++; });
      if (now.value != this) return;
      now.value = null;
      sent.value++;
      final c = Native.nav.currentContext;
      if (c != null && c.mounted) Native.say(c, 'Your request was sent. You will get a notification after we check it.');
    } catch (e) {
      error = e is GkError ? e.message : 'It was not sent. Check your connection and try again.';
      _step.value++;
    }
  }
}

/// How far the request is, or why it was not sent, with one tap to try again.
class FundingBar extends StatelessWidget {
  const FundingBar({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([FundingSend.now, FundingSend._step]), builder: (context, _) {
        final s = FundingSend.now.value;
        if (s == null) return const SizedBox.shrink();
        return boxed(context, [
          Text(s.error ?? (s.done < 1 ? 'Sending your request, ${(s.done * 100).floor()}%' : 'Saving your request'), style: const TextStyle(height: 1.4, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (s.error == null) ...[ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: s.done < 1 ? s.done : null, minHeight: 8)), const SizedBox(height: 6), const Text('You can look at other screens. Do not close the app.', style: TextStyle(fontSize: 13))]
          else Row(children: [Expanded(child: OutlinedButton(onPressed: FundingSend.forget, child: const Text('Discard'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: s.go, child: const Text('Try again')))]),
        ]);
      });
}

/// Ask for help, or change a request. An admin checks the ID, the papers and the video before anyone else sees it.
class FundingFormPage extends StatefulWidget {
  final int? id;
  const FundingFormPage({super.key, this.id});
  @override
  State<FundingFormPage> createState() => _FundingFormPageState();
}

class _FundingFormPageState extends State<FundingFormPage> with Asks, Loads {
  final List<(String, String)> _papers = []; // where it is on the phone, its name
  (String, String)? _video, _permit;
  bool _verify = false, _looking = false;
  String _kind = '';
  static const _ready = 'photos/gk-art/funding-'; // where the ready covers of the website are
  Json get _was => mapOf(j?['now']);
  int get _had => (_was['papers'] as List? ?? const []).length;

  @override
  Future<Json> read() async {
    final x = await _get('form', {if (widget.id != null) 'id': '${widget.id}'});
    _verify = x['ok'] != true && x['verify'] == true;
    return x;
  }

  /// Who must add a DSWD permit is a choice of the admin on the website: off, group or all.
  bool get _needPermit => j?['permit'] == 'all' || (j?['permit'] == 'group' && val('relation') == 'group');

  /// The ready cover follows what the request is for, and never replaces the member's own picture.
  void _auto() {
    final k = val('kind'), now = val('cover_image');
    if (k == _kind) return;
    _kind = k;
    final c = pairs(j!['covers']).where((x) => x[0] == k).firstOrNull;
    if (c != null && (now.isEmpty || now.startsWith(_ready))) { asks['cover_image']!['v'] = c[1]; asks['cover_image']!.remove('bad'); }
  }

  @override
  Widget q(String n) => Question(asks[n]!, key: ValueKey('$n$round'), changed: () => setState(_auto));

  Widget _covers(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Use your own photo, or tap a ready one:', style: TextStyle(fontSize: 13.5)),
        const SizedBox(height: 8),
        SizedBox(height: 104, child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final x in pairs(j!['covers'])) Padding(padding: const EdgeInsets.only(right: 8), child: SizedBox(width: 128, child: Semantics(selected: val('cover_image') == x[1], button: true, child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: sending ? null : () => setState(() { asks['cover_image']!['v'] = x[1]; asks['cover_image']!.remove('bad'); }),
            child: Column(children: [
              Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(width: 2.5, color: val('cover_image') == x[1] ? Theme.of(context).colorScheme.primary : Colors.transparent)),
                padding: const EdgeInsets.all(1),
                child: ClipRRect(borderRadius: BorderRadius.circular(7), child: Pic('${x[2]}', height: 68, parts: 3)),
              ),
              const SizedBox(height: 4),
              Text('${pairs(j!['kinds']).where((k) => k[0] == x[0]).firstOrNull?[1] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
            ]),
          )))),
        ])),
      ]);

  @override
  void got() {
    String v(String k) => '${_was[k] ?? ''}';
    _kind = v('kind');
    ask('title', 'text', 'Title', v: v('title'), req: true, max: 100, hint: 'Help for the surgery of my mother');
    ask('kind', 'pick', 'What is it for?', v: v('kind'), req: true, opts: pairs(j!['kinds']));
    ask('amount', 'number', 'How much do you need? (₱)', v: v('amount'), req: true);
    ask('description', 'long', 'Tell your story', v: v('description'), req: true, max: 1000, help: 'What happened, and how the money will be used.');
    ask('cover_image', 'upload', 'Cover photo', v: v('cover'), req: true, more: const {'handle': 'x-image'});
    ask('relation', 'pick', 'Who will receive the help?', v: v('relation'), req: true, opts: pairs(j!['relations']));
    ask('beneficiary', 'text', 'Full name of the person or group', v: v('beneficiary'), req: true, max: 100, help: 'Members will see this name.');
    ask('phone', 'tel', 'Mobile number', v: v('phone'), req: true, max: 20, hint: '0917 123 4567');
    ask('permit_no', 'text', 'DSWD solicitation permit number', v: v('permit_no'), req: true, max: 40);
    ask('place', 'pick', 'Where was your video taken?', v: v('place'), req: true, opts: pairs(j!['places']));
    ask('agree', 'yes', 'Everything here is true, and I will use the donations only for this. I understand that a fake request can lead to a banned account and a report to the authorities.');
  }

  Future<void> _addPapers(List<(String, String)> l) async {
    for (final f in l) {
      if (!kIsWeb && await File(f.$1).length() > 10485760) { if (mounted) Native.say(context, '${f.$2} is too big. Each file can be up to 10 MB.'); continue; }
      if (_had + _papers.length >= 8) { if (mounted) Native.say(context, 'You can attach up to 8 files.'); break; }
      _papers.add(f);
    }
    if (mounted) setState(() {});
  }

  Future<void> _permitFile(bool pdf) async {
    (String, String)? f;
    try {
      if (pdf) {
        final x = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf'])]);
        if (x != null) f = (x.path, x.name.toLowerCase().endsWith('.pdf') ? x.name : '${x.name}.pdf');
      } else {
        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, maxHeight: 2400, imageQuality: 88);
        if (x != null) f = (x.path, x.name);
      }
      if (f != null && !kIsWeb && await File(f.$1).length() > 10485760) { if (mounted) Native.say(context, 'The permit file is too big. It can be up to 10 MB.'); return; }
    } catch (_) { if (mounted) Native.say(context, 'The file could not be opened.'); return; }
    if (f != null && mounted) setState(() => _permit = f);
  }

  Future<void> _photos() async {
    final l = await ImagePicker().pickMultiImage(maxWidth: 2400, maxHeight: 2400, imageQuality: 88);
    if (mounted) await _addPapers([for (final x in l) (x.path, x.name)]);
  }

  Future<void> _pdf() async {
    try {
      final l = await openFiles(acceptedTypeGroups: const [XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf'])]);
      if (mounted) await _addPapers([for (final x in l) (x.path, x.name.toLowerCase().endsWith('.pdf') ? x.name : '${x.name}.pdf')]);
    } catch (_) { if (mounted) Native.say(context, 'The file could not be opened.'); }
  }

  Future<void> _film(bool camera) async {
    final x = await ImagePicker().pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery, maxDuration: const Duration(seconds: 60));
    if (x == null || !mounted) return;
    setState(() => _looking = true);
    String? bad;
    if (!kIsWeb) {
      final f = File(x.path), size = await f.length();
      if (size > 314572800) bad = 'The video is ${fileSize(size)}. Record about 1 minute in normal quality, not 4K.';
      if (bad == null) {
        final v = VideoPlayerController.file(f);
        try {
          await v.initialize();
          final s = v.value.duration.inSeconds;
          if (s > 95) bad = 'Please keep the video to about 1 minute. Yours is $s seconds.';
          if (s < 5) bad = 'The video is too short. Show the place and tell why you need help.';
        } catch (_) {/* the website checks it too */}
        await v.dispose();
      }
    }
    if (!mounted) return;
    setState(() { _looking = false; if (bad == null) _video = (x.path, x.name.contains('.') ? x.name : '${x.name}.mp4'); });
    if (bad != null) Native.say(context, bad);
  }

  void _go() {
    final phone = val('phone').replaceAll(RegExp(r'\D'), ''), amount = readAmount(val('amount')), words = utf8.encode(val('description')).length;
    String? need(String n, String w) => val(n).isEmpty ? w : null;
    if (!check({
      'title': val('title').length < 3 ? 'Add a title' : null,
      'kind': need('kind', 'Choose what it is for'),
      'amount': amount <= 0 ? 'Enter how much you need' : null,
      'description': words < 32 ? 'Tell a little more, at least one full sentence' : words > 1000 ? 'Please make your story shorter' : null,
      'cover_image': need('cover_image', 'Add a cover photo'),
      'relation': need('relation', 'Choose who will receive the help'),
      'beneficiary': val('beneficiary').length < 3 ? 'Enter the full name' : null,
      'phone': RegExp(r'^(63|0)9\d{9}$').hasMatch(phone) ? null : 'Enter a mobile number we can call, like 0917 123 4567',
      if (_needPermit) 'permit_no': val('permit_no').length < 4 ? 'Enter the number of the permit' : null,
      'place': need('place', 'Choose where the video was taken'),
      'agree': asks['agree']!['v'] == true ? null : 'Please confirm that everything is true',
    })) return;
    if (_had == 0 && _papers.length < 2) return Native.say(context, 'Attach at least 2 files: your valid ID and one paper that proves the need.');
    if (_needPermit && _permit == null && _was['permit_sent'] != true) return Native.say(context, 'Attach the DSWD solicitation permit.');
    if (_video == null && _was['video'] != true) return Native.say(context, 'Add the video taken at the barangay hall or hospital.');
    if (FundingSend.now.value != null) return Native.say(context, 'Your other request is still being sent.');
    submit(() async {
      final path = widget.id == null ? '/includes/ajax/posts/funding.php?do=publish' : '/includes/ajax/posts/edit.php';
      final body = {
        if (widget.id != null) ...{'handle': 'funding', 'id': '${widget.id}'},
        for (final n in const ['title', 'kind', 'description', 'cover_image', 'relation', 'beneficiary', 'phone', 'place']) n: val(n),
        'amount': amount == amount.roundToDouble() ? '${amount.round()}' : '$amount', 'agree': '1',
        if (_needPermit) 'permit_no': val('permit_no'),
      };
      final permit = _needPermit ? _permit : null;
      // the fields first, without the files: a mistake does not cost a long upload
      final r = await GkApi.post(path, {...body, 'dry': '1', 'n_files': '${_papers.length}', 'n_video': _video == null ? '' : '1', 'n_permit': permit == null ? '' : '1'});
      if (r['ok'] != true) throw const GkError('This could not be done. Please try again.');
      if (!mounted) return;
      FundingSend(path, body, [for (final p in _papers) ('proof[]', p.$1, p.$2), if (permit != null) ('permit', permit.$1, permit.$2), if (_video != null) ('video', _video!.$1, _video!.$2)]).go();
      Native.say(context, 'Sending. See My Requests for the progress.');
      Navigator.of(context).pop(true);
    });
  }

  Widget _file(IconData i, String t, VoidCallback? cut) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: [Icon(i, size: 20, color: Look.on(context, _green)), const SizedBox(width: 10), Expanded(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis)), if (cut != null) IconButton(tooltip: 'Remove', onPressed: cut, icon: const Icon(Icons.close, size: 20)) else const SizedBox(height: 40)]));

  @override
  Widget build(BuildContext context) {
    final grey = TextStyle(fontSize: 13, height: 1.45, color: Theme.of(context).colorScheme.onSurfaceVariant), fee = j?['fee'] as num? ?? 0;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(widget.id == null ? 'Ask for Help' : 'Edit request')),
      bottomNavigationBar: j == null ? null : save(widget.id == null ? 'Send for checking' : 'Send again for checking', _looking ? null : _go),
      body: j == null
          ? (_verify && error != null ? ListView(children: [Nothing(icon: Icons.verified_outlined, title: 'Get Verified first', text: 'Only verified members can ask for donations.', button: 'Get Verified', onTap: () => Native.open('${AppConfig.site}/settings/verification'))]) : wait())
          : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              boxed(context, [Text('An admin checks every request first. Nobody else can see it until it is approved.${fee > 0 ? ' GoKonek keeps $fee% of each donation to run the site.' : ''}', style: const TextStyle(height: 1.45))]),
              boxed(context, [boxTitle('Your request'), for (final n in const ['title', 'kind', 'amount', 'description', 'cover_image']) q(n), if (pairs(j!['covers']).isNotEmpty) _covers(context)]),
              boxed(context, [boxTitle('Who it is for'), for (final n in const ['relation', 'beneficiary']) q(n)]),
              boxed(context, [
                boxTitle('For checking only'),
                Text('Only GoKonek admins can see your number, papers and video.', style: grey),
                const SizedBox(height: 14),
                q('phone'),
                const Text('Valid ID and proof of the need', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Proof can be a medical abstract, hospital bill, barangay or police report, death certificate or school bill. Pictures or PDF, up to 10 MB each.', style: grey),
                const SizedBox(height: 8),
                for (final p in (_was['papers'] as List? ?? const [])) _file(Icons.check_circle_outline, 'Sent: $p', null),
                for (final p in [..._papers]) _file(Icons.description_outlined, p.$2, sending ? null : () => setState(() => _papers.remove(p))),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: sending ? null : _photos, icon: const Icon(Icons.photo_outlined, size: 19), label: const Text('Photos'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(onPressed: sending ? null : _pdf, icon: const Icon(Icons.picture_as_pdf_outlined, size: 19), label: const Text('PDF'))),
                ]),
              ]),
              if (_needPermit) boxed(context, [
                boxTitle('DSWD solicitation permit'),
                Text('${j!['permit'] == 'group' ? 'Needed when a group or organization will receive the help. ' : ''}Check that the permit is not expired. Only GoKonek admins can see it.', style: grey),
                const SizedBox(height: 14),
                q('permit_no'),
                if (_permit != null) _file(Icons.description_outlined, _permit!.$2, sending ? null : () => setState(() => _permit = null))
                else if (_was['permit_sent'] == true) _file(Icons.check_circle_outline, 'Your permit was sent. A new one replaces it.', null),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: sending ? null : () => _permitFile(false), icon: const Icon(Icons.photo_outlined, size: 19), label: const Text('Photo'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(onPressed: sending ? null : () => _permitFile(true), icon: const Icon(Icons.picture_as_pdf_outlined, size: 19), label: const Text('PDF'))),
                ]),
              ]),
              boxed(context, [
                boxTitle('Video, about 1 minute'),
                Text('Take it at the barangay hall or hospital. Say your name, the date today and why you need help. Show your face and the place. Ask first before you film other people.', style: grey),
                const SizedBox(height: 14),
                q('place'),
                if (_video != null) _file(Icons.videocam_outlined, _video!.$2, sending ? null : () => setState(() => _video = null))
                else if (_was['video'] == true) _file(Icons.check_circle_outline, 'Your video was sent. A new one replaces it.', null),
                if (_looking) const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator())
                else Row(children: [
                  Expanded(child: FilledButton.tonalIcon(onPressed: sending ? null : () => _film(true), icon: const Icon(Icons.videocam_outlined, size: 19), label: const Text('Record'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(onPressed: sending ? null : () => _film(false), icon: const Icon(Icons.video_library_outlined, size: 19), label: const Text('Choose'))),
                ]),
              ]),
              boxed(context, [q('agree')]),
            ]),
    );
  }
}

/// The member who was helped shows where the money went. Every donor gets a notification.
class FundingUpdatePage extends StatefulWidget {
  final int id;
  const FundingUpdatePage(this.id, {super.key});
  @override
  State<FundingUpdatePage> createState() => _FundingUpdatePageState();
}

class _FundingUpdatePageState extends State<FundingUpdatePage> with Asks {
  final List<(String, String)> _photos = [];
  double _done = 0;

  @override
  void initState() {
    super.initState();
    ask('text', 'long', 'What happened?', req: true, max: 1000, help: 'For example: We paid the hospital bill today. Thank you!');
  }

  Future<void> _pick(bool camera) async {
    final l = camera ? [await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2000, maxHeight: 2000, imageQuality: 85)] : await ImagePicker().pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
    if (!mounted) return;
    for (final x in l) {
      if (x == null) continue;
      if (_photos.length >= 6) { Native.say(context, 'You can add up to 6 pictures.'); break; }
      _photos.add((x.path, x.name));
    }
    setState(() {});
  }

  void _go() {
    if (!check({'text': val('text').length < 10 ? 'Tell where the money went, in at least one sentence' : null})) return;
    if (_photos.isEmpty) return Native.say(context, 'Add at least 1 picture, like a receipt.');
    submit(() async {
      await GkApi.postFiles('/includes/ajax/posts/funding-update.php', {'do': 'add', 'id': '${widget.id}', 'text': val('text')}, [for (final p in _photos) ('photos[]', p.$1, p.$2)], onProgress: (p) { if (mounted) setState(() => _done = p); });
      if (!mounted) return;
      Native.say(context, 'Your update is posted. Your donors got a notification.');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Post an update')),
        bottomNavigationBar: save('Post update', _go),
        body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          boxed(context, [const Text('Show your donors where the money went. Each of them gets a notification.', style: TextStyle(height: 1.45)), const SizedBox(height: 14), q('text')]),
          boxed(context, [
            boxTitle('Receipt or pictures (1 to 6)'),
            const Text('Everyone can see these. Cover ID numbers, addresses and account numbers first.', style: TextStyle(fontSize: 13, height: 1.45)),
            const SizedBox(height: 8),
            for (final p in [..._photos]) Row(children: [const Icon(Icons.image_outlined, size: 20), const SizedBox(width: 10), Expanded(child: Text(p.$2, maxLines: 1, overflow: TextOverflow.ellipsis)), IconButton(tooltip: 'Remove', onPressed: sending ? null : () => setState(() => _photos.remove(p)), icon: const Icon(Icons.close, size: 20))]),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: sending ? null : () => _pick(true), icon: const Icon(Icons.photo_camera_outlined, size: 19), label: const Text('Camera'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(onPressed: sending ? null : () => _pick(false), icon: const Icon(Icons.photo_outlined, size: 19), label: const Text('Photos'))),
            ]),
            if (sending) Padding(padding: const EdgeInsets.only(top: 12), child: LinearProgressIndicator(value: _done > 0 && _done < 1 ? _done : null)),
          ]),
        ]),
      );
}
