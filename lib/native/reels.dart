import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'ahead.dart';
import 'api.dart';
import 'post.dart';
import 'video.dart';
import 'widgets.dart';
import 'stars.dart';

/// Reels, swiped up and down. The next one is loaded while the current one plays, so it starts at once.
class ReelsScreen extends StatefulWidget {
  final Paged data;
  const ReelsScreen(this.data, {super.key});
  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> with WidgetsBindingObserver {
  final _page = PageController();
  final _v = <Json, VideoPlayerController>{};
  final _bad = <Json>{};
  int _at = 0;
  bool _held = false;
  Timer? _seen;

  List<Json> get _l => widget.data.items;
  bool get _front => Native.front.value == 1 && (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.data.addListener(_sync);
    Native.front.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.data.removeListener(_sync);
    Native.front.removeListener(_sync);
    _seen?.cancel();
    for (final v in _v.values) { v.dispose(); }
    _page.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) => _sync();

  static String _src(Json x) => '${(x['video'] as Map?)?['src'] ?? ''}';

  /// Keeps players only for the reel on screen and the ones beside it, and plays only the one being watched.
  void _sync() {
    if (!mounted) return;
    if (_at >= _l.length && _l.isNotEmpty) _at = _l.length - 1;
    final keep = <Json>{for (var i = _at - 1; i <= _at + (Native.front.value == 1 ? 2 : 0); i++) if (i >= 0 && i < _l.length && _src(_l[i]).isNotEmpty) _l[i]};
    for (final x in _v.keys.where((x) => !keep.contains(x)).toList()) { _v.remove(x)!.dispose(); }
    for (final x in keep) {
      if (_v.containsKey(x) || _bad.contains(x)) continue;
      final v = _v[x] = videoOf(_src(x));
      v.setLooping(true);
      v.initialize().then((_) { if (mounted && _v[x] == v) { _play(); setState(() {}); } }).catchError((_) { _bad.add(x); if (mounted) setState(() {}); });
    }
    Ahead.after(_l, _at - 1);
    _play();
    setState(() {});
  }

  void _play() {
    final now = _at < _l.length ? _l[_at] : null;
    for (final e in _v.entries) {
      if (e.key == now && _front && !_held) {
        if (e.value.value.isInitialized && !e.value.value.isPlaying) e.value.play();
      } else if (e.value.value.isPlaying) {
        e.value.pause();
      }
    }
    if (now != null && _front && now['counted'] != true) {
      _seen?.cancel();
      _seen = Timer(const Duration(seconds: 1), () {
        if (!_front || _at >= _l.length || _l[_at] != now) return;
        now['counted'] = true;
        now['type'] == 'ad' ? GkApi.adSeen(now) : GkApi.videoSeen(Map<String, dynamic>.from(now['video'] as Map));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    if (_l.isEmpty) {
      return ColoredBox(
        color: Colors.black,
        child: Center(child: d.busy || !d.loaded && !d.failed ? const CircularProgressIndicator(color: Colors.white) : TextButton(onPressed: d.refresh, child: Text(d.failed ? 'No connection. Tap to try again' : 'No reels yet. Tap to refresh', style: const TextStyle(color: Colors.white)))),
      );
    }
    return ColoredBox(
      color: Colors.black,
      child: RefreshIndicator(
        onRefresh: () async { await d.refresh(); if (_page.hasClients) _page.jumpToPage(0); },
        child: PageView.builder(
          controller: _page,
          scrollDirection: Axis.vertical,
          itemCount: _l.length,
          onPageChanged: (i) { _at = i; _held = false; _sync(); if (i > _l.length - 4) d.loadMore(); },
          itemBuilder: (_, i) => _reel(_l[i]),
        ),
      ),
    );
  }

  Widget _reel(Json x) {
    final v = _v[x], ad = x['type'] == 'ad', thumb = '${(x['video'] as Map?)?['thumb'] ?? ''}';
    const shade = [Shadow(blurRadius: 8, color: Colors.black)];
    void tapAd() { GkApi.adTap(x); Native.open('${x['url']}'); }
    void changed() { if (mounted) setState(() {}); }
    void faces() => pickReaction(context, (r) { if (x['mine'] != r) doReact(context, x, r, changed); });
    return HoldSuper(less: ad ? null : faces, more: ad ? null : () => superlike(context, x, changed), child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () { if (ad && _src(x).isEmpty) return tapAd(); setState(() => _held = !_held); _play(); },
      child: Stack(fit: StackFit.expand, children: [
        if (thumb.isNotEmpty && (v == null || !v.value.isInitialized)) Pic(thumb, fit: BoxFit.contain, height: double.infinity),
        if (v != null && v.value.isInitialized) Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))),
        if (_bad.contains(x)) const Center(child: Text('This video cannot be played.', style: TextStyle(color: Colors.white))),
        if (v != null && !v.value.isInitialized && !_bad.contains(x)) const Center(child: CircularProgressIndicator(color: Colors.white54)),
        if (_held && x == _l[_at]) const Center(child: Icon(Icons.play_arrow, color: Colors.white70, size: 84)),
        const Positioned(left: 0, right: 0, bottom: 0, height: 220, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))))),
        Positioned(
          left: 14, right: ad ? 14 : 78, bottom: 16,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: ad ? tapAd : () => openPerson(x),
              child: Row(children: [
                Avatar('${x['avatar']}', 18),
                const SizedBox(width: 9),
                Flexible(child: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, shadows: shade))),
                Text(ad ? '  ·  Sponsored' : '  ·  ${ago(x['ago'])}', style: const TextStyle(color: Colors.white70, shadows: shade)),
              ]),
            ),
            if (ad && '${x['title']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${x['title']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: shade))),
            if ('${x['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${x['text']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, height: 1.35, shadows: shade))),
            if (ad) Padding(padding: const EdgeInsets.only(top: 10), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: tapAd, child: Text('${x['cta']}')))),
          ]),
        ),
        if (!ad)
          Positioned(
            right: 8, bottom: 20,
            child: Column(children: [
              StarPop('p${x['id']}', x['stars'] as int? ?? 0, party: x['party'] as int? ?? 0, child: _side('${x['mine']}'.isEmpty ? const Icon(Icons.favorite_border, color: Colors.white, size: 32) : Text(reactions[x['mine']] ?? '❤️', style: const TextStyle(fontSize: 28)), count(x['likes'] as int? ?? 0), 'Like',
                  () => doReact(context, x, '${x['mine']}'.isEmpty ? 'love' : '${x['mine']}', () { if (mounted) setState(() {}); }),
                  )),
              if (x['comments_off'] != true) _side(const Icon(Icons.mode_comment_outlined, color: Colors.white, size: 30), count(x['comments'] as int? ?? 0), 'Comments', () => Native.push(PostPage(id: x['id'] as int, post: x))),
              _side(const Icon(Icons.reply, textDirection: TextDirection.rtl, color: Colors.white, size: 32), count(x['shares'] as int? ?? 0), 'Share', () => sharePost(context, x, () { if (mounted) setState(() {}); })),
            ]),
          ),
      ]),
    ));
  }

  Widget _side(Widget icon, String n, String label, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(children: [Tooltip(message: label, triggerMode: TooltipTriggerMode.manual, child: IconButton(onPressed: f, icon: icon)), Text(n, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 6)]))]),
      );
}
