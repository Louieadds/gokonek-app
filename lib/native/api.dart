import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' show CookieManager, HTTPCookieSameSitePolicy, WebUri;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

typedef Json = Map<String, dynamic>;

/// A problem worth telling the member about, in the website's own words when it gave some.
class GkError implements Exception {
  final String message, code;
  const GkError(this.message, [this.code = '']);
  @override
  String toString() => message;
}

/// Talks to gokonek.com with the cookies of the page, so one sign-in covers both.
/// Reading: /gkapp/feed.php. Changing anything: the website's own ajax pages, so all its rules and safety checks apply.
class GkApi {
  static final _client = http.Client();

  /// Posts, files and videos being sent now: the app is not restarted for an update while this is not 0.
  static int sending = 0;
  static Future<T> _hold<T>(Future<T> Function() f) async {
    sending++;
    try { return await f(); } finally { sending--; }
  }

  static Future<http.Response> _send(http.BaseRequest r, {int seconds = 25, bool ajax = true}) async {
    final cookies = await CookieManager.instance().getCookies(url: WebUri(AppConfig.site));
    r.headers['Cookie'] = cookies.map((c) => '${c.name}=${c.value}').join('; ');
    r.headers['User-Agent'] = AppConfig.userAgentTag;
    if (ajax) r.headers['X-Requested-With'] = 'XMLHttpRequest';
    r.headers['Referer'] = '${AppConfig.site}/';
    r.headers['X-GK-Page'] = '${Native.as.value['id'] ?? 0}'; // 0 = the member; the website checks the right to a page every time
    r.followRedirects = false; // the cookies never travel to another address
    Future<http.Response> go() async => http.Response.fromStream(await _client.send(r).timeout(Duration(seconds: seconds)));
    return r is http.MultipartRequest ? _hold(go) : go();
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
  static Map<String, List<String>> submitted = {}; // what a form of a test sent last

  static Future<Json> get(String action, [Map<String, String> q = const {}]) async {
    if (sample != null) return sample!(action, q);
    final u = Uri.parse('${AppConfig.site}/gkapp/feed.php').replace(queryParameters: {'a': action, ...q});
    final j = _decode(await _send(http.Request('GET', u)));
    if (j is! Json) throw const GkError('No connection. Please try again.');
    // signed out, or the native screens are off for this member: back to the website
    if (j['ok'] != true && (j.containsKey('signed_in') || j.containsKey('callback'))) Native.off();
    return j;
  }

  /// A small answer of one of the app's own pages on the site (gkapp/files.php).
  static Future<Json> own(String path, Map<String, String> q) async {
    final j = _decode(await _send(http.Request('GET', Uri.parse('${AppConfig.site}$path').replace(queryParameters: q))));
    if (j is! Map) throw const GkError('No connection. Please try again.');
    if (j['ok'] == false) throw GkError('${j['error'] ?? 'This is not available.'}');
    return Map<String, dynamic>.from(j);
  }

  /// A file of the member. The sign-in is sent only to gokonek.com itself.
  static Future<http.Response> file(Uri u) async {
    for (var i = 0; i < 4; i++) {
      if (u.scheme != 'https') throw const GkError('This file cannot be opened.');
      final mine = u.host == Uri.parse(AppConfig.site).host;
      final r = mine ? await _send(http.Request('GET', u), seconds: 120, ajax: false) : await _client.get(u).timeout(const Duration(seconds: 120));
      final to = r.headers['location'];
      if (r.statusCode >= 300 && r.statusCode < 400 && to != null) { u = u.resolve(to); continue; }
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) { final j = _decode(r); throw GkError(j is Map && j['error'] is String ? '${j['error']}' : 'This file is not available.'); }
      return r;
    }
    throw const GkError('This file is not available.');
  }

  static Future<Json> post(String path, Map<String, String> body, {Map<String, String> headers = const {}}) async {
    if (sample != null) return sample!('post', {'path': path, ...body});
    return _answer(await _send(http.Request('POST', Uri.parse('${AppConfig.site}$path'))..bodyFields = body..headers.addAll(headers)));
  }

  /// The same, for a page that needs up to a minute to answer.
  static Future<Json> postSlow(String path, Map<String, String> body) async {
    if (sample != null) return sample!('post', {'path': path, ...body});
    return _answer(await _send(http.Request('POST', Uri.parse('${AppConfig.site}$path'))..bodyFields = body, seconds: 75));
  }

  /// Reads from one of the site's own ajax pages.
  static Future<Json> read(String path, Map<String, String> q) async {
    if (sample != null) return sample!('read', {'path': path, ...q});
    return _answer(await _send(http.Request('GET', Uri.parse('${AppConfig.site}$path').replace(queryParameters: q))));
  }

