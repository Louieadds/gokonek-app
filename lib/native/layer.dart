import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'chat.dart';
import 'home.dart';
import 'lists.dart';
import 'post.dart';
import 'reels.dart';

/// The native part of the app: Home, Reels and Messages with their own page stack, drawn over the web view.
/// The web view stays loaded behind it for everything that has no native screen yet, and for calls.
class NativeLayer extends StatefulWidget {
  final bool visible;
  final int tab;
  /// True once gokonek.com allows the native screens for this member (or the saved feed shows it did last time).
  final ValueChanged<bool> onAvailable;
  const NativeLayer({super.key, required this.visible, required this.tab, required this.onAvailable});
  @override
  State<NativeLayer> createState() => NativeLayerState();
}

class NativeLayerState extends State<NativeLayer> with WidgetsBindingObserver {
  final _home = GlobalKey<HomeScreenState>();
  final _tab = ValueNotifier<int>(0);
  final _rev = ValueNotifier<int>(0); // the pages inside the navigator do not rebuild with this widget
  late Paged _feed, _reels, _chats;
  bool _on = false, _ahead = false;
  int? _uid;
  int _member = 0; // a new number rebuilds every screen for the next member
  Timer? _tick;
  late final _watch = _Watch(_front);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Native.off = _forget;
    _make();
    _feed.start();
    _tick = Timer.periodic(const Duration(seconds: 45), (_) => _counts());
  }

  void _make() {
    _feed = Paged('home', listKey: 'posts', saveAs: 'home', onFirst: _first);
    _reels = Paged('reels', saveAs: 'reels');
    _chats = Paged('chats', saveAs: 'chats');
  }

  void _first(Json j) {
    _uid = j['uid'] as int?;
    if (j['counts'] is Map) Native.counts.value = Map<String, dynamic>.from(j['counts'] as Map);
    if (!_on) { _on = true; WidgetsBinding.instance.addPostFrameCallback((_) => widget.onAvailable(true)); }
    if (_ahead) return;
    _ahead = true;
    // once Home is up, load the other screens ahead so they are ready when tapped
    Future.delayed(const Duration(seconds: 2), () { if (mounted && _on) { _reels.start(); _chats.start(peek: true); _rev.value++; } });
  }

  Future<void> _counts() async {
    if (!_on || WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) return;
    try {
      final j = await GkApi.get('counts');
      if (!mounted || j['ok'] != true) return;
      final had = Native.counts.value['messages'];
      Native.counts.value = Map<String, dynamic>.from(j['counts'] as Map);
      if (had != Native.counts.value['messages']) _chats.refresh(peek: true);
    } catch (_) {/* next time */}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.resumed) _counts(); }

  @override
  void didUpdateWidget(NativeLayer old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _tab.value = widget.tab;
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _front(); });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  void _front() {
    final now = !widget.visible ? -2 : (Native.nav.currentState?.canPop() ?? false) ? -1 : widget.tab;
    if (now == Native.front.value) return;
    Native.front.value = now;
    if (now == 2) _opened();
  }

  void _opened() { _chats.refresh(); Native.counts.value = {...Native.counts.value, 'messages': 0}; }

  /// The page says who is signed in. Someone else (or nobody): never show the previous member's things.
  Future<void> userChanged(int? uid) async {
    if (uid != null && uid == _uid) return;
    if (_uid != null || uid == null) await _forget();
    if (uid != null) await _feed.refresh();
  }

  Future<void> _forget() async {
    if (_uid == null && !_on) return;
    _on = false;
    _ahead = false;
    _uid = null;
    Native.nav.currentState?.popUntil((r) => r.isFirst);
    Native.counts.value = {'messages': 0, 'notifs': 0};
    _make();
    _member++;
    _rev.value++;
    widget.onAvailable(false);
    await Saved.clear();
  }

  /// Tab tapped again: close what is open on top, then back to the top with fresh things.
  void again(int tab) {
    final n = Native.nav.currentState;
    if (n != null && n.canPop()) return n.popUntil((r) => r.isFirst);
    if (tab == 0) _home.currentState?.toTop();
    if (tab == 1) _reels.refresh();
    if (tab == 2) _chats.refresh();
  }

  void root() => Native.nav.currentState?.popUntil((r) => r.isFirst);
  void refreshHome() => _feed.refresh();

  /// Back: true when a native page was closed.
  bool back() {
    final n = Native.nav.currentState;
    if (n == null || !n.canPop()) return false;
    n.maybePop();
    return true;
  }

  /// Opens the address in a native screen when there is one.
  static bool show(Uri u) {
    if (u.queryParameters.keys.any((k) => k != 'notify_id')) return false;
    final s = u.pathSegments.where((x) => x.isNotEmpty).toList();
    if (s.isEmpty) { Native.goTab(0); return true; }
    final id = s.length == 2 ? int.tryParse(s[1]) : null;
    if (s[0] == 'posts' && id != null) { Native.push(PostPage(id: id)); return true; }
    if (s[0] == 'messages' && id != null) { Native.push(ChatPage(chat: id)); return true; }
    if (s.length > 1) return false;
    switch (s[0]) {
      case 'reels': Native.goTab(1); return true;
      case 'messages': Native.goTab(2); return true;
      case 'notifications': Native.push(const NotifsPage()); return true;
      case 'market': Native.push(const MarketPage()); return true;
    }
    for (final m in modules) {
      if (Uri.parse(m.url).pathSegments.first == s[0]) { Native.push(ModulePage(s[0], m)); return true; }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        child: HeroControllerScope.none(
          child: Navigator(
            key: Native.nav,
            observers: [_watch],
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => ValueListenableBuilder<int>(
                valueListenable: _tab,
                builder: (_, t, __) => _Tabs(this, t),
              ),
            ),
          ),
        ),
      );
}

class _Tabs extends StatelessWidget {
  final NativeLayerState s;
  final int tab;
  const _Tabs(this.s, this.tab);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s._rev,
        builder: (_, __) => IndexedStack(index: tab, key: ValueKey(s._member), children: [
          HomeScreen(s._feed, key: s._home),
          if (s._ahead) ReelsScreen(s._reels, key: ValueKey('r${s._member}')) else const ColoredBox(color: Colors.black),
          if (s._ahead) ChatsScreen(s._chats, key: ValueKey('c${s._member}')) else const SizedBox(),
        ]),
      );
}

class _Watch extends NavigatorObserver {
  final VoidCallback changed;
  _Watch(this.changed);
  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => changed());
  @override
  void didPush(Route route, Route? previousRoute) => _later();
  @override
  void didPop(Route route, Route? previousRoute) => _later();
}
