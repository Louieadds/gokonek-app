import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'extras.dart';
import 'look.dart';
import 'profile.dart';
import 'video.dart';
import 'widgets.dart';
import 'stars.dart';

const dayFaces = ['❤️', '😂', '😮', '😢', '👏', '🔥'];

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Map _map(dynamic m) => m is Map ? m : const {};

/// What this phone watched since it opened the app; the website remembers the rest.
final dayWatched = <int>{};
bool _watched(Map s, dynamic m) => dayWatched.contains((m as Map)['id']) || _map(_map(s['extra'])['${m['id']}'])['seen'] == true;

/// Every part of this friend's My Day was watched. Your own never counts.
bool daySeen(Map s) => s['mine'] != true && (s['items'] as List).every((m) => _watched(s, m));

/// My Day: tap right / left for the next or previous one, hold to pause, swipe down to close.
/// [plus] is what the website lets this member do here (reply, react, see viewers).
class StoryPage extends StatefulWidget {
  final List<Json> stories;
  final int at;
  final Map plus;
  final bool saved; // a highlight on a profile: to watch and to react to
  final int highlight;
  final bool own; // my own highlight: who reacted
  const StoryPage(this.stories, this.at, {super.key, this.plus = const {}, this.saved = false, this.highlight = 0, this.own = false});
  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  late int _s = widget.at, _i = 0;
  late final _bar = AnimationController(vsync: this)..addStatusListener((st) { if (st == AnimationStatus.completed) _step(1); });
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  final _reply = TextEditingController();
  final _focus = FocusNode();
  VideoPlayerController? _v, _song;
  final _seen = <int, int>{}; // viewers of my own ones
  final _faces = <int, String>{}; // what they reacted with
  int _run = 0, _holds = 0;
  String _flying = '';
  static bool _quiet = false;

  List get _items => widget.stories[_s]['items'] as List;
  Map get _m => _items[_i] as Map;
  Map<String, dynamic> get _x { final e = widget.stories[_s]['extra']; final x = e is Map ? e['${_m['id']}'] : null; return x is Map<String, dynamic> ? x : x is Map ? Map<String, dynamic>.from(x) : {}; }
  /// The first part not watched yet, or the start.
  int _first() { final s = widget.stories[_s]; if (widget.saved || _mine) return 0; final i = _items.indexWhere((m) => !_watched(s, m)); return i < 0 ? 0 : i; }
  void _keep(String k, dynamic v) { final s = widget.stories[_s]; s['extra'] = <String, dynamic>{..._map(s['extra']), '${_m['id']}': {..._x, k: v}}; }
  bool get _mine => widget.stories[_s]['mine'] == true;
  int get _uid => widget.stories[_s]['uid'] as int? ?? 0;
  bool _can(String k) => !widget.saved && _map(widget.plus['can'])[k] == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focus.addListener(() { _focus.hasFocus ? _hold() : _go(); setState(() {}); });
    _i = _first();
    _show();
    _counts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => s == AppLifecycleState.resumed ? _go() : s == AppLifecycleState.paused ? _hold() : null;

