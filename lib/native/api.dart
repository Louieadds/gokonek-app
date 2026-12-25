import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' show CookieManager, WebUri;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

typedef Json = Map<String, dynamic>;

/// A problem worth telling the member about, in the website's own words when it gave some.
class GkError implements Exception {
  final String message;
  const GkError(this.message);
  @override
  String toString() => message;
}

/// Talks to gokonek.com with the cookies of the page, so one sign-in covers both.
/// Reading: /gkapp/feed.php. Changing anything: the website's own ajax pages, so all its rules and safety checks apply.
class GkApi {
  static final _client = http.Client();

  static Future<http.Response> _send(http.BaseRequest r, {int seconds = 25}) async {
    final cookies = await CookieManager.instance().getCookies(url: WebUri(AppConfig.site));
    r.headers['Cookie'] = cookies.map((c) => '${c.name}=${c.value}').join('; ');
    r.headers['User-Agent'] = AppConfig.userAgentTag;
    r.headers['X-Requested-With'] = 'XMLHttpRequest';
    r.headers['Referer'] = '${AppConfig.site}/';
    r.followRedirects = false; // the cookies never travel to another address
    return http.Response.fromStream(await _client.send(r).timeout(Duration(seconds: seconds)));
  }

  static dynamic _decode(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  /// Automatic tests put sample answers here.
  static Future<Json> Function(String action, Map<String, String> q)? sample;

  static Future<Json> get(String action, [Map<String, String> q = const {}]) async {
    if (sample != null) return sample!(action, q);
    final u = Uri.parse('${AppConfig.site}/gkapp/feed.php').replace(queryParameters: {'a': action, ...q});
    final j = _decode(await _send(http.Request('GET', u)));
    if (j is! Json) throw const GkError('No connection. Please try again.');
    // signed out, or the native screens are off for this member: back to the website
    if (j['ok'] != true && (j.containsKey('signed_in') || j.containsKey('callback'))) Native.off();
    return j;
  }

  static Future<Json> post(String path, Map<String, String> body) async =>
      _answer(await _send(http.Request('POST', Uri.parse('${AppConfig.site}$path'))..bodyFields = body));

  static Json _answer(http.Response r) {
    final j = _decode(r);
    if (r.statusCode >= 400 || r.isRedirect) throw const GkError('This could not be done. Please try again.');
    if (j is! Map) return {};
    final cb = '${j['callback'] ?? ''}';
    if (cb.contains('modal(')) {
      final m = RegExp(r"message: '((?:\\.|[^'\\])*)'").firstMatch(cb)?.group(1);
      throw GkError(m == null ? 'Please open this on the page to continue.' : m.replaceAll(r"\'", "'").replaceAll(r'\"', '"').replaceAll(RegExp(r'<[^>]+>'), ''));
    }
    if (j['error'] == true || j['error'] is String) throw GkError('${j['message'] ?? (j['error'] is String ? j['error'] : 'This could not be done. Please try again.')}');
    return Map<String, dynamic>.from(j);
  }

  static Future<void> react(int id, String reaction, bool on, {bool comment = false}) =>
      post('/includes/ajax/posts/reaction.php', {'do': '${on ? 'react' : 'unreact'}_${comment ? 'comment' : 'post'}', 'id': '$id', 'reaction': reaction});
  static Future<void> postAction(String action, int id) => post('/includes/ajax/posts/reaction.php', {'do': action, 'id': '$id'});
  static Future<void> comment(String handle, int id, String text) => post('/includes/ajax/posts/comment.php', {'handle': handle, 'id': '$id', 'message': text});
  static Future<void> connect(String action, int id) => post('/includes/ajax/users/connect.php', {'do': action, 'id': '$id', 'uid': '0'});

  static Future<Json> message({int? chat, int? to, String text = '', String? photo}) => post('/includes/ajax/chat/post.php', {
        if (chat != null) 'conversation_id': '$chat',
        if (chat == null) 'recipients': jsonEncode(['$to']),
        'message': text,
        if (photo != null) 'photo': jsonEncode(photo),
      });

  /// Sends a picture the way the website's own chat does. The page's upload key comes from the page that is already open.
  static Future<String> uploadPhoto(String path, String name) async {
    final key = await Native.pageValue("(typeof secret==='string')?secret:''");
    if (key.isEmpty) throw const GkError('Open Home once, then send the picture again.');
    final r = http.MultipartRequest('POST', Uri.parse('${AppConfig.site}/includes/ajax/data/upload.php'))
      ..fields.addAll({'name': name, 'guid': DateTime.now().microsecondsSinceEpoch.toString(), 'type': 'photos', 'handle': 'chat', 'multiple': 'false', 'secret': key, 'chunkIndex': '0', 'totalChunks': '1'})
      ..files.add(await http.MultipartFile.fromPath('file', path, filename: name));
    final f = _answer(await _send(r, seconds: 90))['file'];
    final s = f is Map ? f['source'] : f;
    if (s is! String || s.isEmpty) throw const GkError('The picture could not be sent.');
    return s;
  }

  static final _seen = <String>{};
  static void adSeen(Json ad) {
    if (_seen.add('${ad['ad']}${ad['token']}')) post('/includes/ajax/ads/view.php', {'id': '${ad['ad']}', 'token': '${ad['token']}'}).ignore();
  }
  static void adTap(Json ad) => post('/includes/ajax/ads/click.php', {'id': '${ad['ad']}', 't': '${ad['token']}'}).ignore();
  static void videoSeen(Json v) {
    if ((v['vid'] ?? 0) != 0) postAction('update_${v['kind']}_views', v['vid'] as int).ignore();
  }

  static Future<Json> story(String action, Map<String, String> body) async {
    final key = await Native.pageValue('(window.GoStoryPlus&&GoStoryPlus.token)||(window.GoStory&&GoStory.token)||""');
    if (key.isEmpty) throw const GkError('Open Home once, then try again.');
    return post('/content/plugins/gostory/ajax.php', {'do': action, 'token': key, ...body});
  }
}

/// What the native screens need from the app around them.
class Native {
  static final nav = GlobalKey<NavigatorState>();

