import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' show CookieManager, WebUri;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// Talks to gokonek.com with the cookies of the page, so one sign-in covers both.
class GkApi {
  static final _client = http.Client();
  static final _feed = Uri.parse('${AppConfig.site}/gkapp/feed.php');

  static Future<Map<String, dynamic>> _send(http.Request r) async {
    final cookies = await CookieManager.instance().getCookies(url: WebUri(AppConfig.site));
    r.headers['Cookie'] = cookies.map((c) => '${c.name}=${c.value}').join('; ');
    r.headers['User-Agent'] = AppConfig.userAgentTag;
    r.headers['X-GK-App'] = '1';
    r.followRedirects = false; // the cookies never travel to another address
    final res = await http.Response.fromStream(await _client.send(r).timeout(const Duration(seconds: 20)));
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    return j is Map<String, dynamic> ? j : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> feed(int page) =>
      _send(http.Request('GET', _feed.replace(queryParameters: {'page': '$page'})));

  static Future<Map<String, dynamic>> react(int id, String reaction, bool on) => _send(http.Request('POST', _feed)
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode({'do': on ? 'react' : 'unreact', 'id': id, 'reaction': reaction}));
}

const _reactions = {'like': '👍', 'love': '❤️', 'haha': '😂', 'yay': '🥳', 'wow': '😮', 'sad': '😢', 'angry': '😡'};

/// The Home feed drawn by the app itself. The last feed is kept on the phone, so it shows at once when the app opens.
class NativeFeed extends StatefulWidget {
  final void Function(String url) onOpen;
  final VoidCallback onWrite;
  /// True once gokonek.com allows the native feed for this member (or a saved feed shows it did last time).
  final ValueChanged<bool> onAvailable;
  const NativeFeed({super.key, required this.onOpen, required this.onWrite, required this.onAvailable});
  @override
  State<NativeFeed> createState() => NativeFeedState();
}

class NativeFeedState extends State<NativeFeed> {
  static const _key = 'gk_feed_v1';
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _posts = [];
  Map _me = {};
  int? _uid;
  int _page = 0;
  bool _more = true, _busy = false, _failed = false;
  int _run = 0; // a refresh or another member makes older answers void

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 1600 && !_failed) _loadMore();
    });
    _start();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final run = _run;
    try {
      final s = (await SharedPreferences.getInstance()).getString(_key);
      if (s != null && mounted && run == _run) {
        _take(jsonDecode(s) as Map<String, dynamic>);
        widget.onAvailable(true);
      }
    } catch (_) {/* no saved feed */}
    await refresh();
  }

  void _take(Map<String, dynamic> j) => setState(() {
        _posts = (j['posts'] as List).cast<Map<String, dynamic>>();
        _uid = j['uid'] as int?;
        _me = j['me'] as Map? ?? {};
        _page = 0;
        _more = j['more'] == true;
        _failed = false;
      });

  /// The page says who is signed in. Someone else (or nobody): never show the previous member's feed.
  Future<void> userChanged(int? uid) async {
    if (uid != null && uid == _uid) return;
    if (_uid != null || uid == null) await _forget();
    if (uid != null) await refresh();
  }

  Future<void> _forget() async {
    _run++;
    _busy = false;
    if (mounted) setState(() { _posts = []; _uid = null; _me = {}; });
    widget.onAvailable(false);
    (await SharedPreferences.getInstance()).remove(_key);
  }

  Future<void> refresh() async {
    final run = ++_run;
    _busy = true;
    try {
      final j = await GkApi.feed(0);
      if (!mounted || run != _run) return;
      if (j['ok'] == true) {
        _take(j);
        widget.onAvailable(true);
        (await SharedPreferences.getInstance()).setString(_key, jsonEncode(j));
      } else if (j.containsKey('signed_in') || j.containsKey('callback')) {
        await _forget(); // signed out, or the native feed is off for this member: the website feed shows
      } else {
        setState(() => _failed = true);
      }
    } catch (_) {
      if (mounted && run == _run) setState(() => _failed = true); // no signal: the saved feed stays
    } finally {
      if (run == _run) _busy = false;
    }
  }

  Future<void> _loadMore() async {
    if (_busy || !_more || _posts.isEmpty) return;
    _busy = true;
    final run = _run;
    try {
      final j = await GkApi.feed(_page + 1);
      if (!mounted || run != _run) return;
      if (j['ok'] != true) throw const FormatException('feed');
      final have = {for (final p in _posts) p['id']};
      setState(() {
        _page++;
        _more = j['more'] == true;
        _failed = false;
        _posts.addAll((j['posts'] as List).cast<Map<String, dynamic>>().where((p) => have.add(p['id'])));
      });
    } catch (_) {
      if (mounted && run == _run) setState(() => _failed = true);
    } finally {
      if (run == _run) _busy = false;
    }
  }

  /// Home tapped while already on Home: back to the top with the newest posts.
  void toTop() {
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    refresh();
  }

  Future<void> _react(Map<String, dynamic> p, String reaction) async {
    if (p['sending'] == true) return;
    final was = p['mine'] as String, likes = p['likes'] as int;
    final off = was == reaction;
    setState(() {
      p['sending'] = true;
      p['mine'] = off ? '' : reaction;
      p['likes'] = likes + (off ? -1 : (was.isEmpty ? 1 : 0));
    });
    HapticFeedback.selectionClick();
    try {
      final j = await GkApi.react(p['id'] as int, reaction, !off);
      if (j['ok'] != true) throw const FormatException('react');
      p['likes'] = j['likes'];
      p['mine'] = j['mine'];
    } catch (_) {
      p['likes'] = likes;
      p['mine'] = was;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save your reaction. Please try again.')));
    }
    p.remove('sending');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ColoredBox(
      color: c.brightness == Brightness.dark ? const Color(0xFF0E0F12) : const Color(0xFFF0F1F4),
      child: Column(children: [
        Material(
          color: c.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
            child: Row(children: [
              Expanded(child: Text(AppConfig.appName, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: c.primary, letterSpacing: -.5))),
              IconButton(tooltip: 'Search', icon: const Icon(Icons.search), onPressed: () => widget.onOpen('${AppConfig.site}/search')),
              IconButton(tooltip: 'Notifications', icon: const Icon(Icons.notifications_outlined), onPressed: () => widget.onOpen('${AppConfig.site}/notifications')),
            ]),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: c.primary,
            onRefresh: refresh,
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: _posts.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) return _writeBox(c);
                if (i == _posts.length + 1) return _end(c);
                final p = _posts[i - 1];
                return _PostCard(key: ValueKey(p['id']), post: p, onOpen: widget.onOpen, onReact: (r) => _react(p, r));
              },
            ),
          ),
        ),
      ]),
    );
  }

  Widget _writeBox(ColorScheme c) => Container(
        color: c.surface,
        margin: const EdgeInsets.only(top: 1, bottom: 8),
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          _Avatar('${_me['avatar'] ?? ''}', 20),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: widget.onWrite,
              child: Container(
                height: 44,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: c.outlineVariant)),
                child: Text("What's on your mind?", style: TextStyle(color: c.onSurfaceVariant)),
              ),
            ),
          ),
        ]),
      );

  Widget _end(ColorScheme c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: _failed
              ? TextButton.icon(onPressed: () => _posts.isEmpty ? refresh() : _loadMore(), icon: const Icon(Icons.refresh), label: const Text('No connection. Tap to try again'))
              : _more
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text('You are all caught up', style: TextStyle(color: c.onSurfaceVariant)),
        ),
      );
}