  @override
  void dispose() {
    _run++;
    _hush?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _bar.dispose();
    _fly.dispose();
    _v?.dispose();
    _song?.dispose();
    _reply.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _counts() async {
    if (!_can('viewers')) return;
    final ids = [for (final s in widget.stories) if (s['mine'] == true) for (final m in s['items'] as List) '${(m as Map)['id']}'];
    if (ids.isEmpty) return;
    try {
      final j = await GkApi.storyRead('p_counts', {'ids': ids.take(50).join(',')}), c = _map(j['counts']), f = _map(j['faces']);
      if (mounted) setState(() { for (final i in ids) { _seen[int.parse(i)] = int.tryParse('${c[i] ?? 0}') ?? 0; _faces[int.parse(i)] = (f[i] as List? ?? []).join(); } });
    } catch (_) {/* the list itself still opens */}
  }

  Future<void> _show() async {
    final run = ++_run;
    _holds = 0;
    _bar..stop()..reset();
    final old = _v, was = _song;
    setState(() { _v = null; _song = null; });
    old?.dispose();
    was?.dispose();
    if (!widget.saved && !_mine) { dayWatched.add(_m['id'] as int); GkApi.story('p_seen', {'ids': '${_m['id']}'}).ignore(); }
    final song = _map(_x['song']);
    if (_m['type'] == 'video') {
      final v = videoOf('${_m['src']}');
      try {
        await v.initialize();
      } catch (_) {
        v.dispose();
        if (mounted && run == _run) _step(1);
        return;
      }
      if (!mounted || run != _run) { v.dispose(); return; }
      setState(() => _v = v);
      _bar.duration = v.value.duration > Duration.zero ? v.value.duration : const Duration(seconds: 15);
      if (_quiet || song.isNotEmpty) v.setVolume(0);
      if (_holds == 0) v.play();
    } else {
      try { if ('${_m['src']}'.startsWith('http')) await precacheImage(CachedNetworkImageProvider('${_m['src']}'), context, onError: (_, __) {}); } catch (_) {}
      if (!mounted || run != _run) return;
      _bar.duration = Duration(seconds: song.isNotEmpty ? 15 : (_m['secs'] as int? ?? 5).clamp(3, 60));
    }
    if (song.isNotEmpty) _play(song, run);
    if (_holds == 0) _bar.forward();
    // load the next picture ahead
    if (_i + 1 < _items.length && mounted) {
      final n = _items[_i + 1] as Map;
      if (n['type'] == 'photo' && '${n['src']}'.startsWith('http')) precacheImage(CachedNetworkImageProvider('${n['src']}'), context, onError: (_, __) {}).ignore();
    }
  }

  Future<void> _play(Map song, int run) async {
    if (!'${song['src']}'.startsWith('http')) return;
    final c = videoOf('${song['src']}');
    try {
      await c.initialize();
      if (!mounted || run != _run) { c.dispose(); return; }
      setState(() => _song = c);
      await c.setLooping(true);
      await c.setVolume(_quiet ? 0 : 1);
      if ((song['at'] as int? ?? 0) > 0) await c.seekTo(Duration(seconds: song['at'] as int));
      if (_holds == 0) await c.play();
    } catch (_) { if (run != _run || !mounted) return; c.dispose(); if (identical(_song, c)) _song = null; }
  }

  void _step(int d) {
    if (!mounted) return;
    if (_i + d >= 0 && _i + d < _items.length) {
      _i += d;
    } else if (d > 0 && _s + 1 < widget.stories.length) {
      _s++; _i = _first();
    } else if (d < 0 && _s > 0) {
      _s--; _i = 0;
    } else if (d > 0) {
      Navigator.of(context).maybePop();
      return;
    }
    _reply.clear();
    _show();
  }

  void _hold() { _holds++; _bar.stop(); _v?.pause(); _song?.pause(); }
  void _go() { if (_holds > 0) _holds--; if (_holds > 0) return; if (_bar.duration != null && !_bar.isCompleted) _bar.forward(); _v?.play(); _song?.play(); }

  /// Shows a sheet or page with the story paused behind it.
  Future<T?> _over<T>(Future<T?> Function() f) async { _hold(); final r = await f(); if (mounted) _go(); return r; }

  /// Said in the middle of the screen: at the bottom it would cover the reply field.
  String _said = '';
  Timer? _hush;
  void _tell(Object t) {
    if (!mounted) return;
    _hush?.cancel();
    setState(() => _said = t is GkError ? t.message : t is String ? t : 'No connection. Please try again.');
    _hush = Timer(const Duration(seconds: 2), () { if (mounted) setState(() => _said = ''); });
  }

  Future<bool> _do(String action, Map<String, String> body, String done) async {
    try {
      await GkApi.story(action, {'media_id': '${_m['id']}', ...body});
      if (mounted && done.isNotEmpty) _tell(done);
      return true;
    } catch (e) {
      if (mounted) _tell(e);
      return false;
    }
  }

  Future<void> _react(String e) async {
    final was = _x['react'];
    setState(() { _flying = e; _keep('react', e); });
    _fly.forward(from: 0);
    if (e == '🌟') starBurst(context);
    if (e == '🎆') fireworks(context);
    if (!await _do('p_react', {'emoji': e, if (widget.highlight > 0) 'hl': '${widget.highlight}'}, '') && mounted) setState(() => _keep('react', was));
  }

  /// One-tap replies, as the site gives them. The bolder ones only between adults. A poll or question has its own buttons and needs the room.
  List<String> get _quick => _map(_x['st']).keys.any((k) => k == 'poll' || k == 'question') ? const [] : [if (_x['adult'] == true) for (final t in (widget.plus['quick18'] as List? ?? [])) '$t', for (final t in (widget.plus['quick'] as List? ?? [])) '$t'];

  bool _sending = false;
  Future<void> _sendQuick(String t) async {
    if (_sending) return;
    _sending = true;
    await _do('p_reply', {'text': t}, 'Reply sent to Messages');
    _sending = false;
  }

  Future<void> _sendReply() async {
    final t = _reply.text.trim();
    if (t.isEmpty) return;
    _reply.clear();
    _focus.unfocus();
    if (!await _do('p_reply', {'text': t}, 'Reply sent to Messages') && mounted) _reply.text = t;
  }

  Future<void> _vote(int o) async {
    setState(() => _keep('vote', o));
    try {
      final r = await GkApi.story('p_vote', {'media_id': '${_m['id']}', 'option': '$o'});
      if (mounted) setState(() => _keep('counts', r['poll']));
    } catch (e) {
      if (mounted) { setState(() => _keep('vote', null)); _tell(e); }
    }
  }

  Future<void> _answer(String q) async {
    final t = await _over(() => askText(context, q, button: 'Send', max: 300, hint: 'Your answer (only they see it)'));
    if (t == null || t.isEmpty || !mounted) return;
    if (await _do('p_answer', {'text': t}, 'Answer sent') && mounted) setState(() => _keep('answered', true));
  }

  Future<void> _menu() => _over(() async {
        final hl = _map(widget.plus['can']).isNotEmpty;
        final pick = await showModalBottomSheet<String>(context: context, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (hl) ListTile(leading: const Icon(Icons.star_border), title: const Text('Add to a highlight'), onTap: () => Navigator.pop(c, 'hl')),
          ListTile(leading: const Icon(Icons.add_circle_outline), title: const Text('Add more to My Day'), onTap: () => Navigator.pop(c, 'add')),
          ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete My Day'), onTap: () => Navigator.pop(c, 'delete')),
        ])));
        if (!mounted) return;
        switch (pick) {
          case 'hl':
            await addToHighlight(context, [_m['id'] as int]);
          case 'add':
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StoryCompose()));
          case 'delete':
            if (!await sure(context, 'Delete My Day?', 'Delete', text: _items.length > 1 ? 'All ${_items.length} photos and videos in it are removed.' : null) || !mounted) return;
            try {
              await GkApi.post('/includes/ajax/posts/story.php', {'do': 'delete'});
              if (mounted) Navigator.of(context).pop(true);
            } catch (e) { if (mounted) _tell(e); }
        }
      });

  void _mute() {
    setState(() => _quiet = !_quiet);
    _song?.setVolume(_quiet ? 0 : 1);
    _v?.setVolume(_quiet || _song != null ? 0 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stories[_s], text = '${_m['text'] ?? ''}', x = _x, song = _map(x['song']), src = '${_m['src']}';
    const shade = [Shadow(blurRadius: 8), Shadow(blurRadius: 2)];
    final faces = [for (final f in (widget.plus['faces'] as List? ?? dayFaces)) '$f'];
    final reply = !_mine && _can('replies'), react = !_mine && (widget.saved ? x['can'] == true : _can('reactions'));
    final when = widget.saved ? '${_m['when'] ?? ''}' : ago(_m['ago']);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: HoldSuper(
              start: _hold,
              end: _go,
              more: react && faces.contains('🌟') ? () => _x['react'] == '🌟' ? starBurst(context) : _react('🌟') : null,
              child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _focus.hasFocus ? _focus.unfocus() : _step(d.globalPosition.dx < MediaQuery.of(context).size.width / 3 ? -1 : 1),
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop();
                if ((d.primaryVelocity ?? 0) < -300 && _mine && _can('viewers')) _viewers();
              },
              child: Stack(children: [
                Positioned.fill(
                  child: _m['type'] == 'video'
                      ? (_v == null ? const Center(child: CircularProgressIndicator(color: Colors.white)) : Center(child: AspectRatio(aspectRatio: _v!.value.aspectRatio, child: VideoPlayer(_v!))))
                      : !src.startsWith('http') ? const SizedBox()
                      : CachedNetworkImage(imageUrl: src, fit: BoxFit.contain, placeholder: (_, __) => const Center(child: CircularProgressIndicator(color: Colors.white)), errorWidget: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white))),
                ),
                Positioned(
                  left: 16, right: 16, top: 66, bottom: 14, // below the name; more than fits scrolls
                  child: Align(alignment: Alignment.bottomCenter, child: SingleChildScrollView(reverse: true, child: SizedBox(width: double.infinity, child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ..._stickers(x),
                    if (text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(text, textAlign: TextAlign.center, maxLines: 8, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, shadows: shade))),
                  ])))),
                ),
                // last, so a long text never covers the name and the buttons
                Positioned(
                  left: 10, right: 4, top: 8,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: AnimatedBuilder(animation: _bar, builder: (_, __) => LinearProgressIndicator(value: i < _i ? 1 : i == _i ? _bar.value : 0, minHeight: 2.5, color: Colors.white, backgroundColor: Colors.white30)))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      // the picture and the name open the profile
                      Expanded(child: Semantics(button: _uid > 0, label: _uid > 0 ? 'Open profile' : null, child: GestureDetector(key: const ValueKey('who'), behavior: HitTestBehavior.opaque, onTap: _uid > 0 ? () => _over(() => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => ProfilePage(id: _uid)))) : null, child: Row(children: [
                      Avatar('${s['avatar']}', 17),
                      const SizedBox(width: 8),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_mine && !widget.saved ? 'My Day' : s['name']}${when.isEmpty ? '' : '  ·  $when'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: shade)),
                        if (song.isNotEmpty) Text('♪ ${song['title']} · ${song['artist']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, shadows: shade)),
                      ])),
                      ])))),
                      if (song.isNotEmpty || _m['type'] == 'video') IconButton(tooltip: _quiet ? 'Sound on' : 'Sound off', icon: Icon(_quiet ? Icons.volume_off : Icons.volume_up, color: Colors.white), onPressed: _mute),
                      if (_mine && !widget.saved) IconButton(tooltip: 'More', icon: const Icon(Icons.more_vert, color: Colors.white), onPressed: _menu),
                      IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.of(context).maybePop()),
                    ]),
                    if (x['close'] == true) const Padding(padding: EdgeInsets.only(top: 6), child: Chip(visualDensity: VisualDensity.compact, avatar: Icon(Icons.star, size: 16, color: Color(0xFF1E8E3E)), label: Text('Close friends'))),
                  ]),
                ),
                if (_said.isNotEmpty) Center(child: Container(margin: const EdgeInsets.all(30), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(24)), child: Text(_said, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)))),
                if (_flying.isNotEmpty)
                  Positioned.fill(child: IgnorePointer(child: AnimatedBuilder(animation: _fly, builder: (_, __) => _fly.isAnimating ? Stack(children: [for (var k = 0; k < 6; k++) Align(alignment: Alignment(-.75 + k * .3, 1 - _fly.value * (1.1 + (k * 7 % 5) * .18)), child: Opacity(opacity: (1 - _fly.value).clamp(0, 1), child: Text(_flying, style: TextStyle(fontSize: 30 + (k % 3) * 8))))]) : const SizedBox()))),
              ]),
            )),
          ),
          if (widget.saved && widget.own)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: StarPop('d${_m['id']}', '${x['sent'] ?? ''}'.contains('🌟') ? 1 : 0, party: '${x['sent'] ?? ''}'.contains('🎆') ? 1 : 0, child: TextButton.icon(onPressed: _viewers, style: TextButton.styleFrom(foregroundColor: Colors.white), icon: const Icon(Icons.favorite_border), label: Text('Reactions${'${x['sent'] ?? ''}'.isEmpty ? '' : '  ${x['sent']}'}'))),
            ),
          if (_mine && _can('viewers'))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: StarPop('d${_m['id']}', '${_faces[_m['id']] ?? ''}'.contains('🌟') ? 1 : 0, party: '${_faces[_m['id']] ?? ''}'.contains('🎆') ? 1 : 0, child: TextButton.icon(onPressed: _viewers, style: TextButton.styleFrom(foregroundColor: Colors.white), icon: const Icon(Icons.visibility_outlined), label: Text(_seen[_m['id']] == null ? 'Viewers' : '${_seen[_m['id']]} viewer${_seen[_m['id']] == 1 ? '' : 's'}${'${_faces[_m['id']] ?? ''}'.isEmpty ? '' : '  ${_faces[_m['id']]}'}'))),
            ),
          if (reply && !_focus.hasFocus && _quick.isNotEmpty)
            SizedBox(
              key: const ValueKey('quick'),
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), children: [
                for (final t in _quick) Padding(padding: const EdgeInsets.only(right: 8), child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: () => _sendQuick(t), child: Text(t))),
              ]),
            ),
          if (react && !_focus.hasFocus)
            Padding(
              key: const ValueKey('faces'),
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(children: [
                for (final e in faces)
                  Expanded(child: IconButton(tooltip: 'React $e', style: IconButton.styleFrom(backgroundColor: x['react'] == e ? Colors.white24 : null), icon: FittedBox(child: Text(e, style: const TextStyle(fontSize: 28))), onPressed: () => _react(e))),
              ]),
            ),
          if (reply)
            Padding(
              key: const ValueKey('reply'), // stays the same field when the faces above it hide, or the typing stops
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _reply,
                    focusNode: _focus,
                    style: const TextStyle(color: Colors.white),
                    cursorColor: Colors.white,
                    maxLength: 500,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(counterText: '', isDense: true, hintText: 'Reply to ${'${s['name']}'.split(' ').first}…', hintStyle: const TextStyle(color: Colors.white70), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.white54)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.white))),
                    onSubmitted: (_) => _sendReply(),
                  ),
                ),
                IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.white), onPressed: () => _over(() => pickEmoji(context, _reply))),
                IconButton(tooltip: 'Send reply', icon: const Icon(Icons.send, color: Colors.white), onPressed: _sendReply),
              ]),
            ),
        ]),
      ),
    );
  }

  Future<void> _viewers() => _over(() => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => ViewersSheet(_m['id'] as int, poll: _map(_map(_x['st'])['poll']), reactions: widget.saved)));

  List<Widget> _stickers(Map x) {
    final st = _map(x['st']), poll = _map(st['poll']), q = _map(st['question']), link = _map(st['link']), who = _maps(st['mention']), mine = _mine || widget.saved;
    Widget box(List<Widget> l) => Container(constraints: const BoxConstraints(maxWidth: 320), margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Column(children: l));
    const ink = TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 16), note = TextStyle(color: Colors.black54, fontSize: 13);
    return [
      if (poll.isNotEmpty)
        box([
          Text('${poll['q']}', textAlign: TextAlign.center, style: ink),
          const SizedBox(height: 10),
          if (x['vote'] != null || mine)
            if (x['counts'] is List) PollBars('${poll['a']}', '${poll['b']}', x['counts'] as List, mine: x['vote'] as int?) else Text(mine ? 'See the results in Viewers' : 'Vote sent', style: note)
          else
            Row(children: [for (final (i, k) in ['a', 'b'].indexed) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: FilledButton(style: FilledButton.styleFrom(backgroundColor: AppConfig.brand, foregroundColor: Colors.white), onPressed: () => _vote(i), child: Text('${poll[k]}', maxLines: 1, overflow: TextOverflow.ellipsis))))]),
        ]),
      if (q.isNotEmpty)
        box([
          Text('${q['q']}', textAlign: TextAlign.center, style: ink),
          const SizedBox(height: 8),
          if (mine) const Text('Answers are in Viewers', style: note)
          else if (x['answered'] == true) const Text('Answer sent', style: note)
          else OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.black), onPressed: () => _answer('${q['q']}'), child: const Text('Type your answer…')),
        ]),
      if (who.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, children: [for (final m in who) ActionChip(label: Text('@${m['u']}'), onPressed: () { Navigator.of(context).pop(); Native.open('${AppConfig.site}/${m['u']}'); })])),
      if (link.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black), onPressed: () { Navigator.of(context).pop(); Native.open('${link['url']}'); }, icon: const Icon(Icons.link), label: Text('${link['label']}', maxLines: 1, overflow: TextOverflow.ellipsis))),
    ];
  }
}

