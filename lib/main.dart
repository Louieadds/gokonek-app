import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io' show Directory, File, Platform;
import 'dart:typed_data';

import 'package:app_links/app_links.dart';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

import 'config.dart';
import 'incoming_call.dart';
import 'native_call.dart';
import 'rtc_agora.dart';
import 'scanner.dart';
import 'native/api.dart';
import 'native/compose.dart';
import 'native/day.dart';
import 'native/explore.dart';
import 'native/look.dart';
import 'native/form.dart';
import 'native/layer.dart';
import 'native/rtc.dart';
import 'native/talk.dart';
import 'store_rules.dart';
import 'updater.dart';
import 'web_tweaks.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) FlutterForegroundTask.initCommunicationPort();
  // Push: Android uses the Firebase ids in config.dart. iPhone push turns on once the iOS app is added in Firebase
  // and the Apple push key is uploaded there (see AppConfig.firebaseIos); until then the iPhone app simply runs without push.
  if (Platform.isAndroid || AppConfig.iosPush) {
    try {
      await Firebase.initializeApp(options: Platform.isIOS ? AppConfig.firebaseIos : AppConfig.firebase);
      FirebaseMessaging.onBackgroundMessage(gkBackgroundMessage);
    } catch (_) {/* the app still works without push */}
  }
  _systemBars(false);
  runApp(const GoKonekApp());
}

/// Follows gokonek.com's own Night Mode, so the app's bars match the page.
final darkMode = ValueNotifier<bool>(false);
const _nightBg = Color(0xFF16181C);

void _systemBars(bool dark) {
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: dark ? _nightBg : Colors.white,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: dark ? _nightBg : Colors.white,
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  ));
}

class GoKonekApp extends StatelessWidget {
  const GoKonekApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkMode,
      builder: (context, dark, _) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: gkTheme(false),
        darkTheme: gkTheme(true),
        home: const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  InAppWebViewController? _web;
  late final PullToRefreshController _refresh;
  double _progress = 0;
  bool _offline = false;
  int _tab = 0;
  DateTime? _lastBack;
  final _links = AppLinks();
  StreamSubscription<Uri>? _linkSub;
  AppLifecycleListener? _life;
  DateTime? _hiddenAt;
  String? _pendingCode;
  String? _pendingModal;          // a create window to open once the home page has loaded
  List<MenuLink> _memberMenu = [];  // the member's own gokonek.com menu, sent by the page
  bool _signedIn = false;
  bool _immersive = false;          // Reels: full screen, no bottom menu, no pull-to-refresh
  bool _pushReady = false;
  String? _pushUser;
  String? _pushToken;
  String? _pendingPush;
  static const _shareChannel = MethodChannel('gokonek/share');
  List<Map> _shared = [];           // pictures shared from the phone's gallery, waiting for the post window
  bool _sharing = false;
  bool _shareTriedHome = false;
  bool _pageReady = false;
  bool _callService = false;
  bool _inCall = false;
  final NativeCall _call = NativeCall();
  Timer? _callBeat;
  final _layerKey = GlobalKey<NativeLayerState>();
  bool _nativeOk = false;           // gokonek.com allows the native screens for this member
  bool _native = true;              // a native screen was opened last (false: a web page)
  int _nativeTab = 0;               // 0 Home, 1 Reels, 2 Messages (same order as tabs[])
  String? _webEntry;                // the page a native screen opened; Back from it returns to that screen
  bool _webWindow = false;          // the page has a window open (create post, a ringing call...): it must be seen
  bool get _showNative => _nativeOk && _native && !_webWindow && !(_inCall && !_call.active);
  OverlayEntry? _banner;
  Timer? _bannerTimer;

  /// Pages that scroll inside themselves; pull-to-refresh would steal their swipes.
  static const _noPullPaths = ['/reels', '/messages', '/live', '/stories', '/watch'];

  /// tabs[] index -> bottom bar index (2 is Create, 4 is Menu)
  static const _barOf = [0, 1, 3];