class _Avatar extends StatelessWidget {
  final String url;
  final double r;
  const _Avatar(this.url, this.r);
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: r,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        foregroundImage: url.startsWith('http') ? ResizeImage(CachedNetworkImageProvider(url), width: 160) : null,
        onForegroundImageError: url.startsWith('http') ? (_, __) {} : null,
        child: Icon(Icons.person, size: r, color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}

/// A feed picture, decoded at screen size so long feeds stay smooth on phones with little memory.
class _Pic extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? height;
  const _Pic(this.url, {this.fit = BoxFit.cover, this.height});
  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    final grey = Theme.of(context).colorScheme.surfaceContainerHighest;
    return CachedNetworkImage(
      imageUrl: url,
      width: double.infinity,
      height: height,
      fit: fit,
      memCacheWidth: (m.size.width * m.devicePixelRatio).round().clamp(360, 1440),
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => Container(height: height ?? 260, color: grey),
      errorWidget: (_, __, ___) => Container(height: height ?? 160, color: grey, child: const Icon(Icons.broken_image_outlined)),
    );
  }
}

String _ago(int s) {
  if (s < 60) return 'Just now';
  if (s < 3600) return '${s ~/ 60}m';
  if (s < 86400) return '${s ~/ 3600}h';
  if (s < 604800) return '${s ~/ 86400}d';
  if (s < 31536000) return '${s ~/ 604800}w';
  return '${s ~/ 31536000}y';
}