class PollBars extends StatelessWidget {
  final String a, b;
  final List counts;
  final int? mine;
  const PollBars(this.a, this.b, this.counts, {super.key, this.mine});
  @override
  Widget build(BuildContext context) {
    final n = [for (var i = 0; i < 2; i++) i < counts.length ? int.tryParse('${counts[i]}') ?? 0 : 0], all = n[0] + n[1];
    return Column(children: [
      for (final (i, l) in [a, b].indexed)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFFE9EBEF)),
          child: Stack(children: [
            Positioned.fill(child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: all == 0 ? 0 : n[i] / all, child: ColoredBox(color: AppConfig.brand.withValues(alpha: .28)))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: Row(children: [
              Expanded(child: Text('$l${mine == i ? ' (you)' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700))),
              Text('${all == 0 ? 0 : (n[i] * 100 / all).round()}%', style: const TextStyle(color: Colors.black)),
            ])),
          ]),
        ),
    ]);
  }
}

/// Who saw one of my stories, their reactions, the poll and the answers. Only the owner gets this from the website.
class ViewersSheet extends StatefulWidget {
  final int id;
  final Map poll;
  final bool reactions; // of a highlight: only those who reacted
  const ViewersSheet(this.id, {super.key, this.poll = const {}, this.reactions = false});
  @override
  State<ViewersSheet> createState() => _ViewersSheetState();
}