  static final _jar = <String, String>{}; // the cookies of the automatic tests
  static Future<String> cookie(String name) async => sample != null ? _jar[name] ?? '' : '${(await CookieManager.instance().getCookie(url: WebUri(AppConfig.site), name: name))?.value ?? ''}';
  /// Remembered by the website too, for a year. Empty: forgotten.
  static Future<void> setCookie(String name, String value) async {
    if (sample != null) { _jar[name] = value; return; }
    await CookieManager.instance().setCookie(url: WebUri(AppConfig.site), name: name, value: value, path: '/', maxAge: value.isEmpty ? 0 : 31536000, isSecure: true, sameSite: HTTPCookieSameSitePolicy.LAX);
  }

  static String _gp = '';
  static const _gpList = '/goproperty/dashboard/listings';
  static Future<String> _gpPage() async {
    final r = await _send(http.Request('GET', Uri.parse('${AppConfig.site}$_gpList')), seconds: 60, ajax: false), h = utf8.decode(r.bodyBytes, allowMalformed: true);
    if (r.statusCode != 200) throw const GkError('This could not be done. Please try again.');
    _gp = RegExp(r'window\.GP=\{[^\n]*?token:"([a-f0-9]{16,64})"').firstMatch(h)?.group(1) ?? _gp;
    return h;
  }

  /// Something for the member's own GoProperty listings. Answers what the page says after it: (s|w|e, words).
  static Future<List<(String, String)>> property(Map<String, String> body) async {
    if (sample != null) { final j = await sample!('property', body); return [for (final x in j['say'] as List) ('${(x as List)[0]}', '${x[1]}')]; }
    for (var again = false; ; again = true) {
      if (_gp.isEmpty || again) await _gpPage();
      final r = await _send(http.Request('POST', Uri.parse('${AppConfig.site}$_gpList'))..bodyFields = {'_token': _gp, ...body}, seconds: 190, ajax: false);
      if (r.statusCode >= 400) throw const GkError('This could not be done. Please try again.');
      final l = gpSaid(await _gpPage());
      if (!again && l.any((x) => x.$1 == 'e' && x.$2.contains('session expired'))) continue; // the key of an older visit
      return l;
    }
  }

  /// The green, yellow and red lines on top of a page of GoProperty.
  static List<(String, String)> gpSaid(String html) => [
        for (final m in RegExp(r'<div class="gp-alert gp-flash gp-alert-(\w)">(?:<svg[\s\S]*?</svg>)?\s*<div>([^<]*)').allMatches(html))
          (m[1]!, m[2]!.replaceAll('&quot;', '"').replaceAll('&#039;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&').trim()),
      ];

  static Json _answer(http.Response r) {
    final j = _decode(r);
    if (r.statusCode >= 400 || r.isRedirect) throw const GkError('This could not be done. Please try again.');
    if (j is num) return {'value': j};
    if (j is! Map) return {};
    final cb = '${j['callback'] ?? ''}';
    if (cb.contains('modal(')) {
      final m = RegExp(r"message: '((?:\\.|[^'\\])*)'").firstMatch(cb)?.group(1);
      if (cb.contains('#modal-success')) return {'message': _clean(m ?? '')};
      throw GkError(m == null ? 'Please open this on the page to continue.' : _clean(m));
    }
    final shown = RegExp(r'error\.html\("((?:\\.|[^"\\])*)"\)').firstMatch(cb)?.group(1);
    if (shown != null) throw GkError(_clean(shown));
    final to = RegExp(r"window\.location(?:\.href)?\s*=\s*'([^']+)'").firstMatch(cb)?.group(1);
    if (to != null) return {...Map<String, dynamic>.from(j), 'go': to};
    final pay = RegExp(r'window\.location(?:\.href)?\s*=\s*"(https:[^"]+)"').firstMatch(cb)?.group(1); // the page of a payment
    if (pay != null) return {...Map<String, dynamic>.from(j), 'link': pay};
    if (j['success'] == false && j['message'] is String) throw GkError(_clean('${j['message']}'));
    if (j['redirect'] is String && '${j['redirect']}'.startsWith('http')) return {...Map<String, dynamic>.from(j), 'go': '${j['redirect']}'};
    if (cb.contains('response.path')) return {...Map<String, dynamic>.from(j), 'go': '${j['path'] ?? ''}'};
    if (j['error'] == true || j['error'] is String) throw GkError(_clean('${j['message'] ?? (j['error'] is String ? j['error'] : 'This could not be done. Please try again.')}'));
    return Map<String, dynamic>.from(j);
  }

  static String _clean(String s) => s.replaceAll(r"\'", "'").replaceAll(r'\"', '"').replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&amp;', '&').trim();

  /// Any page of the site as plain blocks (gkapp/page.php), or one of its pop-up forms.
  static Future<Json> page({String? path, String? modal}) async {
    if (sample != null) return sample!('page', {'path': path ?? '', 'modal': modal ?? ''});
    final u = Uri.parse('${AppConfig.site}/gkapp/page.php').replace(queryParameters: {'v': '4', if (path != null) 'path': path, if (modal != null) 'modal': modal});
    final j = _decode(await _send(http.Request('GET', u), seconds: 35));
    if (j is! Json) throw const GkError('No connection. Please try again.');
    if (j['ok'] != true && j.containsKey('signed_in')) Native.off();
    return j;
  }

