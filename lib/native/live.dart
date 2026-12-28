import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'rtc.dart';
import 'talk.dart';
import 'widgets.dart';
import 'site.dart';

List<Json> _maps(Object? x) => [for (final m in (x as List? ?? [])) if (m is Map) Map<String, dynamic>.from(m)];
const _red = Color(0xFFE02424);

Widget _tag(String t, {Color color = Colors.black54, IconData? icon}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [if (icon != null) ...[Icon(icon, size: 15, color: Colors.white), const SizedBox(width: 5)], Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)))]),
    );

Widget _btn(IconData i, String tip, VoidCallback? f, {bool on = false}) => IconButton.filled(tooltip: tip, style: IconButton.styleFrom(backgroundColor: on ? Colors.white : Colors.black54, foregroundColor: on ? Colors.black : Colors.white), icon: Icon(i), onPressed: f);

/// Comments and viewers of a live, asked for every few seconds.
class _Talks extends ChangeNotifier {
  final int post;
  final comments = <Json>[];
  int count = 0;
  bool ended = false, _busy = false;
  Timer? _t;
  _Talks(this.post) { look(); _t = Timer.periodic(const Duration(seconds: 4), (_) => look()); }
  Future<void> look() async {
    if (_busy || _t == null && comments.isNotEmpty) return;
    _busy = true;
    try {
      final last = comments.isEmpty ? 0 : comments.last['id'] as int;
      final j = await GkApi.get('live', {'t': 'stats', 'id': '$post', 'last': '$last'});
      if (_off || j['ok'] != true) return;
      final have = {for (final c in comments) c['id']};
      comments.addAll(_maps(j['comments']).where((c) => have.add(c['id'])));
      if (comments.length > 200) comments.removeRange(0, comments.length - 200);
      count = j['count'] as int? ?? 0;
      ended = j['ended'] == true;
      notifyListeners();
    } catch (_) {/* next time */} finally { _busy = false; }
  }
  bool _off = false;
  @override
  void dispose() { _off = true; _t?.cancel(); super.dispose(); }
}

class _Comments extends StatelessWidget {
  final _Talks t;
  const _Comments(this.t);
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black], stops: [0, .2]).createShader(r),
        blendMode: BlendMode.dstIn,
        child: ListView.builder(
          reverse: true,
          padding: const EdgeInsets.fromLTRB(12, 20, 60, 8),
          itemCount: t.comments.length,
          itemBuilder: (_, i) {
            final c = t.comments[t.comments.length - 1 - i];
            return Padding(padding: const EdgeInsets.only(top: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Avatar('${c['avatar'] ?? ''}', 15),
              const SizedBox(width: 8),
              Flexible(child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${c['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)), Text('${c['text']}'.isEmpty ? 'Sent a photo' : '${c['text']}', style: const TextStyle(color: Colors.white, fontSize: 14))]),
              )),
            ]));
          },
        ),
      );
}

class _Write extends StatefulWidget {
  final _Talks t;
  final List<Widget> more;
  const _Write(this.t, {this.more = const []});
  @override
  State<_Write> createState() => _WriteState();
}