class _ViewersSheetState extends State<ViewersSheet> {
  late Future<Json> _j = GkApi.storyRead('p_viewers', {'media_id': '${widget.id}'});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.of(context).size.height * .65,
        child: FutureBuilder<Json>(
          future: _j,
          builder: (context, a) {
            if (a.hasError) return Center(child: TextButton(onPressed: () => setState(() => _j = GkApi.storyRead('p_viewers', {'media_id': '${widget.id}'})), child: const Text('Tap to try again')));
            if (!a.hasData) return const Center(child: CircularProgressIndicator());
            final j = a.data!, people = [for (final p in _maps(j['people'])) if (!widget.reactions || '${p['react'] ?? ''}'.isNotEmpty) p], answers = _maps(j['answers']), poll = j['poll'];
            Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)));
            void go(Json p) { Navigator.of(context)..pop()..maybePop(); Native.open('${p['url']}'); }
            return ListView(children: [
              if (poll is List && widget.poll.isNotEmpty) ...[head('Poll: ${widget.poll['q']}'), Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: PollBars('${widget.poll['a']}', '${widget.poll['b']}', poll))],
              if (j['question'] != null) ...[head('Answers to "${j['question']}" (${answers.length})'), for (final p in answers) ListTile(title: Text('${p['text']}'), subtitle: Text('${p['name']} · ${p['ago']}'), onTap: () => go(p))],
              head('${people.length} ${widget.reactions ? 'reaction' : 'viewer'}${people.length == 1 ? '' : 's'}'),
              if (people.isEmpty) Padding(padding: EdgeInsets.all(16), child: Text(widget.reactions ? 'No reactions yet.' : 'No one has seen this yet.')),
              for (final p in people)
                ListTile(
                  leading: Avatar('${p['pic']}', 21),
                  title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${p['ago']}${p['replied'] == true ? ' · replied in Messages' : ''}'),
                    for (final t in (p['said'] as List? ?? []))
                      Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)), child: Text('$t', style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurface))),
                  ]),
                  trailing: '${p['react'] ?? ''}'.isEmpty ? null : StarPop('v${widget.id}${p['url']}', p['react'] == '🌟' ? 1 : 0, party: p['react'] == '🎆' ? 1 : 0, child: Text('${p['react']}', style: const TextStyle(fontSize: 28))),
                  onTap: () => go(p),
                ),
              const Padding(padding: EdgeInsets.all(16), child: Text('Only you can see this list.', textAlign: TextAlign.center)),
            ]);
          },
        ),
      );
}

/// Choose the song of a story. Tap the cover to listen first.
class MusicPage extends StatefulWidget {
  const MusicPage({super.key});
  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  List<Json> _l = [];
  bool _busy = true, _failed = false;
  String _q = '', _tab = 'trending', _on = '';
  Timer? _wait;
  VideoPlayerController? _c;
  int _run = 0;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _wait?.cancel(); _c?.dispose(); super.dispose(); }

  Future<void> _load() async {
    final run = ++_run;
    setState(() { _busy = true; _failed = false; });
    try {
      final j = await GkApi.storyRead('list', {'tab': _tab, 'query': _q});
      if (!mounted || run != _run) return;
      _l = _maps(j['tracks']);
    } catch (_) {
      if (!mounted || run != _run) return;
      _failed = true;
    }
    setState(() => _busy = false);
  }

  Future<void> _listen(Json t) async {
    final id = '${t['provider']}${t['id']}', old = _c;
    _c = null;
    old?.dispose();
    if (_on == id) return setState(() => _on = '');
    setState(() => _on = id);
    final c = videoOf('${t['source']}');
    try {
      await c.initialize();
      if (!mounted || _on != id) { c.dispose(); return; }
      _c = c;
      await c.play();
    } catch (_) { if (mounted && _on == id) { setState(() => _on = ''); Native.say(context, 'This song cannot be played.'); } }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Add music')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 6), child: TextField(decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search a song or artist', border: OutlineInputBorder()), onChanged: (v) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 450), () { _q = v.trim(); _load(); }); })),
          if (_q.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: SegmentedButton<String>(segments: const [ButtonSegment(value: 'trending', label: Text('Trending')), ButtonSegment(value: 'library', label: Text('Library'))], selected: {_tab}, onSelectionChanged: (v) { _tab = v.first; _load(); })),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: _failed ? Center(child: TextButton(onPressed: _load, child: const Text('Tap to try again')))
                : _l.isEmpty ? Center(child: Text(_busy ? '' : 'No songs found'))
                : ListView.builder(itemCount: _l.length, itemBuilder: (_, i) {
                    final t = _l[i], on = _on == '${t['provider']}${t['id']}';
                    return ListTile(
                      leading: GestureDetector(onTap: () => _listen(t), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 48, height: 48, child: Stack(fit: StackFit.expand, children: [Pic('${t['cover']}', height: 48, parts: 6), Container(color: Colors.black38, child: Icon(on ? Icons.pause : Icons.play_arrow, color: Colors.white))])))),
                      title: Text('${t['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${t['artist']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: FilledButton.tonal(onPressed: () => Navigator.of(context).pop(t), child: const Text('Use')),
                      onTap: () => _listen(t),
                    );
                  }),
          ),
        ]),
      );
}

/// The close friends list. They are not told when they are added or removed.
class CloseFriendsPage extends StatefulWidget {
  const CloseFriendsPage({super.key});
  @override
  State<CloseFriendsPage> createState() => _CloseFriendsPageState();
}

class _CloseFriendsPageState extends State<CloseFriendsPage> {
  List<Json> _on = [], _all = [];
  bool _busy = true, _failed = false;
  Timer? _wait;
  int _run = 0;
  @override
  void initState() { super.initState(); _load(''); }
  @override
  void dispose() { _wait?.cancel(); super.dispose(); }

