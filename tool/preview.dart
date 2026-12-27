// The app's native screens in a browser with sample content, for looking at and leaving notes on. Not part of the app.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';

import 'package:gokonek_app/config.dart';
import 'package:gokonek_app/native/ai_image.dart';
import 'package:gokonek_app/native/api.dart';
import 'package:gokonek_app/native/compose.dart';
import 'package:gokonek_app/native/day.dart';
import 'package:gokonek_app/native/explore.dart';
import 'package:gokonek_app/native/form.dart';
import 'package:gokonek_app/native/layer.dart';
import 'package:gokonek_app/native/live.dart';
import 'package:gokonek_app/native/look.dart';
import 'package:gokonek_app/native/menu.dart';
import 'package:gokonek_app/native/sign.dart';
import 'package:gokonek_app/native/stars.dart';
import 'package:gokonek_app/native/talk.dart';

import 'sample.dart';
import 'sample_rooms.dart';
import 'sample_wallet.dart';

@JS('gkSend')
external void _send(JSString json);
@JS('gkOpen')
external set _onOpen(JSFunction f);

final _dark = ValueNotifier(false);
final _top = GlobalKey<NavigatorState>();

void main() {
  GkApi.sample = sample;
  Look.logo = Uri.base.resolve('img/logo.png').toString();
  runApp(const _App());
}

class _App extends StatelessWidget {
  const _App();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _dark,
        builder: (_, dark, __) => MaterialApp(
          navigatorKey: _top,
          debugShowCheckedModeBanner: false,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          theme: gkTheme(false, fallback: const ['Roboto', 'Emoji']),
          darkTheme: gkTheme(true, fallback: const ['Roboto', 'Emoji']),
          home: const _Shell(),
        ),
      );
}