class _WriteState extends State<_Write> {
  final _t = TextEditingController();
  bool _busy = false;
  @override
  void dispose() { _t.dispose(); super.dispose(); }
  Future<void> _send() async {
    final s = _t.text.trim();
    if (s.isEmpty || _busy) return;
    setState(() => _busy = true);
    try { await GkApi.comment('post', widget.t.post, s); _t.clear(); await widget.t.look(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(12, 4, 8, 10), child: Row(children: [
        Expanded(child: TextField(
          controller: _t, style: const TextStyle(color: Colors.white), minLines: 1, maxLines: 3, textCapitalization: TextCapitalization.sentences, onSubmitted: (_) => _send(), textInputAction: TextInputAction.send,
          decoration: InputDecoration(hintText: 'Write a comment', hintStyle: const TextStyle(color: Colors.white70), filled: true, fillColor: Colors.black45, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              suffixIcon: IconButton(tooltip: 'Send', icon: const Icon(Icons.send, color: Colors.white), onPressed: _busy ? null : _send)),
        )),
        ...widget.more,
      ]));
}

/// Watching someone's live.
class LivePage extends StatefulWidget {
  final int id;
  const LivePage(this.id, {super.key});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  Json? _j;
  String? _error;
  Rtc? _r;
  _Talks? _t;
  bool _in = false, _liked = false;
  Json get _p => Map<String, dynamic>.from(_j?['post'] as Map? ?? {});

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _leave(); _t?.dispose(); super.dispose(); }

  void _leave() {
    _r?.removeListener(_tell);
    _r?.close();
    _r = null;
    if (_in) GkApi.post('/includes/ajax/live/reaction.php', {'do': 'leave', 'post_id': '${widget.id}'}).ignore();
    _in = false;
  }
  void _tell() { if (!mounted) return; if (_r?.closed ?? false) { Navigator.maybePop(context); return; } setState(() {}); }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.get('live', {'t': 'watch', 'id': '${widget.id}'});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() => _error = '${j['error'] ?? 'This live is not available.'}');
      setState(() { _j = j; _liked = '${_p['mine'] ?? ''}'.isNotEmpty; });
      if (j['ended'] == true || _p['locked'] == true) return;
      if (Rtc.inCall() || Talk.now.on) return setState(() => _error = 'End your call first, then watch the live.');
      final r = Rtc.make()..addListener(_tell);
      _r = r;
      final a = await GkApi.post('/includes/ajax/live/reaction.php', {'do': 'join', 'post_id': '${widget.id}'});
      _in = true;
      if (!mounted) return _leave();
      if (a['live_ended'] == true) { _leave(); return setState(() => _j = {...j, 'ended': true}); }
      await r.open('${j['app']}', RtcMode.watch);
      if (!mounted) return;
      await r.join('${a['agora_audience_token']}', '${a['agora_channel_name']}', int.tryParse('${a['agora_audience_uid']}') ?? 0);
      if (!mounted) return;
      setState(() => _t = _Talks(widget.id)..addListener(_stats));
    } catch (e) { if (mounted) { _leave(); setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); } }
  }

  void _stats() {
    if (!mounted) return;
    if (_t!.ended && _j!['ended'] != true) { _leave(); _j = {..._j!, 'ended': true}; }
    setState(() {});
  }

  Future<void> _like() async {
    setState(() => _liked = !_liked);
    try { await GkApi.react(widget.id, 'love', _liked); } catch (e) { if (mounted) { setState(() => _liked = !_liked); Native.say(context, e); } }
  }

  @override
  Widget build(BuildContext context) {
    final j = _j, r = _r, p = _p, ended = j?['ended'] == true, host = r == null || r.people.isEmpty ? null : r.video.isEmpty ? r.people.first : r.video.first, thumb = '${j?['thumb'] ?? ''}';
    Widget mid(IconData i, String t, {String? s, String? b, VoidCallback? f}) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 52, color: Colors.white70), const SizedBox(height: 14), Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          if (s != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
          if (b != null) Padding(padding: const EdgeInsets.only(top: 18), child: FilledButton(onPressed: f, child: Text(b))),
        ])));
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        if (thumb.isNotEmpty) Positioned.fill(child: Opacity(opacity: .45, child: Pic(thumb))),
        if (!ended && r != null && host != null && r.video.contains(host)) Positioned.fill(child: r.view(host)),
        Positioned.fill(child: SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(10, 8, 4, 0), child: Row(children: [
            if (p.isNotEmpty) Expanded(child: InkWell(onTap: () => openPerson(p), child: Row(children: [
              Avatar('${p['avatar'] ?? ''}', 20), const SizedBox(width: 9),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)), const SizedBox(height: 3),
                Row(children: [if (!ended) ...[_tag('LIVE', color: _red), const SizedBox(width: 6), Flexible(child: _tag('${_t?.count ?? 0}', icon: Icons.visibility))] else _tag('Ended')])])),
            ]))) else const Spacer(),
            _btn(Icons.close, 'Close', () => Navigator.pop(context)),
          ])),
          Expanded(child: _error != null
              ? mid(Icons.wifi_off, _error!, b: 'Try again', f: _load)
              : j == null
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : p['locked'] == true
                      ? mid(Icons.lock_outline, 'This live is for subscribers or buyers', b: 'See how to watch', f: () => Native.push(SitePage('/posts/${p['id']}', title: 'Live')))
                      : ended
                          ? mid(Icons.videocam_off_outlined, 'This live has ended', s: 'Follow ${p['name']} to know when the next one starts.', b: 'See the profile', f: () => openPerson(p))
                          : Stack(children: [
                              if (host == null) mid(Icons.podcasts, r?.problem ?? 'Waiting for the video…') else if (r!.problem != null) Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.all(12), child: _tag(r.problem!))),
                              if (_t != null) Positioned(left: 0, right: 0, bottom: 0, height: 260, child: _Comments(_t!)),
                            ])),
          if (_t != null && !ended) j?['comments'] == false
              ? Padding(padding: const EdgeInsets.all(12), child: _tag('Comments are off'))
              : _Write(_t!, more: [
                  if (j?['tips'] == true) IconButton(tooltip: 'Send a tip', color: Colors.white, icon: const Icon(Icons.volunteer_activism), onPressed: () => sendTip(context, p['uid'] as int? ?? 0, '${p['name']}')),
                  IconButton(tooltip: 'Like', icon: Icon(_liked ? Icons.favorite : Icons.favorite_border, color: _liked ? const Color(0xFFFF4D6D) : Colors.white), onPressed: _like),
                ]),
        ]))),
      ]),
    );
  }
}

