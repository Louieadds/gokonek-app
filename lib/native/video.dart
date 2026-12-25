import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'api.dart';
import 'widgets.dart';

VideoPlayerController videoOf(String url) => VideoPlayerController.networkUrl(Uri.parse(url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false));

class VideoThumb extends StatelessWidget {
  final Map video;
  final VoidCallback onTap;
  const VideoThumb(this.video, {super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Stack(alignment: Alignment.center, children: [
          if ('${video['thumb'] ?? ''}'.isEmpty) Container(height: 260, color: Colors.black) else Pic('${video['thumb']}', height: 300),
          const CircleAvatar(radius: 30, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 38)),
        ]),
      );
}

void openVideo(BuildContext context, String url) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => VideoPage(url)));

/// Full screen player: sound on, tap to pause, drag the bar to seek.
class VideoPage extends StatefulWidget {
  final String url;
  const VideoPage(this.url, {super.key});
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> with WidgetsBindingObserver {
  late final _c = videoOf(widget.url);
  bool _bad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.initialize().then((_) { if (mounted) { setState(() {}); _c.play(); } }).catchError((_) { if (mounted) setState(() => _bad = true); });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s != AppLifecycleState.resumed) _c.pause(); }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: SafeArea(
          child: _bad
              ? const Center(child: Text('This video cannot be played.', style: TextStyle(color: Colors.white)))
              : ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _c,
                  builder: (_, v, __) => Column(children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => v.isPlaying ? _c.pause() : _c.play(),
                        child: Stack(alignment: Alignment.center, children: [
                          if (v.isInitialized) Center(child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_c))),
                          if (!v.isInitialized || v.isBuffering) const CircularProgressIndicator(color: Colors.white),
                          if (v.isInitialized && !v.isPlaying && !v.isBuffering) const CircleAvatar(radius: 32, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 42)),
                        ]),
                      ),
                    ),
                    if (v.isInitialized) VideoProgressIndicator(_c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14)),
                  ]),
                ),
        ),
      );
}

/// My Day: tap right / left for the next or previous one, hold to pause.
class StoryPage extends StatefulWidget {
  final List<Json> stories;
  final int at;
  const StoryPage(this.stories, this.at, {super.key});
  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> with SingleTickerProviderStateMixin {
  late int _s = widget.at, _i = 0;
  late final _bar = AnimationController(vsync: this)..addStatusListener((st) { if (st == AnimationStatus.completed) _step(1); });
  final _reply = TextEditingController();
  final _focus = FocusNode();
  VideoPlayerController? _v;
  int _run = 0;

  List get _items => widget.stories[_s]['items'] as List;
  Map get _m => _items[_i] as Map;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => _focus.hasFocus ? _hold() : _go());
    _show();
  }

  @override
  void dispose() {
    _run++;
    _bar.dispose();
    _v?.dispose();
    _reply.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _show() async {
    final run = ++_run;
    _bar..stop()..reset();
    final old = _v;
    setState(() => _v = null);
    old?.dispose();
    GkApi.story('p_seen', {'ids': '${_m['id']}'}).ignore();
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
      v.play();
    } else {
      try { await precacheImage(CachedNetworkImageProvider('${_m['src']}'), context); } catch (_) {}
      if (!mounted || run != _run) return;
      _bar.duration = Duration(seconds: (_m['secs'] as int? ?? 5).clamp(3, 60));
    }
    _bar.forward();
    // load the next picture ahead
    if (_i + 1 < _items.length && (_items[_i + 1] as Map)['type'] == 'photo' && mounted) precacheImage(CachedNetworkImageProvider('${(_items[_i + 1] as Map)['src']}'), context).ignore();
  }

  void _step(int d) {
    if (!mounted) return;
    if (_i + d >= 0 && _i + d < _items.length) {
      _i += d;
    } else if (d > 0 && _s + 1 < widget.stories.length) {
      _s++; _i = 0;
    } else if (d < 0 && _s > 0) {
      _s--; _i = 0;
    } else if (d > 0) {
      Navigator.of(context).maybePop();
      return;
    }
    _show();
  }

  void _hold() { _bar.stop(); _v?.pause(); }
  void _go() { if (_bar.duration != null && !_bar.isCompleted) _bar.forward(); _v?.play(); }

  Future<void> _send(String action, Map<String, String> body, String done) async {
    try {
      await GkApi.story(action, {'media_id': '${_m['id']}', ...body});
      if (mounted) Native.say(context, done);
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stories[_s], text = '${_m['text'] ?? ''}';
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _focus.hasFocus ? _focus.unfocus() : _step(d.globalPosition.dx < MediaQuery.of(context).size.width / 3 ? -1 : 1),
              onLongPressStart: (_) => _hold(),
              onLongPressEnd: (_) => _go(),
              onVerticalDragEnd: (d) { if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop(); },
              child: Stack(children: [
                Positioned.fill(
                  child: _m['type'] == 'video'
                      ? (_v == null ? const Center(child: CircularProgressIndicator(color: Colors.white)) : Center(child: AspectRatio(aspectRatio: _v!.value.aspectRatio, child: VideoPlayer(_v!))))
                      : CachedNetworkImage(imageUrl: '${_m['src']}', fit: BoxFit.contain, placeholder: (_, __) => const Center(child: CircularProgressIndicator(color: Colors.white)), errorWidget: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white))),
                ),
                Positioned(
                  left: 10, right: 6, top: 8,
                  child: Column(children: [
                    Row(children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: AnimatedBuilder(animation: _bar, builder: (_, __) => LinearProgressIndicator(value: i < _i ? 1 : i == _i ? _bar.value : 0, minHeight: 2.5, color: Colors.white, backgroundColor: Colors.white30)))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Avatar('${s['avatar']}', 17),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${s['name']}  ·  ${ago(_m['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 6)]))),
                      IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.of(context).maybePop()),
                    ]),
                  ]),
                ),
                if (text.isNotEmpty)
                  Positioned(left: 16, right: 16, bottom: 18, child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, shadows: [Shadow(blurRadius: 8), Shadow(blurRadius: 2)]))),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _reply,
                  focusNode: _focus,
                  style: const TextStyle(color: Colors.white),
                  maxLength: 500,
                  textInputAction: TextInputAction.send,
                  decoration: InputDecoration(counterText: '', isDense: true, hintText: 'Reply…', hintStyle: const TextStyle(color: Colors.white70), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.white54)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Colors.white))),
                  onSubmitted: (t) { if (t.trim().isEmpty) return; _reply.clear(); _send('p_reply', {'text': t.trim()}, 'Reply sent'); },
                ),
              ),
              for (final e in const ['❤️', '😂', '😮', '👏'])
                IconButton(visualDensity: VisualDensity.compact, icon: Text(e, style: const TextStyle(fontSize: 23)), onPressed: () => _send('p_react', {'emoji': e}, 'Reaction sent')),
            ]),
          ),
        ]),
      ),
    );
  }
}
