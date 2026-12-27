import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'widgets.dart';

VideoPlayerController videoOf(String url) => VideoPlayerController.networkUrl(Uri.parse(url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false));

/// The one video that is made ready while its picture is on the screen, so it starts at once when tapped.
class Ready {
  /// Turned on by the app; the tests and the mobile view load a video only when it is opened.
  static bool on = false;
  static String _url = '';
  static VideoPlayerController? _c;
  static Future<void>? _f;

  static void get(String url) {
    if (!on || _url == url) return;
    _clear();
    _url = url;
    final c = _c = videoOf(url);
    _f = c.initialize()..ignore();
  }

  static void drop(String url) { if (_url == url) _clear(); }
  static void _clear() { _c?.dispose(); _c = null; _f = null; _url = ''; }

  /// The player for this video: the one that is ready, or a new one.
  static (VideoPlayerController, Future<void>) take(String url) {
    final c = _c, f = _f;
    if (c != null && f != null && _url == url && !c.value.hasError) {
      _c = null; _f = null; _url = '';
      return (c, f);
    }
    drop(url);
    final n = videoOf(url);
    return (n, n.initialize());
  }
}

class VideoThumb extends StatefulWidget {
  final Map video;
  final VoidCallback onTap;
  const VideoThumb(this.video, {super.key, required this.onTap});
  @override
  State<VideoThumb> createState() => _VideoThumbState();
}

class _VideoThumbState extends State<VideoThumb> {
  final _key = UniqueKey();
  Timer? _soon;
  bool _opened = false;
  String get _src => '${widget.video['src'] ?? ''}';

  /// Looked at for a moment, not only scrolled past.
  void _seen(VisibilityInfo i) {
    if (!mounted || _opened) return;
    if (i.visibleFraction < .6) { _soon?.cancel(); _soon = null; Ready.drop(_src); return; }
    _soon ??= Timer(const Duration(milliseconds: 700), () { if (mounted && !_opened) Ready.get(_src); });
  }

  @override
  void dispose() { _soon?.cancel(); if (!_opened) Ready.drop(_src); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final look = GestureDetector(
      onTap: () { _soon?.cancel(); _opened = true; widget.onTap(); },
      child: Stack(alignment: Alignment.center, children: [
        if ('${video['thumb'] ?? ''}'.isEmpty) Container(height: 260, color: Colors.black) else Pic('${video['thumb']}', height: 300),
        const CircleAvatar(radius: 30, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 38)),
      ]),
    );
    return Ready.on && _src.startsWith('http') ? VisibilityDetector(key: _key, onVisibilityChanged: _seen, child: look) : look;
  }
}

void openVideo(BuildContext context, String url) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => VideoPage(url)));

/// Full screen player: sound on, tap to pause, drag the bar to seek.
class VideoPage extends StatefulWidget {
  final String url;
  /// Where to start, in seconds; where it was when closed; and that it played to the end.
  final int start;
  final void Function(int at)? onLeave;
  final VoidCallback? onEnd;
  const VideoPage(this.url, {super.key, this.start = 0, this.onLeave, this.onEnd});
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> with WidgetsBindingObserver {
  late final _ready = Ready.take(widget.url);
  VideoPlayerController get _c => _ready.$1;
  bool _bad = false, _ended = false;

  void _watch() {
    final v = _c.value;
    if (_ended || !v.isInitialized || v.duration == Duration.zero || v.position < v.duration - const Duration(milliseconds: 400)) return;
    _ended = true;
    widget.onEnd?.call();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addListener(_watch);
    _ready.$2.then((_) async {
      if (!mounted) return;
      setState(() {});
      final at = Duration(seconds: widget.start);
      if (widget.start > 10 && at < _c.value.duration - const Duration(seconds: 15)) await _c.seekTo(at);
      if (mounted) _c.play();
    }).catchError((_) { if (mounted) setState(() => _bad = true); });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s != AppLifecycleState.resumed) _c.pause(); }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.removeListener(_watch);
    if (_c.value.isInitialized) widget.onLeave?.call(_c.value.position.inSeconds);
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
