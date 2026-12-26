import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import 'api.dart';
import 'rtc.dart';
import 'widgets.dart';

Map _map(Object? x) => x is Map ? x : const {};
List<Json> _maps(Object? x) => [for (final m in (x as List? ?? [])) if (m is Map) Map<String, dynamic>.from(m)];

/// The voice or video room of a group chat, or a GoMatch call. It stays on while the member opens other pages.
class Talk extends ChangeNotifier {
  Talk._();
  static final now = Talk._();

  /// '' nothing, 'room', 'match', or 'ring' (someone is calling on GoMatch)
  String kind = '';
  bool video = false, small = false, up = false; // up: the other side answered
  String name = '', photo = '', note = '';
  int id = 0; // the chat or the call
  int left = 0, secs = 0;
  Rtc? rtc;
  final names = <int, (String, String)>{};
  Timer? _beat, _clock;
  DateTime? _from;
  int _n = 0; // a new number for every room or call: late answers of the old one are dropped
  bool get on => kind.isNotEmpty;
  String get clock => '${secs ~/ 60}:${'${secs % 60}'.padLeft(2, '0')}';

  void _tell() => notifyListeners();
  bool _free(BuildContext c) {
    if (Rtc.inCall() || on || Rtc.now != null) { Native.say(c, Rtc.now != null && !on ? 'Close the live first.' : 'You are already in a call.'); return false; }
    return true;
  }

  void toggleSmall(bool v) { small = v; _tell(); }

  // ---------- rooms ----------
  Future<void> joinRoom(BuildContext c, int chat, String title, String picture, bool cam) async {
    if (kind == 'room' && id == chat) { small = false; return _tell(); }
    if (!_free(c)) return;
    if (!await Rtc.allow(cam)) { if (c.mounted) Native.say(c, 'Allow the microphone for GoKonek in your phone settings first.'); return; }
    final n = ++_n;
    kind = 'room'; id = chat; name = title; photo = picture; video = cam; small = false; up = true; note = 'Joining the room…'; names.clear();
    _tell();
    try {
      final j = await GkApi.room('join_room', {'chat_id': '$chat', 'kind': cam ? 'video' : 'voice'});
      if (n != _n) return;
      if (j['provider'] != 'agora') throw const GkError('This room cannot be opened in the app right now.');
      await _connect('${j['app_id']}', '${j['token']}', '${j['room']}', int.tryParse('${j['uid']}') ?? 0, cam, n);
      if (n != _n) return;
      note = '';
      _here();
      _beat = Timer.periodic(const Duration(seconds: 8), (_) => _here());
      _start(null);
    } catch (e) { if (n == _n) _over(e is GkError ? e.message : 'No connection. Please try again.'); }
  }

  /// Tells the chat that I am in its room, and who else is.
  Future<void> _here() async {
    final n = _n;
    try {
      await GkApi.room('room_presence', {'chat_id': '$id', 'kind': video ? 'video' : 'voice'});
      if (n != _n || !(rtc?.people.any((u) => !names.containsKey(u)) ?? false)) return;
      final r = _map(_map((await GkApi.room('get_chat', {'chat_id': '$id'}))['chat'])['rooms']);
      if (n != _n) return;
      for (final x in [..._maps(r['voice']), ..._maps(r['video'])]) { names[x['user_id'] as int? ?? 0] = ('${x['name']}', '${x['picture'] ?? ''}'); }
      _tell();
    } catch (_) {/* next time */}
  }

  // ---------- GoMatch ----------
  Future<void> callMatch(BuildContext c, int match, String who, String face, bool cam) async {
    if (!_free(c)) return;
    if (!await Rtc.allow(cam)) { if (c.mounted) Native.say(c, 'Allow the microphone for GoKonek in your phone settings first.'); return; }
    final n = ++_n;
    kind = 'match'; id = 0; name = who; photo = face; video = cam; small = false; up = false; note = 'Calling…';
    _tell();
    try {
      await _call(_map((await GkApi.match('call_start', {'match': '$match', 'type': cam ? 'video' : 'audio'}))['call']), n);
    } catch (e) { if (n == _n) _over(e is GkError ? e.message : 'The call could not connect. Check your internet and try again.'); }
  }