  Future<void> _load(String q) async {
    final run = ++_run;
    setState(() { _busy = true; _failed = false; });
    try {
      final j = await GkApi.storyRead('p_cf_list', {'q': q});
      if (!mounted || run != _run) return;
      _on = _maps(j['list']);
      final have = {for (final p in _on) p['id']};
      _all = _maps(j['friends']).where((p) => !have.contains(p['id'])).toList();
    } catch (_) {
      if (!mounted || run != _run) return;
      _failed = true;
    }
    setState(() => _busy = false);
  }

  Future<void> _set(Json p, bool on) async {
    setState(() => p['on'] = on);
    try {
      await GkApi.story('p_cf_set', {'friend_id': '${p['id']}', 'on': on ? '1' : ''});
    } catch (e) {
      if (mounted) { setState(() => p['on'] = !on); Native.say(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Close friends')),
        body: Column(children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text('Only people on this list see what you share with Close friends. They are not told when you add or remove them.')),
          Padding(padding: const EdgeInsets.all(14), child: TextField(decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search your friends', border: OutlineInputBorder()), onChanged: (v) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 350), () => _load(v.trim())); })),
          if (_busy) const LinearProgressIndicator(),
          Expanded(child: _failed ? Center(child: TextButton(onPressed: () => _load(''), child: const Text('Tap to try again'))) : ListView(children: [
            if (!_busy && _on.isEmpty && _all.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('No friends found', textAlign: TextAlign.center)),
            for (final p in [..._on, ..._all]) SwitchListTile(value: p['on'] == true, secondary: Avatar('${p['pic']}', 20), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), onChanged: (v) => _set(p, v)),
          ])),
        ]),
      );
}

String dayTime(DateTime d) => '${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.day}, ${d.hour % 12 == 0 ? 12 : d.hour % 12}:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';

Future<DateTime?> pickTime(BuildContext context, {required int days, DateTime? now}) async {
  final from = DateTime.now().add(const Duration(minutes: 10)), start = now ?? from;
  final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(from.year, from.month, from.day), lastDate: from.add(Duration(days: days)));
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
  if (t == null || !context.mounted) return null;
  final at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
  if (at.isBefore(DateTime.now().add(const Duration(minutes: 5)))) { Native.say(context, 'Choose a time at least 10 minutes from now.'); return null; }
  return at;
}

class ScheduledDayPage extends StatefulWidget {
  const ScheduledDayPage({super.key});
  @override
  State<ScheduledDayPage> createState() => _ScheduledDayPageState();
}

class _ScheduledDayPageState extends State<ScheduledDayPage> {
  late Future<Json> _j = GkApi.storyRead('p_scheduled');
  Future<void> _cancel(Json x) async {
    if (!await sure(context, 'Delete this scheduled story?', 'Delete')) return;
    try { await GkApi.story('p_sched_cancel', {'media_id': '${x['id']}'}); if (mounted) setState(() => _j = GkApi.storyRead('p_scheduled')); } catch (e) { if (mounted) Native.say(context, e); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scheduled')),
        body: FutureBuilder<Json>(future: _j, builder: (_, a) {
          if (a.hasError) return Center(child: TextButton(onPressed: () => setState(() => _j = GkApi.storyRead('p_scheduled')), child: const Text('Tap to try again')));
          if (!a.hasData) return const Center(child: CircularProgressIndicator());
          final l = _maps(a.data!['items']);
          if (l.isEmpty) return const Center(child: Text('Nothing scheduled'));
          return ListView(children: [for (final x in l) ListTile(
            leading: SizedBox(width: 44, height: 56, child: x['photo'] == true ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Pic('${x['src']}', height: 56, parts: 6)) : const Icon(Icons.videocam_outlined)),
            title: Text(dayTime(DateTime.fromMillisecondsSinceEpoch((x['at'] as int? ?? 0) * 1000))),
            subtitle: Text([if (x['close'] == true) 'Close friends', if ('${x['text']}'.isNotEmpty) '${x['text']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () => _cancel(x)),
          )]);
        }),
      );
}

const _papers = [[Color(0xFFE02424), Color(0xFF7A1FA2)], [Color(0xFF1565C0), Color(0xFF00ACC1)], [Color(0xFF2E7D32), Color(0xFF9CCC65)], [Color(0xFFEF6C00), Color(0xFFD81B60)], [Color(0xFF212121), Color(0xFF546E7A)], [Color(0xFF6A1B9A), Color(0xFFEC407A)]];

/// 1 hour, 6 hours, 24 hours, 7 days.
String stayWord(int h) => h == 1 ? '1 hour' : h < 48 ? '$h hours' : '${h ~/ 24} days';

/// Make a My Day: photos, a video or words on a colour, with music, stickers, who sees it and when.
class StoryCompose extends StatefulWidget {
  const StoryCompose({super.key});
  @override
  State<StoryCompose> createState() => _StoryComposeState();
}

class _StoryComposeState extends State<StoryCompose> {
  final _text = TextEditingController();
  final _paper = GlobalKey();
  List<String> _photos = [];
  String? _video;
  bool _words = false, _busy = false, _close = false;
  int _colour = 0, _hours = 24;
  double _done = 0;
  Json? _song;
  DateTime? _at;
  final _st = <String, Map<String, String>>{};
  Map _day = _map(Setup.now['day']);

  @override
  void initState() {
    super.initState();
    Setup.load().then((s) { if (mounted) setState(() => _day = _map(s['day'])); }).catchError((_) {});
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// How long it may stay up, as the site allows; empty = always 24 hours.
  List<int> get _stays => [for (final h in (_day['hours'] as List? ?? [])) if (h is int) h];

  bool _can(String k) => _map(_day['can'])[k] == true;

  Future<void> _pick(String what) async {
    if (what == 'words') return setState(() { _words = true; _photos = []; _video = null; });
    if (what == 'video') {
      final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (x != null && mounted) setState(() { _video = x.path; _photos = []; _words = false; });
      return;
    }
    final l = what == 'camera' ? [await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1920, maxHeight: 1920, imageQuality: 88)] : await ImagePicker().pickMultiImage(maxWidth: 1920, maxHeight: 1920, imageQuality: 88);
    if (mounted) setState(() { final p = [for (final x in l) if (x != null) x.path].take(10).toList(); if (p.isEmpty) return; _photos = p; _video = null; _words = false; });
  }

  static const _fields = {
    'poll': [['q', 'Ask a question', '80'], ['a', 'First answer (Yes)', '25'], ['b', 'Second answer (No)', '25']],
    'question': [['q', 'Ask me anything', '80']],
    'mention': [['m', '@username, @username (up to 3)', '120']],
    'link': [['url', 'https://…', '300'], ['label', 'Button text (optional)', '30']],
  };
  static const _names = {'poll': 'Poll', 'question': 'Question', 'mention': 'Mention', 'link': 'Link'};
  static const _icons = {'poll': Icons.poll_outlined, 'question': Icons.help_outline, 'mention': Icons.alternate_email, 'link': Icons.link};

  Future<void> _sticker(String k) async {
    final f = _fields[k]!, c = [for (final x in f) TextEditingController(text: _st[k]?[x[0]] ?? '')];
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(_names[k]!),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, x) in f.indexed) TextField(controller: c[i], autofocus: i == 0, maxLength: int.parse(x[2]), keyboardType: x[0] == 'url' ? TextInputType.url : null, decoration: InputDecoration(labelText: x[1], counterText: '')),
          if (k == 'question') const Padding(padding: EdgeInsets.only(top: 12), child: Text('Only you see the answers.')),
          if (k == 'mention') const Padding(padding: EdgeInsets.only(top: 12), child: Text('They get a notification when your story goes up.')),
        ])),
        actions: [if (_st.containsKey(k)) TextButton(onPressed: () => Navigator.pop(d, 'remove'), child: const Text('Remove')), TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, 'ok'), child: const Text('Add'))],
      ),
    );
    if (!mounted || r == null) return;
    final v = {for (final (i, x) in f.indexed) x[0]: c[i].text.trim()};
    setState(() { if (r == 'remove' || v[f.first[0]]!.isEmpty) { _st.remove(k); } else { _st[k] = v; } });
  }

  Map<String, dynamic>? _options() {
    final s = <String, dynamic>{
      for (final e in _st.entries) e.key: switch (e.key) {
        'poll' => {'q': e.value['q'], 'a': e.value['a']!.isEmpty ? 'Yes' : e.value['a'], 'b': e.value['b']!.isEmpty ? 'No' : e.value['b']},
        'mention' => e.value['m']!.split(RegExp(r'[\s,]+')).where((x) => x.isNotEmpty).take(3).toList(),
        _ => e.value,
      },
    };
    if (!_close && _at == null && s.isEmpty && _hours == 24) return null;
    return {'audience': _close ? 'close' : 'all', 'publish_ts': _at == null ? 0 : _at!.millisecondsSinceEpoch ~/ 1000, 'hours': _hours, 'stickers': s};
  }

  Future<String> _drawWords() async {
    if (GkApi.sample != null) return 'words.png';
    final o = _paper.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final i = await o.toImage(pixelRatio: 1080 / o.size.width);
    final b = await i.toByteData(format: ui.ImageByteFormat.png);
    final f = File('${Directory.systemTemp.path}/myday${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(b!.buffer.asUint8List());
    return f.path;
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();
    if (_words) await Future.delayed(const Duration(milliseconds: 250)); // the cursor is not part of the picture
    if (!mounted) return;
    setState(() { _busy = true; _done = 0; });
    try {
      final photos = <String, dynamic>{}, videos = <String, dynamic>{};
      final l = _words ? [await _drawWords()] : _photos;
      for (final (i, p) in l.indexed) { photos['$i'] = {'source': await GkApi.upload(p, p.split('/').last, handle: 'publisher-mini', onProgress: (d) { if (mounted) setState(() => _done = (i + d) / l.length); }), 'blur': '0'}; }
      if (_video != null) videos['0'] = await GkApi.upload(_video!, _video!.split('/').last, type: 'video', handle: 'publisher-mini', onProgress: (d) { if (mounted) setState(() => _done = d); });
      final o = _options();
      await GkApi.post('/includes/ajax/posts/story.php', {
        'do': 'publish', 'is_ads': 'false', 'message': _words ? '' : _text.text.trim(),
        if (photos.isNotEmpty) 'photos': jsonEncode(photos), if (videos.isNotEmpty) 'videos': jsonEncode(videos),
        if (o != null) 'gostory_opts': jsonEncode(o),
        if (_song != null) 'gostory_music': jsonEncode({'provider': _song!['provider'], 'id': '${_song!['id']}'}),
      });
      if (!mounted) return;
      Native.say(context, _at == null ? 'Added to My Day' : 'Scheduled for ${dayTime(_at!)}');
      Navigator.of(context).pop(true);
      return;
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Add to My Day'), actions: [
        Padding(padding: const EdgeInsets.only(right: 10), child: ListenableBuilder(listenable: _text, builder: (_, __) {
          final has = _photos.isNotEmpty || _video != null || (_words && _text.text.trim().isNotEmpty);
          return FilledButton(onPressed: !has || _busy ? null : _publish, child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)) : Text(_at == null ? 'Share' : 'Schedule'));
        })),
      ]),
      body: Column(children: [
        if (_busy) LinearProgressIndicator(value: _done > 0 && _done < 1 ? _done : null),
        Expanded(child: AbsorbPointer(
          absorbing: _busy,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (_photos.isNotEmpty) SizedBox(height: 300, child: ListView(scrollDirection: Axis.horizontal, children: [for (final p in _photos) Padding(padding: const EdgeInsets.only(right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(16), child: localPic(p, height: 300, width: 190)))])),
            if (_video != null) const SizedBox(height: 120, child: Card(child: Center(child: Text('Video ready. Up to the first minute is shown.')))),
            if (_words) ...[
              Center(child: ClipRRect(borderRadius: BorderRadius.circular(18), child: RepaintBoundary(key: _paper, child: Container(
                width: 248, height: 440, alignment: Alignment.center, padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _papers[_colour])),
                child: TextField(controller: _text, autofocus: true, maxLines: null, maxLength: 220, textAlign: TextAlign.center, cursorColor: Colors.white, textCapitalization: TextCapitalization.sentences, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w700, height: 1.3), decoration: InputDecoration(border: InputBorder.none, counterText: '', hintText: _busy ? null : 'Type something', hintStyle: const TextStyle(color: Colors.white70))),
              )))),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, spacing: 10, children: [for (final (i, p) in _papers.indexed) InkWell(onTap: () => setState(() => _colour = i), customBorder: const CircleBorder(), child: Semantics(label: 'Colour ${i + 1}', child: Container(width: 38, height: 38, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: p), border: Border.all(width: 3, color: i == _colour ? c.onSurface : Colors.transparent)))))]),
              const SizedBox(height: 6),
            ],
            Row(children: [
              for (final (k, i, l) in const [('photos', Icons.photo_library_outlined, 'Photos'), ('camera', Icons.photo_camera_outlined, 'Camera'), ('video', Icons.videocam_outlined, 'Video'), ('words', Icons.text_fields, 'Text')])
                Expanded(child: Padding(padding: const EdgeInsets.all(3), child: OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)), onPressed: () => _pick(k), child: Column(children: [Icon(i), Text(l, maxLines: 1, overflow: TextOverflow.ellipsis)])))),
            ]),
            if (!_words) ...[
              const SizedBox(height: 10),
              TextField(controller: _text, minLines: 2, maxLines: 5, maxLength: 500, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(border: const OutlineInputBorder(), hintText: 'Say something (optional)', suffixIcon: IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined), onPressed: () => pickEmoji(context, _text)))),
            ],
            if (_day['song'] == true)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.music_note),
                title: Text(_song == null ? 'Add music' : '${_song!['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: _song == null ? null : Text('${_song!['artist']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: _song == null ? const Icon(Icons.chevron_right) : IconButton(tooltip: 'Remove music', icon: const Icon(Icons.close), onPressed: () => setState(() => _song = null)),
                onTap: () async { final t = await Native.push<Json>(const MusicPage()); if (t != null && mounted) setState(() => _song = t); },
              ),
            if (_names.keys.any(_can)) ...[
              const Padding(padding: EdgeInsets.only(top: 6, bottom: 4), child: Text('Stickers', style: TextStyle(fontWeight: FontWeight.w700))),
              Wrap(spacing: 8, children: [for (final k in _names.keys) if (_can(k)) FilterChip(selected: _st.containsKey(k), avatar: Icon(_icons[k], size: 18), label: Text(_names[k]!), onSelected: (_) => _sticker(k))]),
            ],
            if (_can('close')) ...[
              const Padding(padding: EdgeInsets.only(top: 14, bottom: 6), child: Text('Who can see this', style: TextStyle(fontWeight: FontWeight.w700))),
              SegmentedButton<bool>(segments: const [ButtonSegment(value: false, icon: Icon(Icons.public), label: Text('Everyone')), ButtonSegment(value: true, icon: Icon(Icons.star), label: Text('Close friends'))], selected: {_close}, onSelectionChanged: (v) => setState(() => _close = v.first)),
              if (_close) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => Native.push(const CloseFriendsPage()), child: const Text('Edit my close friends'))),
            ],
            if (_stays.length > 1) ...[
              const Padding(padding: EdgeInsets.only(top: 14, bottom: 6), child: Text('How long it stays up', style: TextStyle(fontWeight: FontWeight.w700))),
              Wrap(spacing: 8, children: [for (final h in _stays) ChoiceChip(selected: h == _hours, label: Text(stayWord(h)), onSelected: (_) => setState(() => _hours = h))]),
            ],
            if (_can('schedule')) ...[
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(_at == null ? 'Post it later' : dayTime(_at!)),
                trailing: _at == null ? const Icon(Icons.chevron_right) : IconButton(tooltip: 'Post it now instead', icon: const Icon(Icons.close), onPressed: () => setState(() => _at = null)),
                onTap: () async { final t = await pickTime(context, days: _day['days'] as int? ?? 7, now: _at); if (t != null && mounted) setState(() => _at = t); },
              ),
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => Native.push(const ScheduledDayPage()), child: const Text('My scheduled stories'))),
            ],
          ]),
        )),
      ]),
    );
  }
}