  /// Sends a form of the site to the address the site gave it. Answers {go: address}, {message: text} or {blocks: ...} (a page).
  static Future<Json> submit(Json form, Map<String, List<String>> values, Map<String, List<String>> files) async {
    if (sample != null) { submitted = values; return '${form['url']}'.contains('/ads/') && values['do']?.first == 'potential_reach' ? {'value': 1500} : {'message': 'Saved'}; }
    final u = Uri.parse('${form['url']}');
    if (u.host != Uri.parse(AppConfig.site).host || u.scheme != 'https') throw const GkError('This form cannot be sent.');
    final kind = form['kind'];
    late http.BaseRequest r;
    if (files.isEmpty) {
      r = http.Request('POST', u)
        ..headers['Content-Type'] = 'application/x-www-form-urlencoded; charset=utf-8'
        ..body = [for (final e in values.entries) for (final v in e.value) '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(v)}'].join('&');
    } else {
      final m = http.MultipartRequest('POST', u);
      // a list keeps its order, and several answers with one name stay separate
      values.forEach((k, l) { for (var i = 0; i < l.length; i++) { m.fields[k.endsWith('[]') ? '${k.substring(0, k.length - 2)}[$i]' : k] = l[i]; } });
      for (final e in files.entries) { for (final f in e.value) { m.files.add(await http.MultipartFile.fromPath(e.key, f)); } }
      r = m;
    }
    if (kind != 'post') return _formAnswer(await _send(r, seconds: 90), kind == 'api');
    final a = await _send(r, seconds: 90, ajax: false);
    final to = a.headers['location'];
    if (a.isRedirect || (a.statusCode >= 300 && a.statusCode < 400)) return {'go': u.resolve(to ?? '/').toString()};
    final j = _decode(a);
    if (j is Map) return _formAnswer(a, true);
    if (a.statusCode >= 500) throw const GkError('This could not be done. Please try again.');
    // the site answered with a page (often the same form with what to correct): show that page
    final b = http.Request('POST', Uri.parse('${AppConfig.site}/gkapp/page.php'))..bodyFields = {'html': utf8.decode(a.bodyBytes, allowMalformed: true), 'path': u.hasQuery ? '${u.path}?${u.query}' : u.path};
    final p = _decode(await _send(b));
    return p is Json ? p : {};
  }

  static Json _formAnswer(http.Response r, bool api) {
    final j = _decode(r);
    if (!api || j is! Map) return _answer(r);
    if (j['ok'] == false || j['error'] is String) throw GkError(_clean('${j['error'] ?? j['message'] ?? 'This could not be done. Please try again.'}'));
    final go = j['chat'] ?? j['redirect'] ?? j['go'] ?? j['url'];
    return {...Map<String, dynamic>.from(j), if (go is String && go.isNotEmpty) 'go': Uri.parse(AppConfig.site).resolve(go).toString()};
  }

  static Future<void> react(int id, String reaction, bool on, {bool comment = false}) =>
      post('/includes/ajax/posts/reaction.php', {'do': '${on ? 'react' : 'unreact'}_${comment ? 'comment' : 'post'}', 'id': '$id', 'reaction': reaction});
  static Future<void> deletePhoto(int id) => post('/includes/ajax/albums/action.php', {'do': 'delete_photo', 'id': '$id'});
  static Future<void> postAction(String action, int id) => post('/includes/ajax/posts/reaction.php', {'do': action, 'id': '$id'});
  static Future<void> comment(String handle, int id, String text, {String? photo, String? voice}) =>
      post('/includes/ajax/posts/comment.php', {'handle': handle, 'id': '$id', 'message': text, 'photo': jsonEncode(photo), 'voice_note': jsonEncode(voice)});
  static Future<void> editComment(int id, String text) => post('/includes/ajax/posts/edit.php', {'handle': 'comment', 'id': '$id', 'message': text, 'photo': 'null'});
  static Future<String> uploadVoice(String path) => upload(path, path.split('/').last, type: 'audio', handle: 'voice_notes');
  static Future<Json> chatPlus(String action, Map<String, String> body) => post('/content/plugins/gk-chat-plus/ajax.php', {'do': action, ...body}, headers: {'X-GKCP': '1', 'Origin': AppConfig.site});
  static Future<void> connect(String action, int id, {int uid = 0}) => post('/includes/ajax/users/connect.php', {'do': action, 'id': '$id', 'uid': '$uid'});

  static Future<Json> message({int? chat, int? to, String text = '', String? photo, String? voice, (String, String)? file}) => post('/includes/ajax/chat/post.php', {
        if (chat != null) 'conversation_id': '$chat',
        if (chat == null) 'recipients': jsonEncode(['$to']),
        'message': text,
        if (photo != null) 'photo': jsonEncode(photo),
        if (voice != null) 'voice_note': jsonEncode(voice),
        if (file != null) 'gk_file': jsonEncode({'source': file.$1, 'name': file.$2}),
      });