  /// Opens a gokonek.com page (native when there is a screen for it), or another website in the browser.
  static void Function(String url) open = (_) {};
  /// Opens the page in the web view, even when a native screen exists.
  static void Function(String url) openWeb = (_) {};
  static void Function(int createItem) create = (_) {};
  static Future<String> Function(String js) pageValue = (_) async => '';
  static void Function() off = () {};
  static void Function(int tab) goTab = (_) {};

  static final counts = ValueNotifier<Json>({'messages': 0, 'notifs': 0});
  static final me = ValueNotifier<Json>({});
  /// The native tab on screen (0 Home, 1 Reels, 2 Messages) or -1 when the website or another screen covers it.
  static final front = ValueNotifier<int>(0);

  /// The chat on the screen, so its new messages do not also pop up as a banner.
  static int? chatOpen;

  static Future<T?> push<T>(Widget page) => nav.currentState?.push<T>(MaterialPageRoute(builder: (_) => page)) ?? Future.value();

  static void say(BuildContext c, Object text) {
    if (!c.mounted) return;
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text is GkError ? text.message : text is String ? text : 'No connection. Please try again.'), duration: const Duration(seconds: 3)));
  }
}

/// Lists kept on the phone, so a screen has something to show the moment it opens. One member at a time.
class Saved {
  static const _p = 'gkn1_';
  static Future<Json?> read(String key) async {
    try {
      final s = (await SharedPreferences.getInstance()).getString('$_p$key');
      return s == null ? null : jsonDecode(s) as Json;
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, Json j) async {
    try {
      await (await SharedPreferences.getInstance()).setString('$_p$key', jsonEncode(j));
    } catch (_) {/* a full phone: the app still works */}
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(_p)).toList()) {
      await p.remove(k);
    }
  }
}

/// One list from the server: saved copy first, then fresh, then more pages while scrolling.
class Paged extends ChangeNotifier {
  final String action, listKey;
  final Map<String, String> query;
  final String? saveAs;
  final void Function(Json first)? onFirst;
  Paged(this.action, {this.listKey = 'items', this.query = const {}, this.saveAs, this.onFirst});

  List<Json> items = [];
  Json first = {};
  bool more = true, busy = false, failed = false, loaded = false;
  String? error;
  int _page = 0, _run = 0;
  bool _dead = false;

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }

  void changed() {
    if (!_dead) notifyListeners();
  }

  static List<Json> _list(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];

  void _take(Json j) {
    items = _list(j[listKey]);
    first = j;
    _page = 0;
    more = j['more'] == true;
    failed = false;
    error = null;
    loaded = true;
    onFirst?.call(j);
  }

  Future<void> start({bool peek = false}) async {
    final run = _run;
    if (saveAs != null) {
      final j = await Saved.read(saveAs!);
      if (j != null && !_dead && run == _run && !loaded) {
        try { _take(j); changed(); } catch (_) {/* an older version's copy */}
      }
    }
    if (run == _run) await refresh(peek: peek);
  }

  Future<void> refresh({bool peek = false}) async {
    final run = ++_run;
    busy = true;
    failed = false;
    changed();
    try {
      final j = await GkApi.get(action, {...query, if (peek) 'peek': '1'});
      if (_dead || run != _run) return;
      if (j['ok'] == true) {
        _take(j);
        if (saveAs != null) Saved.write(saveAs!, j);
      } else {
        failed = true;
        error = j['error'] as String?;
      }
    } catch (_) {
      if (run == _run) failed = true; // no signal: what is on the screen stays
    } finally {
      if (run == _run) busy = false;
      changed();
    }
  }

  Future<void> loadMore() async {
    if (busy || !more || !loaded || failed) return;
    final run = _run;
    busy = true;
    try {
      final j = await GkApi.get(action, {...query, 'page': '${_page + 1}'});
      if (_dead || run != _run) return;
      if (j['ok'] != true) throw const GkError('');
      final have = {for (final x in items) _id(x)};
      _page++;
      more = j['more'] == true;
      items.addAll(_list(j[listKey]).where((x) => have.add(_id(x))));
    } catch (_) {
      if (run == _run) failed = true;
    } finally {
      if (run == _run) busy = false;
      changed();
    }
  }

  void retry() {
    failed = false;
    loaded ? loadMore() : refresh();
  }

  static Object _id(Json x) => x['type'] == 'ad' ? 'ad${x['token']}${identityHashCode(x)}' : x['id'] ?? x['url'] ?? identityHashCode(x);
}