/// Going live with the phone's camera.
class GoLivePage extends StatefulWidget {
  /// Where: page, group or event with its number; empty is my own profile.
  final Map<String, String> on;
  const GoLivePage({super.key, this.on = const {}});
  @override
  State<GoLivePage> createState() => _GoLivePageState();
}

class _GoLivePageState extends State<GoLivePage> {
  Json? _j;
  String? _error, _step;
  Rtc? _r;
  _Talks? _t;
  int _post = 0, _secs = 0, _top = 0;
  bool _tips = false, _subs = false, _paid = false, _talks = true, _ended = false, _asked = false;
  final _price = TextEditingController();
  Timer? _tick;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _stop(); _price.dispose(); super.dispose(); }
  void _tell() { if (!mounted) return; if (_r?.closed ?? false) { _r = null; if (_post > 0 && !_ended) _finish(); } setState(() {}); }

  Future<void> _load() async {
    setState(() => _error = null);
    if (Rtc.inCall() || Talk.now.on) return setState(() => _error = 'End your call first, then go live.');
    try {
      final j = await GkApi.get('live', {'t': 'host', ...widget.on});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() => _error = '${j['error'] ?? 'You cannot go live right now.'}');
      setState(() { _j = j; _asked = false; });
      if (!await Rtc.allow(true)) { if (mounted) setState(() { _asked = true; _error = 'Allow the camera and microphone for GoKonek in your phone settings, then try again.'; }); return; }
      if (!mounted) return;
      final r = Rtc.make()..addListener(_tell);
      _r = r;
      await r.open('${j['app']}', RtcMode.host, camera: true);
      if (mounted) setState(() {});
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  Future<void> _go() async {
    final j = _j!, r = _r!;
    if (_paid && (double.tryParse(_price.text.trim()) ?? 0) <= 0) return Native.say(context, 'Write the price of this live first.');
    setState(() => _step = 'Going live…');
    try {
      await r.join('${j['token']}', '${j['channel']}', j['uid'] as int);
      for (var i = 0; i < 40 && !r.joined; i++) { await Future.delayed(const Duration(milliseconds: 250)); if (!mounted) return; }
      if (!r.joined) throw const GkError('Could not connect. Check your internet and try again.');
      final pic = await r.still();
      if (!mounted) return;
      final a = await GkApi.post('/includes/ajax/live/reaction.php', {'do': 'start', 'agora_channel_name': '${j['channel']}', 'video_thumbnail': pic, if ('${j['node'] ?? ''}'.isNotEmpty) ...{'node': '${j['node']}', 'node_id': '${j['node_id']}'}, 'tips_enabled': '$_tips', 'for_subscriptions': '$_subs', if (_paid) ...{'is_paid': 'true', 'post_price': _price.text.trim()}});
      final id = int.tryParse('${a['post_id']}') ?? 0;
      if (id == 0) throw const GkError('The live could not start. Please try again.');
      if (!mounted) { GkApi.post('/includes/ajax/live/reaction.php', {'do': 'end', 'post_id': '$id'}).ignore(); return; }
      final from = DateTime.now();
      setState(() { _post = id; _step = null; _t = _Talks(id)..addListener(() { if (mounted) setState(() { if (_t!.count > _top) _top = _t!.count; }); }); });
      _tick = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() => _secs = DateTime.now().difference(from).inSeconds); });
    } catch (e) {
      if (!mounted) return;
      _r?.removeListener(_tell); _r?.close(); _r = null;
      setState(() { _step = null; _error = e is GkError ? e.message : 'The live could not start. Please try again.'; });
    }
  }

  /// Off the air. The website closes the post, so nobody waits for a video that does not come.
  void _stop() {
    _tick?.cancel();
    if (_post > 0 && !_ended) { _ended = true; GkApi.post('/includes/ajax/live/reaction.php', {'do': 'end', 'post_id': '$_post'}).ignore(); }
    _r?.removeListener(_tell); _r?.close(); _r = null;
    _t?.dispose(); _t = null;
  }
  void _finish() { _stop(); if (mounted) setState(() {}); }

  Future<void> _close() async {
    if (_post > 0 && !_ended) { if (await sure(context, 'End your live?', 'End live', text: 'Everyone watching will see that it ended.')) _finish(); return; }
    if (mounted) Navigator.pop(context);
  }

  String get _clock => '${_secs >= 3600 ? '${_secs ~/ 3600}:' : ''}${'${_secs ~/ 60 % 60}'.padLeft(2, '0')}:${'${_secs % 60}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final j = _j, r = _r, live = _post > 0 && !_ended;
    Widget opt(String t, bool on, ValueChanged<bool> f) => FilterChip(label: Text(t), selected: on, onSelected: (v) => setState(() => f(v)));
    Widget words(IconData i, String t, List<Widget> b, {String? s}) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 54, color: Colors.white70), const SizedBox(height: 14), Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)), if (s != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15))), const SizedBox(height: 20), ...b])));
    return PopScope(
      canPop: !live && _step == null,
      onPopInvokedWithResult: (did, _) { if (!did) _close(); },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          if (r != null && !r.cameraOff) Positioned.fill(child: r.view(0)),
          Positioned.fill(child: SafeArea(child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(10, 8, 4, 0), child: Row(children: [
              if (live) ...[_tag('LIVE', color: _red), const SizedBox(width: 6), _tag(_clock), const SizedBox(width: 6), _tag('${_t?.count ?? 0}', icon: Icons.visibility)] else if (j != null && _error == null && !_ended) Expanded(child: Align(alignment: Alignment.centerLeft, child: _tag('${j['node'] ?? ''}'.isEmpty ? 'On your profile' : 'On ${j['title']}'))) else const Spacer(),
              if (live) const Spacer(),
              if (live) FilledButton(style: FilledButton.styleFrom(backgroundColor: _red, foregroundColor: Colors.white), onPressed: _close, child: const Text('End')) else _btn(Icons.close, 'Close', _step != null ? null : () => Navigator.pop(context)),
              const SizedBox(width: 6),
            ])),
            Expanded(child: _error != null
                ? words(_asked ? Icons.videocam_off_outlined : Icons.info_outline, _error!, [FilledButton(onPressed: _load, child: const Text('Try again')), if (j == null && _error!.contains('verify')) TextButton(onPressed: () => Native.open('${AppConfig.site}/settings/verification'), child: const Text('Verify my account'))])
                : _ended
                    ? words(Icons.check_circle_outline, 'Your live has ended', [FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Done'))], s: 'You were live for $_clock.\nMost people watching at one time: $_top')
                    : r == null
                        ? const Center(child: CircularProgressIndicator(color: Colors.white))
                        : Stack(children: [
                            if (r.problem != null) Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.all(12), child: _tag(r.problem!))),
                            if (r.cameraOff) const Center(child: Icon(Icons.videocam_off, size: 60, color: Colors.white54)),
                            if (live && _talks) Positioned(left: 0, right: 56, bottom: 0, height: 270, child: _Comments(_t!)),
                            Positioned(right: 6, bottom: 8, child: Column(children: [
                              _btn(Icons.cameraswitch, 'Turn the camera around', r.flip),
                              if (live) ...[
                                _btn(r.muted ? Icons.mic_off : Icons.mic, r.muted ? 'Turn on the microphone' : 'Mute', () => r.mute(!r.muted), on: r.muted),
                                _btn(r.cameraOff ? Icons.videocam_off : Icons.videocam, r.cameraOff ? 'Turn on the camera' : 'Turn off the camera', () => r.hideCamera(!r.cameraOff), on: r.cameraOff),
                                _btn(_talks ? Icons.chat_bubble : Icons.chat_bubble_outline, _talks ? 'Hide comments' : 'Show comments', () => setState(() => _talks = !_talks), on: !_talks),
                              ],
                            ])),
                          ])),
            if (live) _Write(_t!) else if (r != null && _error == null && !_ended) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 18), child: Column(children: [
              if (j!['tips'] == true || j['subs'] == true || j['paid'] == true) Wrap(spacing: 8, children: [if (j['tips'] == true) opt('Allow tips', _tips, (v) => _tips = v), if (j['subs'] == true) opt('Subscribers only', _subs, (v) { _subs = v; if (v) _paid = false; }), if (j['paid'] == true) opt('Paid live', _paid, (v) { _paid = v; if (v) _subs = false; })]),
              if (_paid) Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: _price, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Price to watch', labelStyle: TextStyle(color: Colors.white70), filled: true, fillColor: Colors.black54))),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _red, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)), icon: _step != null ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.podcasts), label: Text(_step ?? 'Go live', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), onPressed: _step != null ? null : _go)),
              const Padding(padding: EdgeInsets.only(top: 8), child: Text('Your friends get a notification when you start.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13))),
            ])),
          ]))),
        ]),
      ),
    );
  }
}