  /// Settings > Storage > Free up space: the list of the member's files, or delete some of them.
  static Future<Json> storage(String action, {List<int> ids = const [], List<int> whole = const []}) async {
    if (sample != null) return sample!('storage', {'do': action, 'ids': ids.join(',')});
    for (var again = false; ; again = true) {
      final body = {'secret': await _uploadKey(again), 'action': action, for (final (i, x) in ids.indexed) 'ids[$i]': '$x', for (final (i, x) in whole.indexed) 'whole[$i]': '$x'};
      final r = await _send(http.Request('POST', Uri.parse('${AppConfig.site}/content/plugins/gk-storage/ajax.php'))..bodyFields = body, seconds: 130), j = _decode(r);
      if (r.statusCode == 403 && !again) continue; // the key of an older visit
      if (j is! Map) throw const GkError('No connection. Please try again.');
      if (j['ok'] != true) throw GkError(_clean('${j['message'] ?? 'Something went wrong. Please try again.'}'));
      return Map<String, dynamic>.from(j);
    }
  }

  static String _key = '';

  /// The page's own upload key: from the page that is already open, or from a fresh one.
  static Future<String> _uploadKey(bool fresh) async {
    if (!fresh && _key.isNotEmpty) return _key;
    if (!fresh) _key = await Native.pageValue("(typeof secret==='string')?secret:''");
    if (fresh || _key.isEmpty) {
      final r = await _send(http.Request('GET', Uri.parse('${AppConfig.site}/settings')), ajax: false);
      _key = RegExp(r'''secret\s*=\s*["']([^"']+)["']''').firstMatch(utf8.decode(r.bodyBytes, allowMalformed: true))?.group(1) ?? '';
    }
    if (_key.isEmpty) throw const GkError('Open Home once, then try again.');
    return _key;
  }

  static void forgetKeys() { _key = ''; dayKey = ''; _notes = ''; matchKey = ''; roomKey = ''; pass = {}; }

  static const _part = 4 * 1024 * 1024;

  /// Sends a file the way the website's own upload buttons do, in parts, and answers where it was saved.
  static Future<String> upload(String path, String name, {String type = 'photos', required String handle, Map<String, String> more = const {}, ValueChanged<double>? onProgress, bool again = false}) async {
    if (sample != null) { onProgress?.call(1); return 'photos/sample.jpg'; }
    final file = File(path), size = await file.length(), parts = (size / _part).ceil().clamp(1, 100000);
    if (size == 0) throw const GkError('This file is empty.');
    final key = await _uploadKey(again), guid = '${DateTime.now().microsecondsSinceEpoch}', safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    dynamic last;
    for (var i = 0; i < parts; i++) {
      final from = i * _part, to = (from + _part).clamp(0, size);
      final r = http.MultipartRequest('POST', Uri.parse('${AppConfig.site}/includes/ajax/data/upload.php'))
        ..fields.addAll({'name': safe, 'guid': guid, 'type': type, 'handle': handle, 'multiple': 'false', 'secret': key, 'chunkIndex': '$i', 'totalChunks': '$parts', ...more})
        ..files.add(http.MultipartFile('file', file.openRead(from, to), to - from, filename: safe));
      try {
        last = _answer(await _send(r, seconds: 180));
      } on GkError catch (e) {
        if (!again && i == 0 && e.message.toLowerCase().contains('secret')) return upload(path, name, type: type, handle: handle, more: more, onProgress: onProgress, again: true);
        rethrow;
      }
      onProgress?.call(to / size);
    }
    final f = (last as Map)['file'], s = f is Map ? f['source'] : f;
    if (s is! String || s.isEmpty) throw const GkError('The file could not be sent.');
    return s;
  }

  static const _bunny = 'video.bunnycdn.com';