String _n(int v) => v < 1000 ? '$v' : v < 1000000 ? '${(v / 1000).toStringAsFixed(1)}K' : '${(v / 1000000).toStringAsFixed(1)}M';

class _PostCard extends StatefulWidget {
  final Map<String, dynamic> post;
  final void Function(String url) onOpen;
  final ValueChanged<String> onReact;
  const _PostCard({super.key, required this.post, required this.onOpen, required this.onReact});
  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard> {
  bool _full = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final c = Theme.of(context).colorScheme;
    final likes = p['likes'] as int, comments = p['comments'] as int, shares = p['shares'] as int;
    final mine = p['mine'] as String;
    final small = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return Container(
      color: c.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ..._content(p, c),
        if (likes + comments + shares > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
            child: Row(children: [
              if (likes > 0) Text('${(p['top'] as List).map((k) => _reactions[k] ?? '').join()} ${_n(likes)}', style: small),
              const Spacer(),
              if (comments > 0) Text('${_n(comments)} comment${comments == 1 ? '' : 's'}', style: small),
              if (shares > 0) Text('   ${_n(shares)} share${shares == 1 ? '' : 's'}', style: small),
            ]),
          ),
        Row(children: [
          _action(
            mine.isEmpty ? const Icon(Icons.thumb_up_outlined, size: 20) : Text(_reactions[mine] ?? '👍', style: const TextStyle(fontSize: 18)),
            mine.isEmpty ? 'Like' : '${mine[0].toUpperCase()}${mine.substring(1)}',
            mine.isEmpty ? null : c.primary,
            () => widget.onReact(mine.isEmpty ? 'like' : mine),
            onLong: _pick,
          ),
          if (p['comments_off'] != true) _action(const Icon(Icons.mode_comment_outlined, size: 20), 'Comment', null, () => widget.onOpen(p['url'])),
          _action(const Icon(Icons.link, size: 20), 'Copy link', null, () {
            Clipboard.setData(ClipboardData(text: p['url']));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied'), duration: Duration(seconds: 1)));
          }),
        ]),
      ]),
    );
  }

  Widget _action(Widget icon, String label, Color? color, VoidCallback onTap, {VoidCallback? onLong}) => Expanded(
        child: TextButton.icon(
          onPressed: onTap,
          onLongPress: onLong,
          style: TextButton.styleFrom(foregroundColor: color ?? Theme.of(context).colorScheme.onSurfaceVariant, minimumSize: const Size(0, 46)),
          icon: icon,
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );

  void _pick() => showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            child: Row(children: [
              for (final e in _reactions.entries)
                Expanded(
                  child: IconButton(
                    tooltip: e.key,
                    icon: FittedBox(child: Text(e.value, style: const TextStyle(fontSize: 30))),
                    onPressed: () {
                      Navigator.pop(ctx);
                      if (widget.post['mine'] != e.key) widget.onReact(e.key);
                    },
                  ),
                ),
            ]),
          ),
        ),
      );

  List<Widget> _content(Map p, ColorScheme c, {bool nested = false}) {
    final photos = (p['photos'] as List).cast<String>();
    final text = p['text'] as String;
    final card = p['card'] as Map?, video = p['video'] as Map?, origin = p['origin'] as Map?;
    final profile = p['profile'] as String;
    final group = p['group'] as String;
    return [
      InkWell(
        onTap: profile.isEmpty ? null : () => widget.onOpen(profile),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Row(children: [
            _Avatar(p['avatar'], nested ? 16 : 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(p['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                  if (p['verified'] == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0))),
                ]),
                Row(children: [
                  Flexible(child: Text('${group.isEmpty ? '' : '$group · '}${_ago(p['ago'] as int)} · ', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
                  Icon(p['privacy'] == 'public' ? Icons.public : p['privacy'] == 'friends' ? Icons.group : Icons.lock, size: 13, color: c.onSurfaceVariant),
                ]),
              ]),
            ),
          ]),
        ),
      ),
      if (text.isNotEmpty)
        GestureDetector(
          onTap: () => setState(() => _full = !_full),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(text, maxLines: _full ? null : 6, overflow: _full ? null : TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.38)),
          ),
        ),
      if (p['locked'] == true)
        _cardBox(c, {'title': 'This post has restricted content', 'sub': 'Tap to open', 'image': '', 'url': p['url']}),
      if (photos.isNotEmpty) _photos(photos),
      if (video != null)
        GestureDetector(
          onTap: () => widget.onOpen(video['url']),
          child: Stack(alignment: Alignment.center, children: [
            if ('${video['thumb']}'.isEmpty) Container(height: 240, color: Colors.black) else _Pic(video['thumb'], height: 260),
            const CircleAvatar(radius: 30, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 38)),
          ]),
        ),
      if (card != null) _cardBox(c, card),
      if (origin != null)
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: c.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _content(origin, c, nested: true)),
        ),
    ];
  }

  Widget _cardBox(ColorScheme c, Map card) => InkWell(
        onTap: () => widget.onOpen(card['url']),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if ('${card['image']}'.startsWith('http')) _Pic(card['image'], height: 200),
          Container(
            width: double.infinity,
            color: c.surfaceContainerHighest.withValues(alpha: .5),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(card['title'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              if ('${card['sub']}'.isNotEmpty) Text(card['sub'], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.onSurfaceVariant)),
            ]),
          ),
        ]),
      );

  Widget _photos(List<String> all) {
    void view(int at) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PhotoList(all, at)));
    Widget tile(int i, double h) => Expanded(
          child: GestureDetector(
            onTap: () => view(i),
            child: Stack(fit: StackFit.passthrough, children: [
              _Pic(all[i], height: h),
              if (i == 3 && all.length > 4)
                Positioned.fill(child: Container(color: Colors.black45, alignment: Alignment.center, child: Text('+${all.length - 4}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)))),
            ]),
          ),
        );
    const gap = SizedBox(width: 2, height: 2);
    if (all.length == 1) {
      return GestureDetector(onTap: () => view(0), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 520), child: _Pic(all[0])));
    }
    if (all.length == 2) return Row(children: [tile(0, 240), gap, tile(1, 240)]);
    return Column(children: [
      Row(children: [tile(0, 200), gap, tile(1, 200)]),
      gap,
      Row(children: [tile(2, 160), if (all.length > 3) ...[gap, tile(3, 160)]]),
    ]);
  }
}

/// All photos of a post, scrolling down (not left and right). Tap one to zoom.
class _PhotoList extends StatefulWidget {
  final List<String> urls;
  final int at;
  const _PhotoList(this.urls, this.at);
  @override
  State<_PhotoList> createState() => _PhotoListState();
}

class _PhotoListState extends State<_PhotoList> {
  late final _keys = [for (final _ in widget.urls) GlobalKey()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.at].currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: SingleChildScrollView(
          child: Column(children: [
            for (var i = 0; i < widget.urls.length; i++)
              Padding(
                key: _keys[i],
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                      body: SizedBox.expand(child: InteractiveViewer(maxScale: 5, child: CachedNetworkImage(imageUrl: widget.urls[i], fit: BoxFit.contain))),
                    ),
                  )),
                  child: _Pic(widget.urls[i], fit: BoxFit.fitWidth),
                ),
              ),
          ]),
        ),
      );
}
