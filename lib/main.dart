import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:app_links/app_links.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.white,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const GoKonekApp());
}

class GoKonekApp extends StatelessWidget {
  const GoKonekApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: AppConfig.brand, primary: AppConfig.brand),
        useMaterial3: true,
      ),
      home: const Shell(),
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
  String? _pendingCode;

  @override
  void initState() {
    super.initState();
    // Ask once for camera and photos so "add photo" can offer the camera as well as the gallery.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await [Permission.camera, Permission.photos].request();
    });
    // Coming back from social sign-in in the browser: gokonekapp://login?t=CODE
    _linkSub = _links.uriLinkStream.listen(_onDeepLink);
    _links.getInitialLink().then((u) { if (u != null) _onDeepLink(u); });
    _refresh = PullToRefreshController(
      settings: PullToRefreshSettings(color: AppConfig.brand),
      onRefresh: () async {
        if (_offline) {
          _retry();
        } else {
          await _web?.reload();
        }
      },
    );
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  void _onDeepLink(Uri u) {
    if (u.scheme != AppConfig.deepLinkScheme || u.host != 'login') return;
    final code = u.queryParameters['t'] ?? '';
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(code)) return;
    if (_web == null) {
      _pendingCode = code;
    } else {
      _finishSignIn(code);
    }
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
    await _external(Uri.parse('${AppConfig.appLoginPage}?p=$provider'));
    return true;
  }

  bool _inside(Uri u) => (u.scheme == 'https' || u.scheme == 'http') && AppConfig.insideHosts.contains(u.host);

  void _syncTab(Uri? u) {
    if (u == null || !_inside(u)) return;
    var i = 0; // Home unless a module matches
    for (var t = 0; t < tabs.length; t++) {
      if (tabs[t].match.any((p) => u.path.startsWith(p))) i = t;
    }
    if (i != _tab) setState(() => _tab = i);
  }

  Future<void> _open(String url) async {
    setState(() => _offline = false);
    await _web?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  void _retry() async {
    setState(() => _offline = false);
    final cur = await _web?.getUrl();
    await _web?.loadUrl(urlRequest: URLRequest(url: cur ?? WebUri(tabs[_tab].url)));
  }

  Future<void> _external(Uri u) async {
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _onBack() async {
    final web = _web;
    if (web != null && await web.canGoBack()) {
      await web.goBack();
      return;
    }
    final now = DateTime.now();
    if (_lastBack == null || now.difference(_lastBack!) > const Duration(seconds: 2)) {
      _lastBack = now;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
      return;
    }
    SystemNavigator.pop();
  }

  void _menu() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final m in menuLinks)
            ListTile(
              leading: Icon(m.icon, color: AppConfig.ink),
              title: Text(m.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _open(m.url);
              },
            ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Reload page'),
            onTap: () {
              Navigator.pop(ctx);
              _web?.reload();
            },
          ),
          ListTile(
            leading: const Icon(Icons.open_in_browser),
            title: const Text('Open this page in the browser'),
            onTap: () async {
              Navigator.pop(ctx);
              final u = await _web?.getUrl();
              if (u != null) _external(u);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Stack(children: [
            InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(tabs[0].url)),
              pullToRefreshController: _refresh,
              initialSettings: InAppWebViewSettings(
                applicationNameForUserAgent: AppConfig.userAgentTag,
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
                final code = _pendingCode;
                if (code != null) {
                  _pendingCode = null;
                  _finishSignIn(code);
                }
              },
              onLoadStart: (c, url) => _syncTab(url),
              onLoadStop: (c, url) async {
                _refresh.endRefreshing();
                _syncTab(url);
              },
              onUpdateVisitedHistory: (c, url, _) => _syncTab(url),
              onProgressChanged: (c, p) {
                if (p == 100) _refresh.endRefreshing();
                setState(() => _progress = p / 100);
              },
              onReceivedError: (c, req, err) {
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
                if (await _socialSignIn(u)) return NavigationActionPolicy.CANCEL;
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
                if (wantsCam) await Permission.camera.request();
                if (wantsMic) await Permission.microphone.request();
                return PermissionResponse(resources: req.resources, action: PermissionResponseAction.GRANT);
              },
              onDownloadStartRequest: (c, req) => _external(req.url),
            ),
            if (_progress < 1)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(value: _progress, minHeight: 2.5, color: AppConfig.brand, backgroundColor: Colors.transparent),
              ),
            if (_offline) _OfflineScreen(onRetry: _retry),
          ]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          height: 64,
          backgroundColor: Colors.white,
          indicatorColor: AppConfig.brand.withValues(alpha: .12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) {
            if (i == tabs.length) {
              _menu();
              return;
            }
            setState(() => _tab = i);
            _open(tabs[i].url);
          },
          destinations: [
            for (final t in tabs) NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.iconOn, color: AppConfig.brand), label: t.label),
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
      color: Colors.white,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.wifi_off_rounded, size: 64, color: AppConfig.brand),
        const SizedBox(height: 16),
        const Text('No internet connection', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Check your Wi-Fi or mobile data, then try again.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 20),
        FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      ]),
    );
  }
}