  /// Sends a video straight to the video service in parts that can go on after a lost signal, and answers its address on the site.
  /// The site prepares it for playing after that. [stop] is asked between parts.
  static Future<String> sendVideo(String path, String name, {ValueChanged<double>? onProgress, bool Function()? stop}) => _hold(() => _sendVideo(path, name, onProgress: onProgress, stop: stop));
  static Future<String> _sendVideo(String path, String name, {ValueChanged<double>? onProgress, bool Function()? stop}) async {
    if (sample != null) { onProgress?.call(1); return 'videos/sample.m3u8'; }
    final file = File(path), size = await file.length(), rnd = Random.secure();
    if (size == 0) throw const GkError('This file is empty.');
    Future<Json> ask(String action, Map<String, String> body, {bool again = false}) async {
      final r = await _send(http.Request('POST', Uri.parse('${AppConfig.site}/includes/ajax/data/direct-upload.php'))..bodyFields = {'action': action, 'secret': await _uploadKey(again), ...body}, seconds: 60);
      if (r.statusCode == 403 && !again) return ask(action, body, again: true);
      final j = _decode(r);
      if (j is! Map || r.statusCode >= 400 || j['error'] is String && '${j['error']}'.isNotEmpty) throw GkError(j is Map && j['error'] is String ? _clean('${j['error']}') : 'The video could not be sent. Please try again.');
      return Map<String, dynamic>.from(j);
    }

    final info = await ask('start', {'request_id': [for (var i = 0; i < 16; i++) rnd.nextInt(256).toRadixString(16).padLeft(2, '0')].join(), 'type': 'video', 'name': name, 'size': '$size'});
    final id = '${info['id']}';
    try {
      if (info['protocol'] != 'tus') throw const GkError('Please upload this video on the website for now.');
      await sendParts(file, name, info, ask, onProgress: onProgress, stop: stop);
      onProgress?.call(1);
      for (var i = 0; ; i++) {
        try { await ask('finish', {'id': id}); break; } catch (_) { if (i >= 4) rethrow; await Future<void>.delayed(Duration(seconds: 2 + 2 * i)); }
      }
      return '${info['source']}';
    } catch (_) {
      ask('cancel', {'id': id}).ignore();
      rethrow;
    }
  }

  /// The parts of a video, to the address in [info]. [ask] talks to gokonek.com.
  static Future<void> sendParts(File file, String name, Json info, Future<Json> Function(String action, Map<String, String> body) ask, {ValueChanged<double>? onProgress, bool Function()? stop, http.Client? client, int pause = 2}) async {
    final size = await file.length(), id = '${info['id']}';
    // only the keys of the video service go there, never the member's cookies
    Future<http.StreamedResponse> tus(String verb, Uri u, Map<String, String> more, [int from = 0, int to = 0]) {
      if (u.scheme != 'https' || u.host != _bunny || !u.path.startsWith('/tusupload')) throw const GkError('The video could not be sent. Please try again.');
      final r = http.StreamedRequest(verb, u)..followRedirects = false;
      (info['headers'] as Map? ?? {}).forEach((k, v) => r.headers['$k'] = '$v');
      r.headers.addAll({'Tus-Resumable': '1.0.0', ...more});
      r.contentLength = to - from;
      var sent = from;
      if (to > from) {
        r.sink.addStream(file.openRead(from, to).map((b) { sent += b.length; onProgress?.call(sent / size); return b; })).then((_) => r.sink.close(), onError: (_) => r.sink.close()).ignore();
      } else {
        r.sink.close();
      }
      return (client ?? _client).send(r).timeout(const Duration(minutes: 5));
    }

    final part = (info['chunk_bytes'] as num?)?.toInt() ?? 8388608;
    Uri? to;
    var at = 0, tries = 0, asked = true;
    while (at < size) {
      if (stop?.call() == true) throw const GkError('Stopped', 'stop');
      try {
        if (to == null) {
          final r = await tus('POST', Uri.https(_bunny, '/tusupload'), {'Upload-Length': '$size', 'Upload-Metadata': 'filetype ${base64Encode(utf8.encode('video/mp4'))},title ${base64Encode(utf8.encode(name))}'});
          await r.stream.drain<void>();
          if (r.statusCode != 201 || r.headers['location'] == null) throw GkError('', '${r.statusCode}');
          final u = Uri.https(_bunny, '/tusupload').resolve(r.headers['location']!);
          await ask('tus_location', {'id': id, 'location': '$u'});
          to = u;
        }
        final r = asked ? await tus('PATCH', to, {'Content-Type': 'application/offset+octet-stream', 'Upload-Offset': '$at'}, at, min(at + part, size)) : await tus('HEAD', to, const {});
        await r.stream.drain<void>();
        final got = int.tryParse(r.headers['upload-offset'] ?? '');
        if (!const [200, 204, 409].contains(r.statusCode) || got == null || got < 0 || got > size) throw GkError('', '${r.statusCode}');
        if (got > at) tries = 0;
        if (asked && got <= at && ++tries > 6) throw const GkError('The video could not be sent. Please try again.', 'end');
        at = got;
        asked = true;
      } catch (e) {
        if (e is GkError && (e.code == 'end' || e.message.isNotEmpty)) rethrow;
        if (++tries > 6) throw const GkError('The connection was lost. Please try again.');
        await Future<void>.delayed(Duration(seconds: pause * tries));
        if (e is GkError && const ['401', '403'].contains(e.code)) info = {...info, ...await ask('renew', {'id': id})};
        asked = false; // first ask how much arrived
      }
    }
  }