  Timer? _ring, _late;
  bool _asking = false;
  final _gone = <int>{};
  /// Is someone calling me on GoMatch right now?
  Future<void> check() async {
    if (on || _asking || Rtc.inCall() || Rtc.now != null) return;
    _asking = true;
    try {
      final c = _map((await GkApi.match('call_incoming'))['call']), i = c['id'] as int? ?? 0;
      if (i == 0 || on || _gone.contains(i)) return;
      final n = ++_n, p = _map(c['peer']);
      kind = 'ring'; id = i; name = '${p['name']}'; photo = '${p['photo'] ?? ''}'; video = c['type'] == 'video'; small = false; note = video ? 'GoMatch video call' : 'GoMatch call';
      _tell();
      void buzz() { HapticFeedback.vibrate(); SystemSound.play(SystemSoundType.alert); }
      buzz();
      _ring = Timer.periodic(const Duration(milliseconds: 1600), (_) => buzz());
      _beat = Timer.periodic(const Duration(seconds: 3), (_) => _state(n));
      _late = Timer(Duration(seconds: c['ring_left'] as int? ?? 45), () { if (n == _n && kind == 'ring') _over(''); });
    } catch (_) {/* next time */} finally { _asking = false; }
  }

  Future<void> answer() async {
    if (kind != 'ring') return;
    final i = id, n = ++_n;
    _quiet();
    if (!await Rtc.allow(video)) { note = 'Allow the microphone for GoKonek in your phone settings to answer.'; return _tell(); }
    kind = 'match'; up = false; note = 'Connecting…';
    _tell();
    try { await _call(_map((await GkApi.match('call_answer', {'call': '$i'}))['call']), n); } catch (e) { if (n == _n) _over(e is GkError ? e.message : 'The call could not connect.'); }
  }

  Future<void> decline() async {
    final i = id;
    _gone.add(i);
    _over('');
    try { await GkApi.match('call_decline', {'call': '$i'}); } catch (_) {}
  }

  Future<void> _call(Map j, int n) async {
    if (n != _n) { GkApi.match('call_end', {'call': '${j['id']}'}).ignore(); return; } // hung up meanwhile
    id = j['id'] as int; left = j['seconds_left'] as int? ?? j['max_seconds'] as int? ?? 0;
    await _connect('${j['app_id']}', '${j['token']}', '${j['channel']}', j['uid'] as int, video, n);
    if (n != _n) return;
    rtc!.onLeft = (_) { if (n == _n) end('The call ended.'); };
    rtc!.onTimeUp = () { if (n == _n) end('The call reached the time limit.'); };
    if (j['role'] == 'callee') { up = true; note = ''; _start(left); }
    _tell();
    _beat = Timer.periodic(const Duration(milliseconds: 2500), (_) => _state(n));
  }

  Future<void> _state(int n) async {
    try {
      final s = _map((await GkApi.match('call_state', {'call': '$id'}))['call'])['status'];
      if (n != _n) return;
      if (kind == 'ring') { if (s != 'ringing') _over(''); return; }
      switch (s) {
        case 'declined': end('They are not available right now.');
        case 'missed': end('No answer.');
        case 'ended' || 'cancelled': end('The call ended.');
        case 'active' when !up: up = true; note = ''; _start(left); _tell();
      }
    } catch (_) {/* next time */}
  }

  // ---------- both ----------
  Future<void> _connect(String app, String token, String room, int uid, bool cam, int n) async {
    final r = Rtc.make();
    rtc = r;
    r.addListener(() { if (r != rtc) return; if (r.closed) { end(''); } else { _tell(); } });
    await r.open(app, RtcMode.talk, camera: cam);
    if (n != _n) { r.close(); return; }
    await r.join(token, room, uid);
  }