/// Highlights: My Days kept on the profile.
class Highlights extends StatefulWidget {
  final int user;
  final String name, avatar;
  final bool mine, title;
  const Highlights(this.user, {super.key, required this.name, required this.avatar, required this.mine, this.title = false});
  @override
  State<Highlights> createState() => _HighlightsState();
}

class _HighlightsState extends State<Highlights> {
  List<Json> _l = [];
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try { final j = await GkApi.storyRead('hl_list', {'user_id': '${widget.user}'}); if (mounted) setState(() => _l = _maps(j['highlights'])); } catch (_) {/* off, or no signal: the profile shows without them */}
  }

  Future<void> _open(Json h) async {
    try {
      final j = await GkApi.storyRead('hl_items', {'id': '${h['id']}'}), x = _map(j['highlight']);
      final items = _maps(x['items']);
      if (!mounted) return;
      if (items.isEmpty) return Native.say(context, 'There is nothing to show here.');
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => StoryPage([
        {'uid': widget.user, 'name': '${h['title']}', 'avatar': widget.avatar, 'items': [for (final m in items) {'id': m['media_id'], 'type': m['type'], 'src': m['src'], 'text': m['text'], 'secs': 5, 'when': '${m['time']}'.split(' ').first}],
          'extra': {for (final m in items) '${m['media_id']}': {'can': j['can'] == true, 'react': m['react'], 'sent': (m['sent'] as List? ?? []).join(), if (m['music'] is Map) 'song': {'title': (m['music'] as Map)['title'], 'artist': (m['music'] as Map)['artist'], 'src': (m['music'] as Map)['source'], 'at': 0}}}},
      ], 0, saved: true, highlight: h['id'] as int? ?? 0, own: j['owner'] == true, plus: {if (j['faces'] is List) 'faces': j['faces']})));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<void> _new() async {
    final ids = await Native.push<List<int>>(const ArchivePage());
    if (ids != null && ids.isNotEmpty && mounted) { await _create(context, ids); _load(); }
  }

  Future<void> _edit(Json h) async {
    final pick = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Rename'), onTap: () => Navigator.pop(c, 'name')),
      ListTile(leading: const Icon(Icons.add_photo_alternate_outlined), title: const Text('Add stories'), onTap: () => Navigator.pop(c, 'add')),
      ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete highlight'), onTap: () => Navigator.pop(c, 'delete')),
    ])));
    if (!mounted || pick == null) return;
    try {
      if (pick == 'name') {
        final t = await askText(context, 'Name of the highlight', text: '${h['title']}', lines: 1, max: 40);
        if (t == null || t.isEmpty) return;
        await GkApi.story('hl_update', {'id': '${h['id']}', 'title': t});
      } else if (pick == 'add') {
        final ids = await Native.push<List<int>>(const ArchivePage());
        if (ids == null || ids.isEmpty) return;
        await GkApi.story('hl_add', {'id': '${h['id']}', 'media_ids': ids.join(',')});
      } else {
        if (!await sure(context, 'Delete "${h['title']}"?', 'Delete')) return;
        await GkApi.story('hl_delete', {'id': '${h['id']}'});
      }
      await _load();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_l.isEmpty && !widget.mine) return const SizedBox();
    final c = Theme.of(context).colorScheme;
    Widget one(Widget pic, String t, VoidCallback f, [VoidCallback? hold]) => GestureDetector(onTap: f, onLongPress: hold, child: SizedBox(width: 78, child: Column(children: [Container(padding: const EdgeInsets.all(2.5), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.outlineVariant, width: 2)), child: ClipOval(child: SizedBox(width: 56, height: 56, child: pic))), const SizedBox(height: 4), Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))])));
    final row = SizedBox(
      height: 98,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
        if (widget.mine) one(Icon(Icons.add, color: c.primary), 'New', _new),
        for (final h in _l) one(Pic('${h['cover']}', height: 56, parts: 6), '${h['title']}', () => _open(h), widget.mine ? () => _edit(h) : null),
      ]),
    );
    if (!widget.title) return row;
    // on a profile: tall cards
    Widget tall(Widget pic, String t, VoidCallback f, [VoidCallback? hold]) => Padding(padding: const EdgeInsets.only(right: 8), child: GestureDetector(onTap: f, onLongPress: hold, child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 118, child: Stack(fit: StackFit.expand, children: [
          pic,
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
          Positioned(left: 9, right: 9, bottom: 9, child: Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
        ])))));
    return Container(
      width: double.infinity, color: c.surface, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text('Highlights', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        SizedBox(height: 186, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(left: 16, right: 8), children: [
          if (widget.mine) tall(ColoredBox(color: Look.blue.withValues(alpha: .85), child: const Center(child: Icon(Icons.add_circle_outline, size: 40, color: Colors.white))), 'New', _new),
          for (final h in _l) tall(Pic('${h['cover']}', height: 186, parts: 3), '${h['title']}', () => _open(h), widget.mine ? () => _edit(h) : null),
        ])),
      ]),
    );
  }
}

