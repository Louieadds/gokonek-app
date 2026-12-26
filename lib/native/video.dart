import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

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
  /// Where to start, in seconds; where it was when closed; and that it played to the end.
  final int start;
  final void Function(int at)? onLeave;
  final VoidCallback? onEnd;
  const VideoPage(this.url, {super.key, this.start = 0, this.onLeave, this.onEnd});
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> with WidgetsBindingObserver {
  late final _c = videoOf(widget.url);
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
    _c.initialize().then((_) async {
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