  void _start(int? max) {
    _from = DateTime.now(); secs = 0;
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      secs = DateTime.now().difference(_from!).inSeconds;
      if (max != null && max > 0 && secs >= max) return end('The call reached the time limit.');
      _tell();
    });
  }

  void _quiet() { _ring?.cancel(); _beat?.cancel(); _late?.cancel(); _ring = _beat = _late = null; }

  /// Hang up, or leave the room.
  void end([String why = '']) {
    final k = kind, i = id;
    if (k.isEmpty) return;
    _over(why);
    if (k == 'room') GkApi.room('room_presence', {'chat_id': '$i', 'kind': ''}).ignore();
    if (k == 'match' && i > 0) GkApi.match('call_end', {'call': '$i'}).ignore();
  }

  void _over(String why) {
    _n++;
    _quiet();
    _clock?.cancel();
    final r = rtc;
    rtc = null; kind = ''; up = false; secs = 0; note = '';
    r?.close();
    _tell();
    final c = Native.nav.currentContext;
    if (why.isNotEmpty && c != null) Native.say(c, why);
  }
}

/// Draws the room or call over the whole app: full screen, or a small bubble.
class TalkOverlay extends StatelessWidget {
  const TalkOverlay({super.key});
  static const _dark = Color(0xFF15171B);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Talk.now,
        builder: (context, _) {
          final t = Talk.now;
          if (!t.on) return const SizedBox.shrink();
          return t.small ? _bubble(context, t) : Positioned.fill(child: Material(color: _dark, child: SafeArea(child: t.kind == 'ring' ? _ringing(t) : _full(t))));
        },
      );

  Widget _face(String url, double r, String name) => !url.startsWith('http')
      ? CircleAvatar(radius: r, backgroundColor: AppConfig.brand, child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(), style: TextStyle(color: Colors.white, fontSize: r * .8, fontWeight: FontWeight.w700)))
      : ClipOval(child: SizedBox(width: r * 2, height: r * 2, child: PassPic(url, height: r * 2, parts: 3)));

  Widget _round(IconData i, String label, VoidCallback onTap, {bool on = false, Color? color, double r = 27}) => SizedBox(width: 68, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Material(color: color ?? (on ? Colors.white : Colors.white24), shape: const CircleBorder(), clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: SizedBox(width: r * 2, height: r * 2, child: Icon(i, size: r, color: color != null || !on ? Colors.white : Colors.black)))),
        const SizedBox(height: 6),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
      ]));

  Widget _ringing(Talk t) => Column(children: [
        const Spacer(),
        _face(t.photo, 60, t.name),
        const SizedBox(height: 18),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(t.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800))),
        const SizedBox(height: 6),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(t.note, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15))),
        const Spacer(flex: 2),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _round(Icons.call_end, 'Decline', t.decline, color: const Color(0xFFE02424), r: 34),
          _round(t.video ? Icons.videocam : Icons.call, 'Answer', t.answer, color: const Color(0xFF16A34A), r: 34),
        ]),
        const SizedBox(height: 36),
      ]);

  Widget _full(Talk t) {
    final r = t.rtc, room = t.kind == 'room';
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 6, 12, 6), child: Row(children: [
        IconButton(tooltip: 'Make it small', color: Colors.white, icon: const Icon(Icons.keyboard_arrow_down, size: 30), onPressed: () => t.toggleSmall(true)),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
          Text(r?.problem ?? (t.note.isNotEmpty ? t.note : room ? '${t.video ? 'Video' : 'Voice'} room · ${(r?.people.length ?? 0) + 1} here · ${t.clock}' : t.clock), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ])),
      ])),
      Expanded(child: r == null ? Center(child: _face(t.photo, 56, t.name)) : room ? _grid(t, r) : _pair(t, r)),
      Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 22), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _round((r?.muted ?? false) ? Icons.mic_off : Icons.mic, (r?.muted ?? false) ? 'Unmute' : 'Mute', () => r?.mute(!r.muted), on: r?.muted ?? false),
        if (!t.video) _round((r?.speaker ?? true) ? Icons.volume_up : Icons.hearing, 'Speaker', () => r?.loud(!r.speaker), on: !(r?.speaker ?? true)),
        if (t.video) _round((r?.cameraOff ?? false) ? Icons.videocam_off : Icons.videocam, 'Camera', () => r?.hideCamera(!r.cameraOff), on: r?.cameraOff ?? false),
        if (t.video) _round(Icons.cameraswitch, 'Flip', () => r?.flip()),
        _round(Icons.call_end, room ? 'Leave' : 'End', () => t.end(), color: const Color(0xFFE02424)),
      ])),
    ]);
  }

  Widget _pair(Talk t, Rtc r) {
    final who = r.people.isEmpty ? null : r.people.first, seen = t.up && who != null && r.video.contains(who);
    return Stack(children: [
      Positioned.fill(child: seen ? r.view(who) : Center(child: Column(mainAxisSize: MainAxisSize.min, children: [_face(t.photo, 62, t.name), const SizedBox(height: 14), Text(t.up ? (t.video ? 'Camera is off' : 'Voice call') : t.note, style: const TextStyle(color: Colors.white70))]))),
      if (t.video && !r.cameraOff) Positioned(right: 12, top: 8, width: 104, height: 150, child: ClipRRect(borderRadius: BorderRadius.circular(14), child: r.view(0))),
    ]);
  }

  Widget _grid(Talk t, Rtc r) {
    final l = [0, ...r.people], me = _map(Native.me.value);
    return LayoutBuilder(builder: (context, b) {
      final cols = l.length <= 2 ? 1 : l.length <= 6 ? 2 : 3, rows = (l.length / cols).ceil(), h = ((b.maxHeight - 8 * rows) / rows).clamp(120.0, b.maxHeight);
      return GridView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: h),
        itemCount: l.length,
        itemBuilder: (_, i) {
          final u = l[i];
          final (n, p) = u == 0 ? ('You', '${me['avatar'] ?? ''}') : t.names[u] ?? ('Member', '');
          final pic = u == 0 ? t.video && !r.cameraOff : r.video.contains(u);
          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: const Color(0xFF23262D), borderRadius: BorderRadius.circular(16)),
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(width: 2.5, color: r.talking.contains(u) ? const Color(0xFF22C55E) : Colors.transparent)),
            child: Stack(children: [
              Positioned.fill(child: pic ? r.view(u) : Center(child: _face(p, (h * .22).clamp(24.0, 56.0), n))),
              Positioned(left: 8, right: 8, bottom: 8, child: Row(children: [
                Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)), child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)))),
                if (u == 0 && r.muted) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.mic_off, size: 18, color: Colors.white)),
              ])),
            ]),
          );
        },
      );
    });
  }

  Widget _bubble(BuildContext context, Talk t) => Positioned(
        left: 12, right: 12, bottom: MediaQuery.paddingOf(context).bottom + 92,
        child: Material(
          color: const Color(0xFF166534), elevation: 8, borderRadius: BorderRadius.circular(28), clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: () => t.toggleSmall(false), child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 6, 6), child: Row(children: [
            Icon(t.video ? Icons.videocam : t.kind == 'room' ? Icons.headset_mic : Icons.call, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text('${t.name} · ${t.up ? t.clock : t.note}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
            IconButton(tooltip: 'Mute', color: Colors.white, icon: Icon((t.rtc?.muted ?? false) ? Icons.mic_off : Icons.mic), onPressed: () => t.rtc?.mute(!(t.rtc?.muted ?? false))),
            IconButton.filled(tooltip: 'End', style: IconButton.styleFrom(backgroundColor: const Color(0xFFE02424)), icon: const Icon(Icons.call_end, color: Colors.white), onPressed: () => t.end()),
          ]))),
        ),
      );
}