/// A tip from the member's wallet. The website checks the balance and the smallest and largest amount.
Future<void> sendTip(BuildContext context, int to, String name) async {
  final pick = await showModalBottomSheet<int>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 18), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Send a tip to $name', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('It is taken from your GoKonek wallet.'),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final n in const [5, 10, 20, 50, 100]) ActionChip(label: Text('₱$n'), onPressed: () => Navigator.pop(c, n)), ActionChip(label: const Text('Other amount'), onPressed: () => Navigator.pop(c, 0))]),
      ]))));
  if (pick == null || !context.mounted) return;
  var n = '$pick';
  if (pick == 0) {
    final t = await askText(context, 'How much?', lines: 1, max: 7, button: 'Next', hint: 'Amount in pesos');
    if (t == null || !context.mounted) return;
    n = t.replaceAll(RegExp(r'[^0-9.]'), '');
    if ((double.tryParse(n) ?? 0) <= 0) return Native.say(context, 'Type an amount.');
  }
  if (!await sure(context, 'Send ₱$n to $name?', 'Send', text: 'This cannot be taken back.') || !context.mounted) return;
  try {
    await GkApi.post('/includes/ajax/payments/wallet.php?do=send_tip', {'amount': n, 'send_to_id': '$to'});
    Native.money.value++;
    if (context.mounted) Native.say(context, 'Your tip is sent. Thank you!');
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}