  @override
  void initState() {
    super.initState();
    _ringEvents();
    Native.open = _openFromNative;
    Native.openWeb = (u) => _openFromNative(u, web: true);
    Rtc.make = AgoraRtc.new;
    Rtc.allow = AgoraRtc.ask;
    Rtc.hold = _callSvc;
    Rtc.inCall = () => _inCall || _call.active;
    Native.scanner = (seen) => TicketScanner(seen);
    Native.create = (i) => _create(createItems[i]);
    Native.call = (uid, name, avatar, video) async {
      if (_blockedByCall()) return;
      // the website's own call button, pressed for the member: its rules (friends, blocked, paid calls) apply
      final ok = await _web?.evaluateJavascript(source: "(function(){if(!window.jQuery||typeof chat_calling_process==='undefined')return false;var b=jQuery('<span class=\"js_chat-call-start\" style=\"display:none\">').data({type:${jsonEncode(video ? 'video' : 'audio')},uid:$uid,name:${jsonEncode(name)},picture:${jsonEncode(avatar)}}).appendTo('body');b.trigger('click');b.remove();return true;})()");
      if (ok != true && mounted) { _say('Opening the chat. Tap the call button there.'); _open('${AppConfig.site}/messages', web: true); }
    };
    Native.goTab = (t) => setState(() { _native = true; _nativeTab = t; _layerKey.currentState?.root(); });
    Native.pageValue = (js) async => '${await _web?.evaluateJavascript(source: js) ?? ''}';
    // Ask once for camera and photos so "add photo" can offer the camera as well as the gallery.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // iPhone asks for camera/photos the moment they are used (Apple's rule), so only Android asks up front.
      if (!Platform.isAndroid) return;
      await [Permission.camera, Permission.photos].request();
      // a newer version? offer it inside the app (Google Play's update screen; the beta downloads from GitHub)
      Future.delayed(const Duration(seconds: 4), () { if (mounted) Updater.check(context, canInterrupt: _canInterrupt); });
    });
    // Phones keep the app open for days: look again when it comes back after a long time away
    // (not after a short trip to the gallery or camera, which would cut a post being written).
    _life = AppLifecycleListener(
      onHide: () => _hiddenAt = DateTime.now(),
      onResume: () {
        final h = _hiddenAt;
        _hiddenAt = null;
        if (h == null || DateTime.now().difference(h) < const Duration(minutes: 30)) return;
        Future.delayed(const Duration(seconds: 3), () { if (mounted) Updater.check(context, canInterrupt: _canInterrupt); });
      },
    );
    // Coming back from social sign-in in the browser: gokonekapp://login?t=CODE
    _linkSub = _links.uriLinkStream.listen(_onDeepLink);
    _links.getInitialLink().then((u) { if (u != null) _onDeepLink(u); });
    // Pictures shared to GoKonek from the gallery or another app (Android)
    if (Platform.isAndroid) {
      _shareChannel.setMethodCallHandler((call) async { if (call.method == 'shared') _takeShare(); });
      _takeShare();
    }
    _refresh = PullToRefreshController(
      settings: PullToRefreshSettings(color: AppConfig.brand),
      onRefresh: () async {
        if (_offline) {
          _retry();
        } else {
          if (!_inCall) {
            if (await _duringUpload(WebTweaks.reloadDuringUpload)) {
              _refresh.endRefreshing();
            } else {
              await _web?.reload();
            }
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _life?.dispose();
    super.dispose();
  }

  /// False while a call, a shared picture or a video upload is going on: an update would cut it.
  Future<bool> _canInterrupt() async {
    if (_inCall || _call.active || _sharing || _shared.isNotEmpty) return false;
    final until = _autoAnswerUntil; // a call was just answered and is still connecting
    if (until != null && DateTime.now().isBefore(until)) return false;
    try {
      final up = await _web?.evaluateJavascript(source: WebTweaks.uploading).timeout(const Duration(seconds: 3));
      return up != true;
    } catch (_) {
      return true;
    }
  }

  void _onDeepLink(Uri u) {
    if (u.scheme != AppConfig.deepLinkScheme || u.host != 'login') return;
    if (Platform.isIOS) closeInAppWebView().catchError((_) {});
    final code = u.queryParameters['t'] ?? '';
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(code)) return;
    if (_web == null) {
      _pendingCode = code;
    } else {
      _finishSignIn(code);
    }
  }

  /// Collects the shared pictures from Android, then opens the post window with them.
  Future<void> _takeShare() async {
    try {
      final r = await _shareChannel.invokeMapMethod<String, dynamic>('take');
      final files = (r?['files'] as List? ?? []).whereType<Map>().toList();
      if ((r?['skipped'] as int? ?? 0) > 0) _say('Some pictures could not be added (up to 10 pictures, 30 MB each).');
      if (files.isEmpty) return;
      if (!_sharing) _dropShared(); // while sending, the old ones are still being read
      _shared = files;
      _shareTriedHome = false;
      await _deliverShare();
    } catch (_) {/* nothing was shared */}
  }

  void _dropShared() {
    for (final f in _shared) { File('${f['path']}').delete().ignore(); }
    _shared = [];
  }

  /// Hands the pictures to gokonek.com's own post window. Needs a signed-in gokonek.com page; otherwise they wait for one.
  Future<void> _deliverShare() async {
    final web = _web;
    if (_shared.isEmpty || _sharing || web == null || !_pageReady) return; // onLoadStop tries again
    if (_blockedByCall()) return;
    _sharing = true;
    var goHome = false;
    var again = false; // another picture was shared while this one was being added
    try {
      var ok = false;
      for (var i = 0; i < 12 && !ok; i++) {
        ok = await web.evaluateJavascript(source: WebTweaks.share('ready()')) == true;
        if (!ok) await Future.delayed(const Duration(milliseconds: 500));
      }
      if (!ok) {
        // a page without the post window (GoAuto, a call...) -> the feed; still none there means signed out
        if (!_shareTriedHome) {
          _shareTriedHome = true;
          goHome = true;
        } else {
          _say('Sign in to GoKonek to post your picture.');
        }
        return;
      }
      final files = _shared;
      if (await web.evaluateJavascript(source: WebTweaks.share('start()')) != true) return;
      const step = 300 * 1024; // divisible by 3, so every piece is complete base64
      for (var i = 0; i < files.length; i++) {
        final bytes = await File('${files[i]['path']}').readAsBytes();
        for (var at = 0; at < bytes.length; at += step) {
          final end = at + step < bytes.length ? at + step : bytes.length;
          final piece = base64Encode(Uint8List.sublistView(bytes, at, end));
          if (await web.evaluateJavascript(source: WebTweaks.share("add($i,'${files[i]['type']}','$piece')")) != true) return; // the page changed: next page tries again
        }
      }
      if (await web.evaluateJavascript(source: WebTweaks.share('open()')) == true) {
        if (identical(files, _shared)) {
          _dropShared();
        } else {
          again = true;
        }
      }
    } catch (_) {
      _dropShared();
      _say('The picture could not be added. Please try again.');
    } finally {
      _sharing = false;
      if (goHome) _open(tabs[0].url, web: true);
    }
    if (again) _deliverShare();
  }

  /// Sends the one-time code as POST (never in a URL); the page sets the normal gokonek.com session and opens the home page.
  Future<void> _finishSignIn(String code) async {
    setState(() { _offline = false; _tab = 0; });
    await _web?.postUrl(url: WebUri(AppConfig.appLoginPage), postData: Uint8List.fromList(utf8.encode('t=$code')));
  }

  /// gokonek.com/connect/google (or facebook...) cannot run inside the app, so it runs in the phone's browser.
  Future<bool> _socialSignIn(Uri u) async {
    final seg = u.pathSegments;
    if (!_inside(u) || seg.length < 2 || seg[0] != 'connect') return false;
    final provider = seg[1].replaceAll(RegExp(r'[^a-z]'), '');
    final page = Uri.parse('${AppConfig.appLoginPage}?p=$provider');
    if (Platform.isIOS) {
      try { await launchUrl(page, mode: LaunchMode.inAppBrowserView); } catch (_) { await _external(page); }
    } else {
      await _external(page);
    }
    return true;
  }

  bool _inside(Uri u) => (u.scheme == 'https' || u.scheme == 'http') && AppConfig.insideHosts.contains(u.host);

  void _syncTab(Uri? u) {
    if (u == null || !_inside(u)) return;
    var i = -1; // nothing lit for module pages; Home for the feed
    if (u.path == '/' || u.path.isEmpty) i = 0;
    for (var t = 0; t < tabs.length; t++) {
      if (tabs[t].match.any((p) => u.path.startsWith(p))) i = _barOf[t];
    }
    final imm = u.path.startsWith('/reels');
    if (i != _tab || imm != _immersive) setState(() { _tab = i; _immersive = imm; });
    _refresh.setEnabled(!_noPullPaths.any((p) => u.path.startsWith(p)));
  }

  /// A video on a web page must not go on playing behind a native screen.
  void _quietPage() {
    if (!_inCall) _site("document.querySelectorAll('video,audio').forEach(function(v){try{v.pause()}catch(e){}});");
  }

  /// The page went to the feed by itself (logo tapped, signed in, posted): show the native Home.
  void _webHome(Uri? u) {
    if (!_nativeOk || _native || u == null || !_inside(u) || (u.path.isNotEmpty && u.path != '/') || _pendingModal != null || _sharing || _shared.isNotEmpty) return;
    _webEntry = null;
    _quietPage();
    setState(() { _native = true; _nativeTab = 0; });
  }

  /// Push notifications (Firebase Cloud Messaging, no cost): ask once, then link this phone to the signed-in member.
  void _onUser(Map j) {
    final uid = j['user_id'];
    _layerKey.currentState?.userChanged(uid is int ? uid : int.tryParse('$uid'));
    final on = (j['push'] ?? '').toString() == 'fcm';
    if (Firebase.apps.isEmpty) return;
    if (!_pushReady) {
      _pushReady = true;
      final fm = FirebaseMessaging.instance;
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openPush(m.data['url']));
      fm.getInitialMessage().then((m) { if (m != null) _openPush(m.data['url']); });
      FirebaseMessaging.onMessage.listen((m) async {
        final kind = '${m.data['kind']}';
        if (kind == 'call_end') { gkBackgroundMessage(m); return; }
        if (kind == 'call') {
          // The app is still open behind the lock screen or in the background: the page cannot ring there,
          // so show the ringing screen. When the member is looking at the app, the page's own Answer shows.
          // ignore: avoid_print
          print('GKCALL push in app, state=${WidgetsBinding.instance.lifecycleState} native=${_call.active}');
          // Always ring from the push: the page behind a lock screen cannot be trusted to ring.
          if (!_call.active) await showIncomingCall(m.data);
          return;
        }
        final n = m.notification;
        if (n == null || !mounted) return;
        // already looking at that chat or page: no banner needed
        final here = (await _web?.getUrl())?.toString() ?? '';
        final url = (m.data['url'] ?? '').toString();
        if (url.isNotEmpty && !_showNative && here.split('#').first == url) return;
        if (_showNative && Native.front.value == -1 && Native.chatOpen != null && Uri.tryParse(url)?.path == '/messages/${Native.chatOpen}') return;
        _showTopBanner(n.title ?? '', n.body ?? '', url);
      });
      fm.onTokenRefresh.listen((t) { _pushToken = t; if (_pushUser != null) _sendToken('token', t); });
    }
    if (!on) return;
    if (uid != null) _askFullScreenCalls();
    if (uid != null && uid.toString() != _pushUser) {
      _pushUser = uid.toString();
      () async {
        try {
          await FirebaseMessaging.instance.requestPermission();
          _pushToken ??= await FirebaseMessaging.instance.getToken();
          if (_pushToken != null) _sendToken('token', _pushToken!);
        } catch (_) {}
      }();
    } else if (uid == null && _pushUser != null) {
      _pushUser = null;
      if (_pushToken != null) _sendToken('forget', _pushToken!);
    }
  }


  /// A message that arrives while the app is open: a small card at the top (like Messenger), never over the chat box.
  void _showTopBanner(String title, String body, String url) {
    _hideTopBanner();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final cs = Theme.of(context).colorScheme;
    _banner = OverlayEntry(builder: (ctx) => Positioned(
      left: 10, right: 10, top: MediaQuery.of(ctx).padding.top + 8,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: -1, end: 0),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        builder: (_, v, child) => Transform.translate(offset: Offset(0, v * 90), child: child),
        child: Dismissible(
          key: const ValueKey('gk-banner'),
          direction: DismissDirection.up,
          onDismissed: (_) => _hideTopBanner(),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(16),
            color: cs.surfaceContainerHigh,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () { _hideTopBanner(); _openPush(url); },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                child: Row(children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(color: AppConfig.brand.withValues(alpha: .12), shape: BoxShape.circle),
                    child: const Icon(Icons.notifications_active_outlined, color: AppConfig.brand, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (title.isNotEmpty) Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    if (body.isNotEmpty) Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                  ])),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    overlay.insert(_banner!);
    _bannerTimer = Timer(const Duration(seconds: 4), _hideTopBanner);
  }

  void _hideTopBanner() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    _banner?.remove();
    _banner = null;
  }

  /// Tell gokonek.com which phone belongs to the signed-in member (same cookies as the page).
  void _sendToken(String action, String token) {
    final body = jsonEncode('action=$action&token=${Uri.encodeQueryComponent(token)}');
    _web?.evaluateJavascript(source:
        "fetch('/gkapp/app.php',{method:'POST',credentials:'same-origin',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:$body}).catch(function(){});");
  }

  DateTime? _autoAnswerUntil;

  bool _askedFullScreen = false;

  /// Android only shows the full-screen ringing screen on a locked phone if the member allows it once.
  Future<void> _askFullScreenCalls() async {
    if (_askedFullScreen || !mounted || !Platform.isAndroid) return;
    _askedFullScreen = true;
    try {
      final ok = await FlutterCallkitIncoming.canUseFullScreenIntent();
      if (ok == true) return;
      final seen = await FlutterForegroundTask.getData<String>(key: 'gk_fsi_asked');
      if (seen == '1' || !mounted) return;
      await FlutterForegroundTask.saveData(key: 'gk_fsi_asked', value: '1');
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Show calls on the lock screen'),
          content: const Text('To see who is calling when your phone is locked, allow full-screen notifications for GoKonek on the next screen.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Allow')),
          ],
        ),
      );
      if (go == true) await FlutterCallkitIncoming.requestFullIntentPermission();
    } catch (_) {/* older Android: nothing to ask */}
  }

  /// Answer was tapped on the ringing screen: open the app and press the page's own Answer for the member.
  void _ringEvents() {
    FlutterCallkitIncoming.onEvent.listen((e) {
      if (e == null) return;
      final body = e.body is Map ? e.body as Map : const {};
      final extra = body['extra'] is Map ? body['extra'] as Map : const {};
      final id = '${extra['call_id'] ?? ''}';
      if (e.event == Event.actionCallAccept) {
        _answerFromRing();
      } else if (e.event == Event.actionCallDecline && id.isNotEmpty && RegExp(r'^\d+$').hasMatch(id)) {
        _site("fetch('/includes/ajax/chat/call.php',{method:'POST',credentials:'same-origin',headers:$_hdr,body:'do=decline_call&id=$id'}).catch(function(){});");
      }
    });
    // opened by tapping Answer while the app was closed
    FlutterCallkitIncoming.activeCalls().then((calls) {
      if (calls is List && calls.any((c) => c is Map && (c['isAccepted'] == true || c['accepted'] == true))) _answerFromRing();
    }).catchError((_) {});
  }

  static const String _answerJs = "(function(){if(window.__gkAns)return;window.__gkAns=1;var n=0;var t=setInterval(function(){n++;"
      "var b=document.querySelector('#modal .js_chat-call-answer, #modal [class*=call-answer]');"
      "if(b&&window.jQuery&&jQuery('#modal').hasClass('show')){clearInterval(t);window.__gkAns=0;b.click();}"
      "else if(n>60){clearInterval(t);window.__gkAns=0;}},500);})();";

  void _answerFromRing() {
    final now = DateTime.now();
    final prev = _autoAnswerUntil;
    if (prev != null && prev.difference(now).inSeconds > 35) return; // same tap reported twice
    _autoAnswerUntil = now.add(const Duration(seconds: 40));
    FlutterCallkitIncoming.endAllCalls();
    // A page that sat behind the lock screen has stopped checking for calls: load it fresh, then answer.
    _web?.reload();
  }

  void _openPush(dynamic url) {
    if (url is! String) return;
    final u = Uri.tryParse(url);
    if (u == null || u.scheme != 'https' || !_inside(u)) return;
    if (_web == null) { _pendingPush = url; return; }
    _open(url);
  }

  /// Switches gokonek.com's own Night Mode (saved on the member's account), the app follows the page.
  Future<void> _toggleDark() async {
    final want = !darkMode.value;
    darkMode.value = want; // feel instant
    _systemBars(want);
    await _web?.evaluateJavascript(source: WebTweaks.toggleNight(want));
  }

  void _onTheme(bool dark) {
    if (dark == darkMode.value) return;
    darkMode.value = dark;
    _systemBars(dark);
  }

  /// While a call is connected, Android keeps the app alive in the background (a small "call in progress"
  /// notice), so the call goes on when you switch apps or pick a photo.
  /// Opening another page would drop the call, so the app's own buttons wait until the call is ended.
  bool _blockedByCall() {
    if (!_inCall) return false;
    _showTopBanner('You are in a call', 'Tap End on the call first to open another page.', '');
    return true;
  }

  /// A call handled by the web page: leaving the page would drop it, so the app's buttons wait.
  Future<void> _onCall(bool on, bool video) async {
    if (_call.active) return; // the app itself holds the call: pages are free to change
    _inCall = on;
    _refresh.setEnabled(!on && !_immersive);
    await _callSvc(on, video);
  }

  /// Run a JavaScript snippet that talks to gokonek.com with the member's own session.
  Future<void> _site(String js) async {
    try {
      await _web?.evaluateJavascript(source: js);
    } catch (_) {}
  }

  static const _hdr = "{'X-Requested-With':'XMLHttpRequest','Content-Type':'application/x-www-form-urlencoded'}";

  /// The web page hands a connected call over to the app.
  Future<void> _nativeCallStart(Map m) async {
    if (_call.active) return;
    Talk.now.end();
    await Rtc.now?.close(); // the call takes the microphone: a live or room ends
    FlutterCallkitIncoming.endAllCalls(); // the ringing screen is done once the call itself starts
    final id = int.tryParse('${m['callId']}') ?? 0;
    final uid = int.tryParse('${m['uid']}') ?? 0;
    final video = m['video'] == true;
    _inCall = false;
    await _callSvc(true, video);
    _call.onEnded = (callId, secs) {
      _callBeat?.cancel();
      _callBeat = null;
      _callSvc(false, false);
      _site("(function(){var h=$_hdr;"
          "fetch('/gkapp/app.php',{method:'POST',credentials:'same-origin',headers:h,body:'action=callend&id=$callId&secs=$secs'})"
          ".catch(function(){}).then(function(){return fetch('/includes/ajax/chat/call.php',{method:'POST',credentials:'same-origin',headers:h,body:'do=decline_call&id=$callId'});})"
          ".catch(function(){}).then(function(){try{window.__gkNativeCall=0;if(typeof chat_incall_process!=='undefined')chat_incall_process=false;"
          "if(/^\\/messages/.test(location.pathname))location.reload();}catch(e){}});})();");
    };
    _callBeat?.cancel();
    _callBeat = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!_call.active) return;
      _site("fetch('/includes/ajax/chat/call.php',{method:'POST',credentials:'same-origin',headers:$_hdr,body:'do=update_call&id=$id'}).catch(function(){});");
    });
    await _call.start(
      appId: '${m['appId']}',
      token: '${m['token']}',
      room: '${m['room']}',
      uid: uid,
      video: video,
      callId: id,
      name: '${m['name'] ?? ''}',
    );
  }

  /// Keeps Android from pausing the app during a call (a small "call in progress" notice).
  Future<void> _callSvc(bool on, bool video) async {
    if (!Platform.isAndroid) return; // iPhone keeps calls alive through its background audio mode instead
    try {
      if (on && !_callService) {
        if (!await Permission.microphone.isGranted) return;
        final types = [ForegroundServiceTypes.microphone];
        if (video && await Permission.camera.isGranted) types.add(ForegroundServiceTypes.camera);
        FlutterForegroundTask.init(
          androidNotificationOptions: AndroidNotificationOptions(
            channelId: 'gokonek_call',
            channelName: 'Ongoing call',
            channelImportance: NotificationChannelImportance.LOW,
            priority: NotificationPriority.LOW,
          ),
          iosNotificationOptions: const IOSNotificationOptions(),
          foregroundTaskOptions: ForegroundTaskOptions(
            eventAction: ForegroundTaskEventAction.nothing(),
            allowWakeLock: true,
            allowWifiLock: true,
          ),
        );
        _callService = true;
        await FlutterForegroundTask.startService(
          serviceId: 4100,
          serviceTypes: types,
          notificationTitle: 'GoKonek call in progress',
          notificationText: 'Tap to go back to the call',
        );
      } else if (!on && _callService) {
        _callService = false;
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {
      _callService = false;
    }
  }

  /// Test builds only: the screenshot robot writes the page to open in the app's Documents/gk_start.txt.
  static String? _robotStart() {
    try {
      // the app's own folder: <container>/tmp is Directory.systemTemp, Documents sits beside it
      final f = File('${Directory.systemTemp.parent.path}/Documents/gk_start.txt');
      if (f.existsSync()) return f.readAsStringSync().trim();
    } catch (_) {}
    return null;
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
  }

  Future<void> _open(String url, {bool web = false}) async {
    if (_blockedByCall()) return;
    final target = Uri.tryParse(url);
    if (target != null && StoreRules.isBlocked(target)) return _say(StoreRules.notice);
    final until = _autoAnswerUntil; // a call being answered needs its web page
    if (_nativeOk && !web && target != null && _inside(target) && !(until != null && DateTime.now().isBefore(until)) && NativeLayerState.show(target)) {
      setState(() => _native = true);
      return;
    }
    if (_nativeOk) {
      if (_native) _webEntry = target?.path;
      setState(() { _native = false; _tab = -1; }); // show the page while it loads
    }
    setState(() => _offline = false);
    // a video is still uploading: open the page on top of it, so the upload goes on
    if (target != null && target.path != '/signout' && await _duringUpload(WebTweaks.openDuringUpload(url))) return;
    await _web?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  /// True when gokonek.com is uploading a My Day, reel or video and took care of the step itself.
  Future<bool> _duringUpload(String js) async {
    try {
      return await _web?.evaluateJavascript(source: js) == true;
    } catch (_) {
      return false;
    }
  }

  void _retry() async {
    setState(() => _offline = false);
    final cur = await _web?.getUrl();
    await _web?.loadUrl(urlRequest: URLRequest(url: cur ?? WebUri(tabs[0].url)));
  }

  Future<void> _external(Uri u) async {
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _onBack() async {
    if (_call.active && !_call.minimized) return _call.setMinimized(true);
    if (Talk.now.on && !Talk.now.small) { if (Talk.now.kind == 'ring') { Talk.now.decline(); } else { Talk.now.toggleSmall(true); } return; }
    if (_blockedByCall()) return;
    final web = _web;
    if (_showNative) {
      if (_layerKey.currentState?.back() == true) return;
      if (_nativeTab != 0) return setState(() => _nativeTab = 0);
      return _exit();
    }
    if (_nativeOk && !_webWindow && _webEntry != null) {
      final at = (await web?.getUrl())?.path;
      if (at == null || at == _webEntry || !(await web!.canGoBack())) {
        _webEntry = null;
        _quietPage();
        if (mounted) setState(() => _native = true); // the native screen is still as it was left
        return;
      }
    }
    if (web != null && await web.canGoBack()) {
      await web.goBack();
      return;
    }
    _exit();
  }

  void _exit() {
    final now = DateTime.now();
    if (_lastBack == null || now.difference(_lastBack!) > const Duration(seconds: 2)) {
      _lastBack = now;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
      return;
    }
    SystemNavigator.pop();
  }

  /// A tap in a native screen: gokonek.com pages open in the app right away, other websites in the browser.
  void _openFromNative(String url, {bool web = false}) {
    final u = Uri.tryParse(url);
    if (u == null) return;
    if (!_inside(u)) { if (const {'https', 'http', 'tel', 'mailto', 'sms', 'geo', 'viber', 'whatsapp'}.contains(u.scheme)) _external(u); return; }
    _open(url, web: web);
  }

  Future<void> _create(CreateItem it) async {
    if (_blockedByCall()) return;
    if (it.url != null) return _open(it.url!);
    if (_nativeOk) {
      final m = it.modal!;
      final w = m.startsWith('posts/publisher') ? const ComposePage() : m.startsWith('posts/story') ? const StoryCompose() : m.startsWith('posts/product') ? const SellPage() : m.contains('type=event') ? null : FormPage(modal: m);
      if (w == null) return _open('${AppConfig.site}/goevents/create', web: true);
      setState(() => _native = true);
      if (await Native.push(w) == true) _layerKey.currentState?.refreshHome();
      return;
    }
    final ok = await _web?.evaluateJavascript(source: WebTweaks.openModal(it.modal!));
    if (ok != true) {
      // not on a gokonek.com page with the create windows (for example GoAuto): open the feed first
      _pendingModal = it.modal;
      await _open(tabs[0].url, web: true);
    }
  }

  void _createSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Create', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final it in createItems)
                  _Tile(icon: it.icon, label: it.label, color: AppConfig.brand, onTap: () {
                    Navigator.pop(ctx);
                    _create(it);
                  }),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  void _menu() {
    SiteMenu.load();
    final links = (_memberMenu.isNotEmpty ? _memberMenu : menuLinks)
        .where((l) => !StoreRules.isBlocked(Uri.tryParse(l.url) ?? Uri())).toList();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        maxChildSize: .95,
        builder: (ctx, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          for (final g in SiteMenu.groups.entries) ...[
          Text(g.key, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final m in g.value)
                _Tile(icon: m.icon, label: m.label, color: Look.on(ctx, m.color), onTap: () {
                  Navigator.pop(ctx);
                  _open(m.url);
                }),
            ],
          ),
          const SizedBox(height: 18),
          ],
          const Text('My account', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          for (final l in links)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(l.icon),
              title: Text(l.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () {
                Navigator.pop(ctx);
                _open(l.url);
              },
            ),
          if (!links.any((l) => l.url.contains('/settings')))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () {
                Navigator.pop(ctx);
                _open('${AppConfig.site}/settings');
              },
            ),
          ValueListenableBuilder<bool>(
            valueListenable: darkMode,
            builder: (_, dark, __) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(dark ? Icons.dark_mode : Icons.dark_mode_outlined),
              title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w600)),
              value: dark,
              onChanged: (_) => _toggleDark(),
            ),
          ),
          const Divider(),
          if (Platform.isAndroid) ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.system_update_outlined),
            title: const Text('Check for updates'),
            onTap: () {
              Navigator.pop(ctx);
              Updater.check(context, quiet: false, canInterrupt: _canInterrupt);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.refresh),
            title: const Text('Reload page'),
            onTap: () {
              Navigator.pop(ctx);
              if (!_blockedByCall()) _web?.reload();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.open_in_browser),
            title: const Text('Open this page in the browser'),
            onTap: () async {
              Navigator.pop(ctx);
              final u = await _web?.getUrl();
              if (u != null) _external(u);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy policy'),
            onTap: () {
              Navigator.pop(ctx);
              _open('${AppConfig.site}/static/privacy');
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.support_agent),
            title: const Text('Help and contact'),
            onTap: () {
              Navigator.pop(ctx);
              _open('${AppConfig.site}/contacts');
            },
          ),
          // App Store rule 5.1.1(v): members can delete their account from inside the app (gokonek.com's own page)
          if (_signedIn)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_remove_outlined, color: Colors.redAccent),
              title: const Text('Delete my account', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(ctx);
                _open('${AppConfig.site}/settings/delete');
              },
            ),
          if (_signedIn)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text('Sign out', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(ctx);
                _open('${AppConfig.site}/signout');
              },
            ),
        ]),
      ),
    );
  }

  static IconData _iconFor(String label) {
    final l = label.toLowerCase();
    if (l.contains('wallet')) return Icons.account_balance_wallet_outlined;
    if (l.contains('pro') || l.contains('package')) return Icons.workspace_premium_outlined;
    if (l.contains('studio') || l.contains('statistic')) return Icons.insights_outlined;
    if (l.contains('support')) return Icons.support_agent;
    if (l.contains('service')) return Icons.handyman_outlined;
    if (l.contains('badge')) return Icons.verified_outlined;
    if (l.contains('setting')) return Icons.settings_outlined;
    if (l.contains('admin')) return Icons.admin_panel_settings_outlined;
    if (l.contains('saved') || l.contains('bookmark')) return Icons.bookmark_border;
    if (l.contains('friend') || l.contains('people')) return Icons.group_outlined;
    if (l.contains('market') || l.contains('product')) return Icons.shopping_bag_outlined;
    if (l.contains('page')) return Icons.flag_outlined;
    if (l.contains('group')) return Icons.groups_outlined;
    if (l.contains('event')) return Icons.event_outlined;
    if (l.contains('blog')) return Icons.article_outlined;
    if (l.contains('game')) return Icons.sports_esports_outlined;
    if (l.contains('night') || l.contains('dark')) return Icons.dark_mode_outlined;
    return Icons.person_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(child: _shell(context)),
      const TalkOverlay(),
      NativeCallOverlay(call: _call),
    ]);
  }

  Widget _unread(Widget icon) => ValueListenableBuilder<Json>(
        valueListenable: Native.counts,
        builder: (_, n, __) => Badge.count(count: n['messages'] as int? ?? 0, isLabelVisible: (n['messages'] as int? ?? 0) > 0, child: icon),
      );

  Widget _shell(BuildContext context) {
    final bar = _showNative ? _barOf[_nativeTab] : _tab; // what the bottom bar lights up
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          bottom: false,
          child: Stack(children: [
            InAppWebView(
              // test builds only: the screenshot robot can start on any page (GK_START=https://gokonek.com/goauto/)
              initialUrlRequest: URLRequest(url: WebUri(kDebugMode ? (_robotStart() ?? tabs[0].url) : tabs[0].url)),
              initialUserScripts: UnmodifiableListView<UserScript>([
                UserScript(source: WebTweaks.atStart, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
                UserScript(source: WebTweaks.atEnd, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END),
                if (StoreRules.active) UserScript(source: WebTweaks.style('gk-store-style', StoreRules.css), injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
              ]),
              pullToRefreshController: _refresh,
              initialSettings: InAppWebViewSettings(
                applicationNameForUserAgent: Platform.isIOS ? '${AppConfig.userAgentTag} GoKonekIOS' : AppConfig.userAgentTag,
                useShouldOverrideUrlLoading: true,
                mediaPlaybackRequiresUserGesture: false,
                allowsInlineMediaPlayback: true,
                geolocationEnabled: true,
                supportZoom: false,
                thirdPartyCookiesEnabled: true,
                domStorageEnabled: true,
                databaseEnabled: true,
                cacheEnabled: true,
                supportMultipleWindows: false,
                javaScriptCanOpenWindowsAutomatically: true,
                allowFileAccess: true,
                allowContentAccess: true,
                useHybridComposition: true,
              ),
              onWebViewCreated: (c) {
                _web = c;
                if (_pendingPush != null) { final p = _pendingPush!; _pendingPush = null; Future.delayed(const Duration(milliseconds: 600), () => _open(p)); }
                c.addJavaScriptHandler(handlerName: 'gkCallStart', callback: (args) {
                  if (args.isNotEmpty && args[0] is Map) _nativeCallStart(args[0] as Map);
                });
                c.addJavaScriptHandler(handlerName: 'gkCall', callback: (args) {
                  if (args.isNotEmpty && args[0] is Map) _onCall(args[0]['on'] == true, args[0]['video'] == true);
                });
                c.addJavaScriptHandler(handlerName: 'gkTheme', callback: (args) {
                  if (args.isNotEmpty) _onTheme(args[0] == true);
                });
                c.addJavaScriptHandler(handlerName: 'gkModal', callback: (args) {
                  final on = args.isNotEmpty && args[0] == true;
                  if (!mounted || on == _webWindow) return;
                  // a ringing call or another window of the page: nothing native may cover it
                  if (on && _nativeOk) Navigator.of(context).popUntil((r) => r.isFirst);
                  setState(() => _webWindow = on);
                  if (!on && _nativeOk) {
                    // the page behind the window was only there for the window: back to the native Home
                    if (!_native) { c.getUrl().then((u) { if (mounted && !_webWindow) _webHome(u); }); }
                    _layerKey.currentState?.refreshHome(); // perhaps something was just posted
                  }
                });
                c.addJavaScriptHandler(handlerName: 'gkUser', callback: (args) {
                  if (args.isNotEmpty && args[0] is Map) _onUser(args[0] as Map);
                });
                c.addJavaScriptHandler(handlerName: 'gkMenu', callback: (args) {
                  if (args.isEmpty || args[0] is! Map) return;
                  final m = args[0] as Map;
                  final list = <MenuLink>[];
                  for (final x in (m['links'] as List? ?? [])) {
                    if (x is Map && x['label'] is String && x['url'] is String) list.add(MenuLink(x['label'], _iconFor(x['label']), x['url']));
                  }
                  SiteMenu.take(m['site']);
                  setState(() {
                    if (list.isNotEmpty) _memberMenu = list;
                    _signedIn = m['signedIn'] == true;
                  });
                });
                final code = _pendingCode;
                if (code != null) {
                  _pendingCode = null;
                  _finishSignIn(code);
                }
              },
              onConsoleMessage: kDebugMode ? (c, m) => debugPrint('GKWEB console ${m.messageLevel}: ${m.message}') : null,
              onReceivedHttpError: kDebugMode ? (c, req, res) => debugPrint('GKWEB http ${res.statusCode} ${req.url}') : null,
              onLoadStart: (c, url) { if (kDebugMode) debugPrint('GKWEB start $url'); _pageReady = false; if (_webWindow) setState(() => _webWindow = false); _syncTab(url); _webHome(url); _onCall(false, false); /* a new page means no call */ },
              onLoadStop: (c, url) async {
                if (kDebugMode) debugPrint('GKWEB stop $url ${await c.getTitle()}');
                // screenshot robot (test builds): close the cookie notice so the page shows
                if (kDebugMode && _robotStart() != null) {
                  await c.evaluateJavascript(source: "document.querySelectorAll('button,a').forEach(function(b){if(/^\\s*Accept all\\s*\$/i.test(b.textContent||''))b.click();});");
                }
                _refresh.endRefreshing();
                _syncTab(url);
                final until = _autoAnswerUntil;
                if (until != null && DateTime.now().isBefore(until)) await c.evaluateJavascript(source: _answerJs);
                final modal = _pendingModal;
                if (modal != null) {
                  _pendingModal = null;
                  await c.evaluateJavascript(source: WebTweaks.openModal(modal));
                }
                _pageReady = true;
                _deliverShare();
              },
              onUpdateVisitedHistory: (c, url, _) => _syncTab(url),
              onProgressChanged: (c, p) {
                if (p == 100) _refresh.endRefreshing();
                setState(() => _progress = p / 100);
              },
              onReceivedError: (c, req, err) {
                if (kDebugMode) debugPrint('GKWEB error ${err.type} ${err.description} ${req.url}');
                _refresh.endRefreshing();
                if (req.isForMainFrame ?? false) {
                  final offlineTypes = [
                    WebResourceErrorType.HOST_LOOKUP,
                    WebResourceErrorType.CANNOT_CONNECT_TO_HOST,
                    WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
                    WebResourceErrorType.TIMEOUT,
                    WebResourceErrorType.NETWORK_CONNECTION_LOST,
                  ];
                  if (offlineTypes.contains(err.type)) setState(() => _offline = true);
                }
              },
              shouldOverrideUrlLoading: (c, action) async {
                final u = action.request.url;
                if (u == null) return NavigationActionPolicy.ALLOW;
                if (u.scheme == 'about' || u.scheme == 'data' || u.scheme == 'blob' || u.scheme == 'javascript') return NavigationActionPolicy.ALLOW;
                // Ads, YouTube and maps inside a page load in their own frames; on iPhone those also come through here.
                // Only a whole-page change may leave the app, otherwise an ad would throw the member out to Safari.
                if (action.isForMainFrame == false) return NavigationActionPolicy.ALLOW;
                if (await _socialSignIn(u)) return NavigationActionPolicy.CANCEL;
                if (_inside(u) && StoreRules.isBlocked(u)) {
                  _say(StoreRules.notice);
                  return NavigationActionPolicy.CANCEL;
                }
                if (_inside(u)) return NavigationActionPolicy.ALLOW;
                // tel:, mailto:, sms:, viber:, whatsapp:, maps and other websites open outside the app
                await _external(u);
                return NavigationActionPolicy.CANCEL;
              },
              onGeolocationPermissionsShowPrompt: (c, origin) async {
                final st = await Permission.locationWhenInUse.request();
                return GeolocationPermissionShowPromptResponse(origin: origin, allow: st.isGranted, retain: true);
              },
              onPermissionRequest: (c, req) async {
                final wantsCam = req.resources.contains(PermissionResourceType.CAMERA);
                final wantsMic = req.resources.contains(PermissionResourceType.MICROPHONE);
                final camOk = !wantsCam || (await Permission.camera.request()).isGranted;
                final micOk = !wantsMic || (await Permission.microphone.request()).isGranted;
                if ((!camOk || !micOk) && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Allow ${!micOk ? 'the microphone' : ''}${!micOk && !camOk ? ' and ' : ''}${!camOk ? 'the camera' : ''} for GoKonek so the other person can hear and see you.'),
                    duration: const Duration(seconds: 6),
                    action: SnackBarAction(label: 'Settings', onPressed: () => openAppSettings()),
                  ));
                }
                // only hand over what the phone really allowed, so the call does not run with a silent mic
                final ok = req.resources.where((r) =>
                    (r != PermissionResourceType.CAMERA || camOk) && (r != PermissionResourceType.MICROPHONE || micOk)).toList();
                if (ok.isEmpty) return PermissionResponse(resources: req.resources, action: PermissionResponseAction.DENY);
                return PermissionResponse(resources: ok, action: PermissionResponseAction.GRANT);
              },
              onDownloadStartRequest: (c, req) => _external(req.url),
              onEnterFullscreen: (c) => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
              onExitFullscreen: (c) => SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
            ),
            if (_progress < 1)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(value: _progress, minHeight: 2.5, color: AppConfig.brand, backgroundColor: Colors.transparent),
              ),
            if (_offline) _OfflineScreen(onRetry: _retry),
            Positioned.fill(
              child: Offstage(
                offstage: !_showNative,
                child: NativeLayer(
                  key: _layerKey,
                  visible: _showNative,
                  tab: _nativeTab,
                  onAvailable: (on) { if (mounted && on != _nativeOk) setState(() { _nativeOk = on; if (on) { _native = _tab == 0; } }); },
                ),
              ),
            ),
          ]),
        ),
        bottomNavigationBar: _immersive && !_showNative ? null : NavigationBar(
          selectedIndex: bar < 0 ? 0 : bar,
          height: 64,
          backgroundColor: Theme.of(context).colorScheme.surface,
          indicatorColor: bar < 0 ? Colors.transparent : AppConfig.brand.withValues(alpha: .12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) {
            if (_blockedByCall()) return;
            if (i == 2) return _createSheet();
            if (i == 4) return _menu();
            final t = _barOf.indexOf(i);
            if (_nativeOk) {
              if (_showNative && _nativeTab == t) { _layerKey.currentState?.again(t); return; }
              if (!_showNative) _quietPage();
              _layerKey.currentState?.root();
              setState(() { _native = true; _nativeTab = t; _webWindow = false; });
              return;
            }
            setState(() => _tab = i);
            _open(tabs[t].url);
          },
          destinations: [
            NavigationDestination(icon: Icon(tabs[0].icon, color: bar < 0 ? Theme.of(context).colorScheme.onSurface : null), selectedIcon: Icon(tabs[0].iconOn, color: bar < 0 ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.primary), label: tabs[0].label),
            NavigationDestination(icon: Icon(tabs[1].icon), selectedIcon: Icon(tabs[1].iconOn, color: Theme.of(context).colorScheme.primary), label: tabs[1].label),
            NavigationDestination(
              icon: Container(
                width: 46, height: 34,
                decoration: BoxDecoration(color: AppConfig.brand, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.add, color: Colors.white, size: 26),
              ),
              label: 'Create',
            ),
            NavigationDestination(icon: _unread(Icon(tabs[2].icon)), selectedIcon: _unread(Icon(tabs[2].iconOn, color: Theme.of(context).colorScheme.primary)), label: tabs[2].label),
            const NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
          ],
        ),
      ),
    );
  }
}

class _OfflineScreen extends StatelessWidget {
  final VoidCallback onRetry;
  const _OfflineScreen({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.wifi_off_rounded, size: 64, color: AppConfig.brand),
        const SizedBox(height: 16),
        const Text('No internet connection', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Check your Wi-Fi or mobile data, then try again.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 20),
        FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 48, height: 48,
          decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(height: 6),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