/// Everything about My Day in one place: what is up now, new ones, highlights, planned, close friends and old ones.
class MyDayPage extends StatefulWidget {
  final Paged home;
  const MyDayPage(this.home, {super.key});
  @override
  State<MyDayPage> createState() => _MyDayPageState();
}

class _MyDayPageState extends State<MyDayPage> {
  int _round = 0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.home, builder: (context, _) {
        final c = Theme.of(context).colorScheme, f = widget.home.first, me = _map(f['me']), uid = f['uid'] as int? ?? 0, all = _maps(f['stories']).where((s) => _maps(s['items']).isNotEmpty).toList();
        final at = all.indexWhere((s) => s['mine'] == true), now = at < 0 ? 0 : _maps(all[at]['items']).length;
        Widget box(List<Widget> l) => Container(decoration: Look.card(context), clipBehavior: Clip.antiAlias, margin: const EdgeInsets.fromLTRB(10, 10, 10, 2), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)));
        Future<void> add() async { if (await Native.push<bool>(const StoryCompose()) == true) await widget.home.refresh(); }
        return Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: const Text('My Day')),
          body: RefreshIndicator(
            onRefresh: () async { await widget.home.refresh(); if (mounted) setState(() => _round++); },
            child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              box([
                Padding(padding: const EdgeInsets.all(16), child: Row(children: [
                  Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 3, color: now > 0 ? c.primary : c.outlineVariant)), child: Avatar('${me['avatar'] ?? ''}', 32)),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(now > 0 ? '$now stor${now == 1 ? 'y' : 'ies'} up now' : 'Nothing up right now', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)), Text('You choose how long a story stays, from 1 hour to 7 days. A highlight stays on your profile.', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))])),
                ])),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: Row(children: [
                  Expanded(child: FilledButton.icon(onPressed: add, icon: const Icon(Icons.add), label: const Text('Add story'))),
                  if (now > 0) ...[const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: () async { final r = await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => StoryPage(all, at, plus: _map(f['story'])))); if (r == true) widget.home.refresh(); }, icon: const Icon(Icons.play_arrow), label: const Text('See mine')))],
                ])),
              ]),
              if (uid > 0) box([
                const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 2), child: Text('Highlights', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text('Tap New to choose stories to keep. Press and hold one to rename, add or delete.', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))),
                Highlights(uid, key: ValueKey('hm$_round'), name: '${me['name'] ?? ''}', avatar: '${me['avatar'] ?? ''}', mine: true),
              ]),
              box([
                ListTile(leading: const Icon(Icons.schedule), title: const Text('Planned stories'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(const ScheduledDayPage())),
                ListTile(leading: const Icon(Icons.star_border), title: const Text('Close friends'), subtitle: const Text('Choose who sees your close friends stories'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(const CloseFriendsPage())),
                ListTile(leading: const Icon(Icons.history), title: const Text('All my old stories'), subtitle: const Text('Pick some to make a highlight'), trailing: const Icon(Icons.chevron_right), onTap: () async {
                  final ids = await Native.push<List<int>>(const ArchivePage());
                  if (ids != null && ids.isNotEmpty && context.mounted) { await addToHighlight(context, ids); if (mounted) setState(() => _round++); }
                }),
              ]),
            ]),
          ),
        );
      });
}

