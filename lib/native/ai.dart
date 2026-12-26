import 'package:flutter/material.dart';

import '../config.dart';
import 'ai_image.dart';
import 'api.dart';
import 'extras.dart';
import 'widgets.dart';

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];

/// GK AI: the same chats as on the website.
class AiPage extends StatefulWidget {
  const AiPage({super.key});
  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  static const _url = '/content/plugins/ai-chat/ajax/aichat-ajax.php';
  final _t = TextEditingController(), _scroll = ScrollController(), _focus = FocusNode();
  Json _me = {};
  String? _error;
  String _chat = '';
  bool _busy = false;
  List<Json> _l = [];

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    _t.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.get('ai');
      if (!mounted) return;
      setState(() => j['ok'] == true && j['can'] == true ? _me = j : _error = '${j['error'] ?? j['why'] ?? 'GK AI is not available.'}');
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Tap to try again');
    }
  }

  Future<Json> _ask(String action, [Map<String, String> b = const {}]) => GkApi.post(_url, {'action': action, 'secret': '${_me['key']}', ...b});

  void _end() => WidgetsBinding.instance.addPostFrameCallback((_) { if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut); });

  Future<void> _send([String? words]) async {
    final s = (words ?? _t.text).trim();
    if (s.isEmpty || _busy || _me.isEmpty) return;
    setState(() { _busy = true; _t.clear(); _l.add({'role': 'user', 'content': s}); });
    _end();
    try {
      final a = await _ask('send_message', {'message': s, 'conversation_key': _chat});
      if (!mounted) return;
      _chat = '${a['conversation_key'] ?? _chat}';
      final m = a['message'];
      setState(() => _l.add({'role': 'assistant', 'content': m is Map ? '${m['content']}' : '$m', 'hits': a['hits'], 'proposed_actions': a['proposed_actions']}));
    } catch (e) {
      if (mounted) { setState(() { _l.removeLast(); _t.text = s; }); Native.say(context, e); }
    }
    if (mounted) setState(() => _busy = false);
    _end();
  }

  Future<void> _open(String key) async {
    try {
      final a = await _ask('get_conversation', {'conversation_key': key});
      if (!mounted) return;
      setState(() { _chat = key; _l = _maps(a['messages']); });
      _end();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<void> _do(Json m, Json x, bool yes) async {
    setState(() => (m['proposed_actions'] as List).removeWhere((p) => p is Map && p['id'] == x['id']));
    try {
      final a = await _ask(yes ? 'execute_action' : 'cancel_action', {'action_id': '${x['id']}'});
      if (mounted && yes) setState(() => _l.add({'role': 'assistant', 'content': '${a['message'] ?? 'Done'}'}));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    _end();
  }

  Future<void> _history() async {
    List<Json> l;
    try { l = _maps((await _ask('list_conversations'))['conversations']); } catch (e) { if (mounted) Native.say(context, e); return; }
    if (!mounted) return;
    final k = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) => SafeArea(child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
      child: ListView(shrinkWrap: true, children: [
        const Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 6), child: Text('Your chats', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        if (l.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No chats yet')),
        for (final x in l) ListTile(leading: const Icon(Icons.chat_bubble_outline), title: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => Navigator.pop(c, '${x['public_key']}'), trailing: IconButton(tooltip: 'Delete chat', icon: const Icon(Icons.delete_outline), onPressed: () async {
          if (!await sure(c, 'Delete this chat?', 'Delete')) return;
          try { await _ask('delete_conversation', {'conversation_key': '${x['public_key']}'}); set(() => l.remove(x)); if (x['public_key'] == _chat && mounted) setState(() { _chat = ''; _l = []; }); } catch (e) { if (c.mounted) Native.say(c, e); }
        })),
      ]),
    ))));
    if (k != null) _open(k);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('GK AI'), actions: [
        IconButton(tooltip: 'Your chats', icon: const Icon(Icons.history), onPressed: _me.isEmpty ? null : _history),
        IconButton(tooltip: 'New chat', icon: const Icon(Icons.edit_square), onPressed: () => setState(() { _chat = ''; _l = []; })),
      ]),
      body: _error != null
          ? Center(child: TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : Column(children: [
              Expanded(
                child: _l.isEmpty
                    ? ListView(padding: const EdgeInsets.all(24), children: [
                        const SizedBox(height: 30),
                        Center(child: CircleAvatar(radius: 38, backgroundColor: const Color(0xFF7C3AED).withValues(alpha: .15), child: const Icon(Icons.smart_toy_outlined, size: 42, color: Color(0xFF7C3AED)))),
                        const SizedBox(height: 16),
                        Text('Hi${'${_me['name'] ?? ''}'.isEmpty ? '' : ' ${_me['name']}'}! Ano ang maitutulong ko?', textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 18),
                        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 4, children: [
                          for (final (i, l, s) in const [(Icons.question_answer_outlined, 'Magtanong kahit ano', ''), (Icons.handyman_outlined, 'Hanap ng services', 'Hanap ng services: '), (Icons.person_search_outlined, 'Hanap ng tao', 'Hanap ng tao: '), (Icons.flag_outlined, 'Hanap ng pages', 'Hanap ng pages: '), (Icons.article_outlined, 'Hanap ng posts', 'Hanap ng posts: ')])
                            ActionChip(avatar: Icon(i, size: 18), label: Text(l), onPressed: () { _t.text = s; _t.selection = TextSelection.collapsed(offset: s.length); _focus.requestFocus(); }),
                          ActionChip(avatar: const Icon(Icons.image_outlined, size: 18), label: const Text('Gumawa ng image'), onPressed: () => Native.push(const AiImagePage())),
                        ]),
                      ])
                    : ListView.builder(controller: _scroll, padding: const EdgeInsets.fromLTRB(12, 14, 12, 14), itemCount: _l.length + (_busy ? 1 : 0), itemBuilder: (_, i) => i == _l.length ? const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)))) : _bubble(c, _l[i])),
              ),
              if (_me['credits'] is Map) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text('Credits: ${(_me['credits'] as Map)['left']}', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant))),
              Container(
                color: c.surface,
                padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                child: SafeArea(top: false, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(child: TextField(controller: _t, focusNode: _focus, minLines: 1, maxLines: 5, maxLength: 8000, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(filled: true, isDense: true, counterText: '', hintText: 'Message GK AI', border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                  IconButton(tooltip: 'Send', onPressed: _busy || _me.isEmpty ? null : _send, icon: Icon(Icons.send, color: c.primary)),
                ])),
              ),
            ]),
    );
  }

  Widget _bubble(ColorScheme c, Json m) {
    final me = m['role'] == 'user', ask = _maps(m['proposed_actions']);
    final hits = <Json>[for (final v in (m['hits'] is Map ? (m['hits'] as Map).values : m['hits'] is List ? [m['hits']] : const [])) ..._maps(v is List ? v : null)];
    return Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .84),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: me ? AppConfig.brand : c.surface, borderRadius: BorderRadius.circular(18)),
        child: SelectableText.rich(_words('${m['content']}'), style: TextStyle(height: 1.45, color: me ? Colors.white : c.onSurface)),
      ),
      for (final x in hits)
        Container(
          margin: const EdgeInsets.only(bottom: 6, right: 40),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14)),
          child: Material(type: MaterialType.transparency, child: ListTile(dense: true, leading: Avatar('${x['picture'] ?? x['image'] ?? x['avatar'] ?? ''}', 18), title: Text('${x['name'] ?? x['title'] ?? x['label'] ?? x['text'] ?? 'Open'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), trailing: const Icon(Icons.chevron_right), onTap: '${x['url'] ?? ''}'.isEmpty ? null : () => Native.open('${x['url']}'))),
        ),
      if (ask.isNotEmpty) Wrap(spacing: 8, children: [for (final x in ask) ...[FilledButton(onPressed: () => _do(m, x, true), child: Text('${x['label']}')), OutlinedButton(onPressed: () => _do(m, x, false), child: const Text('No'))]]),
    ]);
  }

  /// **bold** and # titles, the only marks the answers use often.
  static TextSpan _words(String s) {
    final p = s.replaceAllMapped(RegExp(r'^#{1,4} (.+)$', multiLine: true), (m) => '**${m[1]}**').replaceAll(RegExp(r'^[*-] ', multiLine: true), '• ').split('**');
    return TextSpan(children: [for (final (i, x) in p.indexed) TextSpan(text: x, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null)]);
  }
}