  /// Answers and one file for a page of the site that takes them together.
  static Future<Json> postFile(String path, Map<String, String> body, String field, String file, String name, {ValueChanged<double>? onProgress}) async {
    if (sample != null) return sample!('post', {'path': path, ...body, field: name});
    final f = File(file), size = await f.length();
    var sent = 0;
    final r = http.MultipartRequest('POST', Uri.parse('${AppConfig.site}$path'))
      ..fields.addAll(body)
      ..files.add(http.MultipartFile(field, f.openRead().map((b) { sent += b.length; onProgress?.call(sent / size); return b; }), size, filename: name));
    return _answer(await _send(r, seconds: 600));
  }

  /// Answers and several files for a page of the site that takes them together. Each file: its field, where it is on the phone, its name.
  static Future<Json> postFiles(String path, Map<String, String> body, List<(String, String, String)> files, {ValueChanged<double>? onProgress}) async {
    if (sample != null) { onProgress?.call(1); return sample!('post', {'path': path, ...body, 'files': [for (final f in files) '${f.$1}=${f.$3}'].join(',')}); }
    final sizes = [for (final f in files) await File(f.$2).length()], all = max(1, sizes.fold<int>(0, (a, b) => a + b));
    var sent = 0;
    final r = http.MultipartRequest('POST', Uri.parse('${AppConfig.site}$path'))..fields.addAll(body);
    for (final (i, f) in files.indexed) { r.files.add(http.MultipartFile(f.$1, File(f.$2).openRead().map((b) { sent += b.length; onProgress?.call(sent / all); return b; }), sizes[i], filename: f.$3)); }
    return _answer(await _send(r, seconds: 1800));
  }

  /// One photo for a posting form of a module, sent the moment it is chosen. Answers {id: ...}.
  static Future<Json> sendPhoto(String url, String path, Map<String, String> fields) async {
    if (sample != null) return {'id': '${DateTime.now().microsecondsSinceEpoch}'};
    final u = Uri.parse(url);
    if (u.host != Uri.parse(AppConfig.site).host || u.scheme != 'https') throw const GkError('This photo cannot be sent.');
    final r = http.MultipartRequest('POST', u)..fields.addAll(fields)..files.add(await http.MultipartFile.fromPath('photo', path, filename: 'photo.jpg', contentType: MediaType('image', 'jpeg')));
    final j = _decode(await _send(r, seconds: 120));
    if (j is! Map || j['ok'] != true) throw GkError(j is Map && j['error'] is String ? _clean('${j['error']}') : 'The photo could not be sent.');
    return Map<String, dynamic>.from(j);
  }

  static const _market = '/content/plugins/gk-market/ajax.php';

  /// Whether this member may import a listing, and how many are left today.
  static Future<Json> importInfo() => read(_market, {'import': '1'});

  /// A post from somewhere else as answers for the Marketplace form. The screenshots are only read, not kept.
  static Future<Json> importListing(String text, List<String> shots) => _marketPost({'do': 'import', 'mine': '1', 'text': text}, shots);

  /// Import Many: which products are in these screenshots or this text, one of them read into a draft, the seller's drafts, and one draft deleted.
  static Future<Json> importSplit(String text, List<String> shots) => _marketPost({'do': 'many_split', 'mine': '1', 'text': text}, shots);
  static Future<Json> importDraft(String text) => _marketPost({'do': 'import', 'draft': '1', 'mine': '1', 'text': text});
  static Future<List<Json>> drafts() async => [for (final x in ((await read(_market, {'drafts': '1'}))['list'] as List? ?? []).whereType<Map>()) Map<String, dynamic>.from(x)];
  static Future<void> draftOff(int id) async => _marketPost({'do': 'draft_off', 'id': '$id'});

  static Future<Json> _marketPost(Map<String, String> fields, [List<String> shots = const []]) async {
    if (sample != null) return sample!('post', {'path': _market, ...fields});
    final r = http.MultipartRequest('POST', Uri.parse('${AppConfig.site}$_market'))
      ..headers['X-GKM'] = '1'
      ..fields.addAll(fields);
    for (final p in shots) { r.files.add(await http.MultipartFile.fromPath('shots[]', p, filename: 'shot.jpg')); }
    final a = await _send(r, seconds: 130), j = _decode(a);
    if (j is! Map) throw const GkError('It did not work this time. Please try again.');
    return Map<String, dynamic>.from(j);
  }

  /// A photo of an imported link, saved on the phone until the product is posted. Null when it cannot be copied.
  static Future<String?> importPhoto(String url) async {
    final u = Uri.tryParse(url);
    if (sample != null || u == null || u.scheme != 'https' || u.host != Uri.parse(AppConfig.site).host || u.path != _market) return null;
    try {
      final a = await _send(http.Request('GET', u), seconds: 40), type = a.headers['content-type'] ?? '';
      if (a.statusCode != 200 || !type.startsWith('image/')) return null;
      final f = File('${Directory.systemTemp.path}/import_${DateTime.now().microsecondsSinceEpoch}.${type.contains('png') ? 'png' : type.contains('webp') ? 'webp' : 'jpg'}');
      await f.writeAsBytes(a.bodyBytes);
      return f.path;
    } catch (_) {
      return null;
    }
  }