Future<void> _create(BuildContext context, List<int> ids) async {
  final t = await askText(context, 'Name of the highlight', lines: 1, max: 40, hint: 'Travel, Family, Shop…', button: 'Create');
  if (t == null || !context.mounted) return;
  try { await GkApi.story('hl_create', {'title': t, 'media_ids': ids.join(',')}); if (context.mounted) Native.say(context, 'Highlight added to your profile'); } catch (e) { if (context.mounted) Native.say(context, e); }
}

Future<void> addToHighlight(BuildContext context, List<int> ids) async {
  List<Json> l;
  try { l = _maps((await GkApi.storyRead('hl_archive'))['highlights']); } catch (e) { if (context.mounted) Native.say(context, e); return; }
  if (!context.mounted) return;
  final pick = l.isEmpty ? 0 : await showModalBottomSheet<int>(context: context, showDragHandle: true, builder: (c) => SafeArea(child: ListView(shrinkWrap: true, children: [
    ListTile(leading: const Icon(Icons.add), title: const Text('New highlight'), onTap: () => Navigator.pop(c, 0)),
    for (final h in l) ListTile(leading: const Icon(Icons.star_border), title: Text('${h['title']}'), subtitle: Text('${h['count']}'), onTap: () => Navigator.pop(c, h['id'] as int)),
  ])));
  if (pick == null || !context.mounted) return;
  if (pick == 0) return _create(context, ids);
  try { await GkApi.story('hl_add', {'id': '$pick', 'media_ids': ids.join(',')}); if (context.mounted) Native.say(context, 'Added'); } catch (e) { if (context.mounted) Native.say(context, e); }
}

/// Everything I ever shared on My Day, to choose from.
class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key});
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  final _l = <Json>[], _on = <int>[];
  bool _busy = false, _more = true, _failed = false;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (_busy) return;
    setState(() { _busy = true; _failed = false; });
    try { final n = _maps((await GkApi.storyRead('hl_archive', {'offset': '${_l.length}'}))['items']); _l.addAll(n); _more = n.length >= 60; } catch (_) { _failed = true; }
    if (mounted) setState(() => _busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose stories'), actions: [Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton(onPressed: _on.isEmpty ? null : () => Navigator.of(context).pop([..._on]), child: Text('Next${_on.isEmpty ? '' : ' (${_on.length})'}')))]),
        body: _l.isEmpty
            ? Center(child: _busy ? const CircularProgressIndicator() : _failed ? TextButton(onPressed: _load, child: const Text('Tap to try again')) : const Text('You have not shared a My Day yet.'))
            : ListView(padding: const EdgeInsets.all(6), children: [
                GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 4, crossAxisSpacing: 4, childAspectRatio: .66, children: [
                  for (final x in _l)
                    GestureDetector(
                      onTap: () => setState(() { final id = x['media_id'] as int; _on.contains(id) ? _on.remove(id) : _on.add(id); }),
                      child: Stack(fit: StackFit.expand, children: [
                        if ('${x['preview']}'.isEmpty) const ColoredBox(color: Colors.black87, child: Icon(Icons.videocam, color: Colors.white)) else Pic('${x['preview']}', height: 200, parts: 3),
                        if (_on.contains(x['media_id'])) Container(color: Colors.black38, alignment: Alignment.center, child: const Icon(Icons.check_circle, color: Colors.white, size: 34)),
                      ]),
                    ),
                ]),
                if (_more) TextButton(onPressed: _load, child: Text(_busy ? 'Loading…' : 'Show older')),
              ]),
      );
}