class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  final _layer = GlobalKey<NativeLayerState>();
  int _tab = 0;
  String _last = '';

  @override
  void initState() {
    super.initState();
    Native.open = (u) { if (!u.startsWith(AppConfig.site) || !NativeLayerState.show(Uri.parse(u))) _web(u); };
    Native.openWeb = _web;
    Native.outside = (u) => u.contains('google.com/maps') ? _note('Google Maps', 'In the app Google Maps opens with the way there.') : _note('File', 'In the app the file downloads in the phone\'s browser.');
    Native.pay = (u) => _note('Payment', 'In the app the QR code or the page of the payment opens here. No money moves in this view.');
    Native.goTab = (t) { _layer.currentState?.root(); setState(() => _tab = t); };
    Native.call = (_, name, __, video) => _note('${video ? 'Video call' : 'Call'} to $name', 'In the app the call screen opens here.');
    _onOpen = ((JSString s) => _go(s.toDart)).toJS;
    Timer.periodic(const Duration(milliseconds: 350), (_) => _tell());
  }

  /// Signing out shows the native sign-in page; any answer signs back in.
  void _signIn() {
    late final MaterialPageRoute<void> r;
    void close() { if (r.isActive) _top.currentState?.removeRoute(r); }
    r = MaterialPageRoute(builder: (_) => SignPage(send: (_, __) async => '{"callback":"window.location.reload();"}', ask: () async => WalletSample((_) => '', (s) => s).signUp, social: (_) => close(), web: close, done: close));
    _top.currentState?.push(r);
  }

  void _web(String u) => u.contains('/signout') || u.contains('/signin') ? _signIn() : _note('Website page', 'In the app this opens on gokonek.com inside the app:\n\n${Uri.tryParse(u)?.path ?? u}');
  void _note(String t, String s) => showDialog<void>(context: _top.currentContext!, builder: (d) => AlertDialog(title: Text(t), content: Text(s), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));

  /// The page around the phone asks for a screen.
  void _go(String s) {
    if (s == 'fireworks' || s == 'stars') { s == 'stars' ? starBurst(context) : fireworks(context); return; }
    if (s == 'dark') { _dark.value = !_dark.value; return; }
    if (s == 'back' && Talk.now.on && !Talk.now.small) return Talk.now.toggleSmall(true);
    if (s == 'back') { if (_top.currentState?.canPop() ?? false) { _top.currentState!.maybePop(); } else { _layer.currentState?.back(); } return; }
    _top.currentState?.popUntil((r) => r.isFirst);
    Native.nav.currentState?.popUntil((r) => r.isFirst);
    Talk.now.end();
    if (s.startsWith('tab:')) return setState(() => _tab = int.parse(s.substring(4)));
    if (s == 'day') { sample('home', {}).then((h) => _top.currentState?.push(MaterialPageRoute(builder: (_) => StoryPage([for (final x in h['stories'] as List) x as Json], 1, plus: h['story'] as Map)))); return; }
    if (s == 'myday') { Native.push(MyDayPage(Paged('home')..start())); return; }
    if (s == 'explore') { Native.push(const ExplorePage()); return; }
    if (s == 'newday') { Native.push(const StoryCompose()); return; }
    if (s == 'newpost') { Native.push(const ComposePage()); return; }
    if (s == 'sell') { Native.push(const SellPage()); return; }
    if (s == 'menu') { _menu(); return; }
    if (s == 'aiimage') { Native.push(const AiImagePage()); return; }
    if (s == 'watchlive') { Native.push(const LivePage(5)); return; }
    if (s == 'ringing') { RoomSample.ringing = true; Talk.now.check().then((_) => Future.delayed(const Duration(seconds: 1), () => RoomSample.ringing = Talk.now.kind == 'ring')); return; }
    if (s == 'videoroom') { Talk.now.joinRoom(Native.nav.currentContext!, 61, 'Tagaytay Riders', '', true); return; }
    Native.open('${AppConfig.site}$s');
  }

  /// Tells the page which screen shows and how far it is scrolled, so a note stays on its place.
  void _tell() {
    String name = '';
    bool day = false;
    double y = 0, big = 0;
    String textIn(Element e) { String t = ''; void w(Element x) { if (t.isNotEmpty) return; final k = x.widget; if (k is Text && (k.data ?? '').isNotEmpty) { t = k.data!; return; } x.debugVisitOnstageChildren(w); } w(e); return t; }
    void walk(Element e) {
      final w = e.widget;
      if (w is StoryPage) { day = true; name = 'My Day'; }
      if (w is AppBar && !day) { final t = textIn(e); name = t.isEmpty ? 'Photo or video' : t; big = 0; y = 0; }
      if (w is BottomSheet) name = '$name (pop-up)';
      if (w is Scrollable && w.axis == Axis.vertical) {
        final p = (e as StatefulElement).state;
        if (p is ScrollableState && p.position.hasPixels && p.position.hasViewportDimension && p.position.viewportDimension >= big && p.position.viewportDimension > 200) { big = p.position.viewportDimension; y = p.position.pixels; if (w.axisDirection == AxisDirection.up) y = 0; }
      }
      e.debugVisitOnstageChildren(walk);
    }
    try { (_top.currentContext as Element?)?.debugVisitOnstageChildren(walk); } catch (_) { return; }
    if (name.isEmpty || name.startsWith(' ')) name = '${const ['Home', 'Reels', 'Messages'][_tab]}$name';
    final j = jsonEncode({'screen': name, 'y': y.round()});
    if (j == _last) return;
    _last = j;
    _send(j.toJS);
  }

  void _create() => showCreate(context, (it) {
        if (it.url != null) return Native.open(it.url!);
        final m = it.modal!;
        Native.push(m.startsWith('posts/publisher') ? const ComposePage() : m.startsWith('posts/story') ? const StoryCompose() : m.startsWith('posts/product') ? const SellPage() : FormPage(modal: m));
      });

  /// The same words the website sends to the app, sample amounts.
  void _menu() => showAppMenu(context, open: Native.open, dark: _dark, onDark: () => _dark.value = !_dark.value, links: const [
        MenuLink('You', Icons.person_outline, '${AppConfig.site}/you'), MenuLink('Membership : Silver', Icons.person_outline, '${AppConfig.site}/settings/membership'), MenuLink('Creator Studio', Icons.insights_outlined, '${AppConfig.site}/statistics'), MenuLink('Wallet : ₱500.00', Icons.account_balance_wallet_outlined, '${AppConfig.site}/wallet'),
        MenuLink('support Support Center', Icons.support_agent, '${AppConfig.site}/support'), MenuLink('Badge Store', Icons.verified_outlined, '${AppConfig.site}/badge-store'), MenuLink('Settings', Icons.settings_outlined, '${AppConfig.site}/settings'),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget unread(Widget icon) => ValueListenableBuilder<Json>(valueListenable: Native.counts, builder: (_, n, __) => Badge.count(count: n['messages'] as int? ?? 0, isLabelVisible: (n['messages'] as int? ?? 0) > 0, child: icon));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) { if (!did) _layer.currentState?.back(); },
      child: Scaffold(
        backgroundColor: c.surface,
        body: SafeArea(bottom: false, child: Stack(fit: StackFit.expand, children: [Positioned.fill(child: NativeLayer(key: _layer, visible: true, tab: _tab, onAvailable: (_) {})), const TalkOverlay()])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: const [0, 1, 3][_tab],
          height: 64,
          backgroundColor: c.surface,
          indicatorColor: AppConfig.brand.withValues(alpha: .12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) {
            if (i == 2) return _create();
            if (i == 4) return _menu();
            final t = i == 3 ? 2 : i;
            if (_tab == t) { _layer.currentState?.again(t); return; }
            _layer.currentState?.root();
            setState(() => _tab = t);
          },
          destinations: [
            NavigationDestination(icon: Icon(tabs[0].icon), selectedIcon: Icon(tabs[0].iconOn, color: c.primary), label: tabs[0].label),
            NavigationDestination(icon: Icon(tabs[1].icon), selectedIcon: Icon(tabs[1].iconOn, color: c.primary), label: tabs[1].label),
            NavigationDestination(icon: Container(width: 46, height: 34, decoration: BoxDecoration(color: AppConfig.brand, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.add, color: Colors.white, size: 26)), label: 'Create'),
            NavigationDestination(icon: unread(Icon(tabs[2].icon)), selectedIcon: unread(Icon(tabs[2].iconOn, color: c.primary)), label: tabs[2].label),
            const NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
          ],
        ),
      ),
    );
  }
}