  /// Sent with pictures that only signed-in members may open (GoMatch). They are never kept on the phone.
  static Map<String, String> pass = {};
  static Future<void> passes() async {
    if (sample != null) return;
    final c = await CookieManager.instance().getCookies(url: WebUri(AppConfig.site));
    pass = {'Cookie': c.map((x) => '${x.name}=${x.value}').join('; '), 'User-Agent': AppConfig.userAgentTag, 'Referer': '${AppConfig.site}/'};
  }

  static String matchKey = '';
  /// GoMatch: what its page needs ([t] = discover, chat, settings or profile).
  static Future<Json> matchPage(String t) async {
    await passes();
    final j = await get('gomatch', {'t': t});
    if (j['ok'] != true) throw GkError('${j['error'] ?? 'This page is not available.'}');
    matchKey = '${j['key'] ?? ''}';
    return j;
  }

  /// Every GoMatch change, and its lists. The website checks who may do what.
  static Future<Json> match(String action, [Map<String, String> body = const {}, (String, String)? file]) async {
    if (sample != null) return sample!('match', {'do': action, ...body});
    if (matchKey.isEmpty) await matchPage('key');
    for (var i = 0; ; i++) {
      final u = Uri.parse('${AppConfig.site}/content/plugins/gomatch/ajax.php'), all = {'do': action, 'token': matchKey, ...body};
      late http.BaseRequest q;
      if (file == null) {
        q = http.Request('POST', u)..bodyFields = all;
      } else {
        q = http.MultipartRequest('POST', u)..fields.addAll(all)..files.add(await http.MultipartFile.fromPath(file.$1, file.$2, filename: 'photo.jpg', contentType: MediaType('image', 'jpeg')));
      }
      final j = _decode(await _send(q, seconds: file == null ? 25 : 120));
      if (j is! Map) throw const GkError('No connection. Please try again.');
      if (j['code'] == 'token' && i == 0) { await matchPage('key'); continue; }
      if (j['ok'] != true) throw GkError(_clean('${j['message'] ?? 'This could not be done. Please try again.'}'), '${j['code'] ?? ''}');
      return Map<String, dynamic>.from(j);
    }
  }

  static String roomKey = '';
  static Future<void> _secret(String page) async {
    final j = await get(page);
    if (j['ok'] != true) throw GkError('${j['error'] ?? 'This page is not available.'}');
    roomKey = '${j['key'] ?? ''}';
  }

  /// Group Chat and Channels.
  static Future<Json> room(String action, [Map<String, String> body = const {}]) => _keyed('room', 'rooms', '/content/plugins/im/ajax/im-ajax.php', action, body);
  /// Live Map.
  static Future<Json> map(String action, [Map<String, String> body = const {}]) => _keyed('map', 'livemap', '/content/plugins/live-map/ajax/livemap-ajax.php', action, body);

  static Future<Json> _keyed(String name, String page, String path, String action, Map<String, String> body) async {
    if (sample != null) return sample!(name, {'do': action, ...body});
    if (roomKey.isEmpty) await _secret(page);
    try {
      return await post(path, {'action': action, 'secret': roomKey, ...body});
    } on GkError catch (e) {
      if (!e.message.contains('security token')) rethrow;
      await _secret(page); // signed in again meanwhile
      return post(path, {'action': action, 'secret': roomKey, ...body});
    }
  }

  /// GK AI pictures: the member's credits, packs and pictures; making one takes up to two minutes.
  static Future<Json> aiImage(String action, [Map<String, String> body = const {}]) async {
    if (sample != null) return sample!('ai_image', {'do': action, ...body});
    for (var i = 0; ; i++) {
      if (roomKey.isEmpty) await _secret('rooms');
      try {
        return _answer(await _send(http.Request('POST', Uri.parse('${AppConfig.site}/content/plugins/gk-ai/image-ajax.php'))..bodyFields = {'do': action, 'secret': roomKey, ...body}, seconds: action == 'generate' ? 180 : 25));
      } on GkError catch (e) {
        if (i > 0 || !e.message.contains('I-refresh')) rethrow;
        roomKey = '';
      }
    }
  }

  static String _notes = '';
  /// GoNotes: every request is a POST with its own token, which the site renews by itself.
  static Future<Json> notes(String action, [Map<String, String> body = const {}, String? file]) async {
    if (sample != null) return sample!('notes', {'do': action, ...body});
    for (var i = 0; ; i++) {
      final u = Uri.parse('${AppConfig.site}/content/plugins/gonotes/ajax.php'), all = {'do': action, 'token': _notes, ...body};
      final q = file == null ? (http.Request('POST', u)..bodyFields = all) : (http.MultipartRequest('POST', u)..fields.addAll(all)..files.add(await http.MultipartFile.fromPath('file', file, filename: 'photo.jpg', contentType: MediaType('image', 'jpeg'))));
      final r = await _send(q..headers.addAll({'X-GONOTES': '1', 'Origin': AppConfig.site}), seconds: file == null ? 25 : 120);
      final j = _decode(r);
      if (j is! Map) throw const GkError('No connection. Please try again.');
      if (j['code'] == 'token' && j['token'] is String && i == 0) { _notes = '${j['token']}'; continue; }
      if (j['ok'] != true) throw GkError('${j['message'] ?? 'This could not be done. Please try again.'}');
      return Map<String, dynamic>.from(j);
    }
  }

