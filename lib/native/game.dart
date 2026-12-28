import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../config.dart';
import 'api.dart';
import 'look.dart';
import 'post.dart';
import 'widgets.dart';
import 'extras.dart';
import 'share_out.dart';

/// One game. The screen, the best score, the leaderboard and sharing belong to the app; only the game board itself is
/// the game's own drawing (HTML5), shown without any part of the website around it.
class GamePage extends StatefulWidget {
  final int id;
  final String title;
  const GamePage(this.id, {super.key, this.title = 'Game'});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  Json? _j;
  String? _error;
  Json _board = {};
  Future<void> _saving = Future.value();

  int get _best => (_board['best'] as num?)?.toInt() ?? 0;
  static String _n(num v) => '$v'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.get('games', {'id': '${widget.id}'});
      if (j['ok'] != true) throw GkError('${j['error'] ?? 'This game is not available.'}');
      if (mounted) setState(() { _j = j; _board = j['board'] is Map ? Map<String, dynamic>.from(j['board'] as Map) : {}; });
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again');
    }
  }

  Future<void> _score(num s) async {
    if (s <= _best) return;
    try {
      final d = await GkApi.post('/includes/ajax/gk-games.php', {'id': '${widget.id}', 'score': '${s.round()}'});
      if (d['rows'] is List && mounted) setState(() => _board = d);
    } catch (_) {/* the next score tries again */}
  }

  void _told(Map m) {
    if (m['score'] is num) _saving = _score(m['score'] as num);
    if (m['share'] != null) _saving.then((_) { if (mounted) _share(); });
  }

  Future<void> _share() async {
    if (_best <= 0) return Native.say(context, 'Play first, then share your best score.');
    final t = await askText(context, 'Share my best score', text: 'I scored ${_n(_best)} points in ${_j!['title']}! Can you beat me?', button: 'Post it', max: 500);
    if (t == null || !mounted) return;
    try {
      final d = await GkApi.post('/includes/ajax/gk-games.php', {'do': 'share', 'id': '${widget.id}', 'text': t, 'privacy': 'public'});
      if (!mounted) return;
      if (d['ok'] != true && d['ok'] != 1) throw GkError('${d['error'] ?? 'It was not posted. Please try again.'}');
      Native.say(context, d['waiting'] == true || d['waiting'] == 1 ? 'Your post is waiting for approval.' : 'Your score is posted on your wall.');
      final id = int.tryParse(Uri.tryParse('${d['url']}')?.pathSegments.lastOrNull ?? '');
      if (id != null) Native.push(PostPage(id: id));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  void _leaders() => showModalBottomSheet<void>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) {
        final l = [for (final x in (_board['rows'] as List? ?? [])) if (x is Map) x], s = Theme.of(c).colorScheme;
        return SafeArea(child: ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .75), child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('Leaderboard', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          if (_best > 0) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('Your best: ${_n(_best)}   Your place: ${_board['rank']}', style: TextStyle(fontWeight: FontWeight.w700, color: s.primary))),
          if (l.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No scores yet. Play and be the first on the list.', textAlign: TextAlign.center)),
          for (final x in l) ListTile(
            selected: x['me'] == true || x['me'] == 1,
            leading: SizedBox(width: 76, child: Row(children: [SizedBox(width: 30, child: Text('${x['place']}', style: const TextStyle(fontWeight: FontWeight.w800))), Avatar('${x['picture'] ?? ''}', 20)])),
            title: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Text(_n(num.tryParse('${x['best']}') ?? 0), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            onTap: () { Navigator.pop(c); Native.open('${x['url']}'); },
          ),
          if (_best > 0) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: FilledButton.icon(onPressed: () { Navigator.pop(c); _share(); }, icon: const Icon(Icons.share_outlined), label: const Text('Share my best score'))),
        ])));
      });

  /// A bare page of our own around the game board. It passes on what the game says: started, the score, "share".
  String get _html {
    const e = HtmlEscape(HtmlEscapeMode.attribute);
    return '''<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1"><style>html,body{margin:0;height:100%;background:#0f172a;overflow:hidden}iframe{border:0;width:100%;height:100%;display:block}</style></head>
<body><iframe id="g" src="${e.convert('${_j!['play']}')}" allow="autoplay; gamepad"></iframe><script>
var g=document.getElementById('g');addEventListener('message',function(e){if(e.source!==g.contentWindow||!e.data||e.data.gkgame!==${jsonEncode('${_j!['slug']}')})return;
if(e.data.start)g.contentWindow.postMessage({gkshare:1,gkbest:$_best},'*');
if(window.flutter_inappwebview)flutter_inappwebview.callHandler('game',{score:e.data.score,share:e.data.share?1:undefined});});</script></body></html>''';
  }

  @override
  Widget build(BuildContext context) {
    final j = _j, own = '${j?['slug'] ?? ''}'.isNotEmpty;
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(title: Text('${j?['title'] ?? widget.title}', maxLines: 1, overflow: TextOverflow.ellipsis), actions: [
        if (own) IconButton(tooltip: 'Leaderboard', icon: const Icon(Icons.emoji_events_outlined), onPressed: _leaders),
        if (j != null) IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => shareLink(context, '${j['url']}', title: '${j['title']}')),
      ]),
      body: j == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))))
          : GkApi.sample != null || kIsWeb
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${j['about'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))))
              : SafeArea(top: false, child: InAppWebView(
                  initialData: InAppWebViewInitialData(data: _html, baseUrl: WebUri('${AppConfig.site}/'), historyUrl: WebUri('${AppConfig.site}/')),
                  initialSettings: InAppWebViewSettings(mediaPlaybackRequiresUserGesture: false, transparentBackground: true, supportZoom: false, disableVerticalScroll: true, disableHorizontalScroll: true, useShouldOverrideUrlLoading: true, applicationNameForUserAgent: AppConfig.userAgentTag),
                  gestureRecognizers: const {},
                  onWebViewCreated: (c) => c.addJavaScriptHandler(handlerName: 'game', callback: (a) { if (a.isNotEmpty && a.first is Map) _told(a.first as Map); return null; }),
                  shouldOverrideUrlLoading: (_, a) async => a.isForMainFrame && '${a.request.url}' != '${AppConfig.site}/' && !'${a.request.url}'.startsWith('about:') && !'${a.request.url}'.startsWith('data:') ? NavigationActionPolicy.CANCEL : NavigationActionPolicy.ALLOW,
                )),
    );
  }
}