  static Future<String> uploadPhoto(String path, String name) => upload(path, name, handle: 'chat');

  static final _seen = <String>{};
  static void adSeen(Json ad) {
    if (_seen.add('${ad['ad']}${ad['token']}')) post('/includes/ajax/ads/view.php', {'id': '${ad['ad']}', 'token': '${ad['token']}'}).ignore();
  }
  static void adTap(Json ad) => post('/includes/ajax/ads/click.php', {'id': '${ad['ad']}', 't': '${ad['token']}'}).ignore();
  static void videoSeen(Json v) {
    if ((v['vid'] ?? 0) != 0) postAction('update_${v['kind']}_views', v['vid'] as int).ignore();
  }

  /// The key the My Day pages want with every change. It comes with Home and with the post settings.
  static String dayKey = '';
  static const _day = '/content/plugins/gostory/ajax.php';
  static Future<Json> story(String action, Map<String, String> body) async {
    Future<Json> go() => post(_day, {'do': action, 'token': dayKey, ...body});
    Future<void> renew() async { final d = (await get('setup'))['day']; if (d is Map) dayKey = '${d['key'] ?? ''}'; }
    if (dayKey.isEmpty) await renew();
    try {
      return await go();
    } on GkError catch (e) {
      if (!e.message.contains('reload')) rethrow;
      await renew(); // signed in again meanwhile: a new key
      return go();
    }
  }
  static Future<Json> storyRead(String action, [Map<String, String> q = const {}]) => read(_day, {'do': action, ...q});
}

/// What the native screens need from the app around them.
class Native {
  static final nav = GlobalKey<NavigatorState>();

  /// Opens a gokonek.com page (native when there is a screen for it), or another website in the browser.
  static void Function(String url) open = (_) {};
  /// Opens a link in another app (Facebook, Viber...). False when no app takes it.
  static Future<bool> Function(String url) launch = (_) async => true;
  /// The phone's own Share list. False where there is none.
  static Future<bool> Function(String text) shareText = (_) async => true;
  /// One phone number that the member picks from the phone's own contact list (Android). The app never reads the list itself.
  static Future<Map?> Function()? pickContact;
  /// Puts a picture file into the phone's gallery (the app fills it).
  static Future<void> Function(String path) keepPhoto = (_) async {};
  /// Opens a file in the phone's browser, which downloads it.
  static void Function(String url) outside = (_) {};
  /// Puts a file into the phone's Downloads and opens it: 'opened', 'saved' (no app can show it) or '' (it did not work).
  static Future<String> Function(String path, String name, String type) keepFile = (_, __, ___) async => '';
  /// Opens the page in the web view, even when a native screen exists.
  static void Function(String url) openWeb = (_) {};
  /// The page where a payment is finished (QR Ph, GCash, PayPal...).
  static void Function(String url) pay = (_) {};
  /// Goes up when money or stored files changed: an open wallet or storage page reads itself again.
  static final money = ValueNotifier<int>(0);
  /// The camera that reads QR codes (the app fills it; the mobile view has none).
  static Widget Function(void Function(String) seen)? scanner;
  static void Function(int createItem) create = (_) {};
  /// Screenshots made small, a long one cut into readable parts (Android; null elsewhere, then the gallery makes them small).
  static Future<List<List<String>>> Function(List<String> paths)? shots;
  static Future<String> Function(String js) pageValue = (_) async => '';
  static void Function() off = () {};
  static void Function(int tab) goTab = (_) {};
  /// Starts a call the way the website's call button does; the native call screen takes over from there.
  static void Function(int uid, String name, String avatar, bool video) call = (_, __, ___, ____) {};

  static final counts = ValueNotifier<Json>({'messages': 0, 'notifs': 0});
  static final me = ValueNotifier<Json>({});
  /// The page the member uses GoKonek as: {id, name, picture}. Empty: as themself. Forgotten when the app closes.
  static final as = ValueNotifier<Json>({});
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

  /// Pages opened before: the newest 60 are kept.
  static Future<void> page(String key, Json j) async {
    if (jsonEncode(j).length > 400000) return;
    await write(key, j);
    try {
      final p = await SharedPreferences.getInstance(), l = p.getStringList('${_p}pages') ?? <String>[];
      l..remove(key)..add(key);
      while (l.length > 60) { await p.remove('$_p${l.removeAt(0)}'); }
      await p.setStringList('${_p}pages', l);
    } catch (_) {}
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
