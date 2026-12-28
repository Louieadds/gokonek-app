import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'look.dart';
import 'pagecare.dart';
import 'place.dart';
import 'post.dart';
import 'profile.dart';
import 'save.dart';
import 'video.dart';
import 'wallet.dart' show fileSize;
import 'widgets.dart';
import 'stars.dart';
import 'site.dart';

/// Messages: the list of chats.
class ChatsScreen extends StatefulWidget {
  final Paged data;
  const ChatsScreen(this.data, {super.key});
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  Paged get data => widget.data;
  final _q = TextEditingController();
  String _show = '';
  @override
  void dispose() { _q.dispose(); super.dispose(); }
  bool _fits(Json x) => (_show.isEmpty || (_show == 'unread' ? x['unread'] == true : x['group'] == true)) && (_q.text.trim().isEmpty || '${x['name']} ${x['last']}'.toLowerCase().contains(_q.text.trim().toLowerCase()));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 4),
          child: Row(children: [
            const Expanded(child: Text('Messages', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            IconButton(tooltip: 'New message or group', icon: const Icon(Icons.edit_square), onPressed: () => newChat(context, data)),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 4), child: TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: InputDecoration(isDense: true, filled: true, hintText: 'Search messages', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
        Pills([for (final (v, l) in const [('', 'All'), ('unread', 'Unread'), ('group', 'Groups')]) (l, _show == v, () => setState(() => _show = v)), ('Channels', false, () => Native.open('${AppConfig.site}/chat')), ('GoBusiness', false, () => Native.open('${AppConfig.site}/gobusiness/deals'))]),
        Expanded(
          child: PagedList(
            data,
            empty: 'No messages yet',
            item: (_, x, __) {
              if (!_fits(x)) return const SizedBox();
              final unread = x['unread'] == true;
              return ListTile(
                leading: Stack(children: [
                  Avatar('${x['avatar']}', 25),
                  if (x['online'] == true) Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 7, backgroundColor: c.surface, child: const CircleAvatar(radius: 5, backgroundColor: Color(0xFF2EB85C)))),
                ]),
                title: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                subtitle: Text('${x['last']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: unread ? FontWeight.w700 : null, color: unread ? c.onSurface : null)),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(ago(x['ago']), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                  if (unread) const Padding(padding: EdgeInsets.only(top: 6), child: CircleAvatar(radius: 5, backgroundColor: AppConfig.brand)),
                ]),
                onTap: () {
                  x['unread'] = false;
                  data.changed();
                  Native.push(ChatPage(chat: x['id'] as int, to: x['uid'] as int? ?? 0, name: '${x['name']}', avatar: '${x['avatar']}')).then((_) => data.refresh());
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// One friend: their chat. Two or more: a new group.
Future<void> newChat(BuildContext context, Paged data) async {
  final l = await Native.push<List<Json>>(const PickPeople(title: 'New message or group', button: 'Next'));
  if (l == null || l.isEmpty || !context.mounted) return;
  if (l.length == 1) { Native.push(ChatPage(to: l.first['id'] as int, name: '${l.first['name']}', avatar: '${l.first['pic']}')); return; }
  final name = await askText(context, 'Name of the group', lines: 1, max: 60, button: 'Create', hint: 'Family, Team, Classmates…');
  if (name == null || !context.mounted) return;
  try {
    final r = await GkApi.chatPlus('create', {'name': name, 'ids': [for (final p in l) '${p['id']}'].join(',')});
    data.refresh();
    if (r['cid'] is int) Native.push(ChatPage(chat: r['cid'] as int, name: name));
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}

/// One chat. Checks for new messages every few seconds while it is open.
class ChatPage extends StatefulWidget {
  final int? chat;
  final int to;
  final String name, avatar;
  const ChatPage({super.key, this.chat, this.to = 0, this.name = '', this.avatar = ''});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  late int? _id = widget.chat;
  late String _name = widget.name, _pic = widget.avatar; // of a first chat, before there is a conversation
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<Json> _m = [];
  final List<Json> _out = []; // on their way
  Json _chat = {}, _care = {}; // care: the tools of a page's team
  bool _tools = false; // the website can delete for me, delete all and take spam reports
  List _faces = const []; // [key, emoji, name]: the reactions the website offers
  String _typing = '', _seen = '', _key = '';
  DateTime _told = DateTime(2000);
  Timer? _quiet;
  bool _more = false, _loaded = false, _older = false, _busy = false;
  int _page = 0;
  String _last = '';
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _text.addListener(_tell);
    _scroll.addListener(() { if (_scroll.position.extentAfter < 400) _loadOlder(); });
    _load();
    _start();
  }

  void _start() => _tick ??= Timer.periodic(const Duration(seconds: 4), (_) { if (!HoldSuper.now) _load(); });

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) { _load(); _start(); } else { _tick?.cancel(); _tick = null; }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _quiet?.cancel();
    if (_told.year > 2000) _typingNow(false);
    if (Native.chatOpen == _id) Native.chatOpen = null;
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// "is typing…" on the other side.
  void _typingNow(bool on) { if (_id != null) GkApi.post('/includes/ajax/chat/actions.php', {'do': 'typing', 'conversation_id': '$_id', 'is_typing': on ? '1' : '0'}).ignore(); }
  void _tell() {
    if (_text.text.trim().isEmpty) return;
    _quiet?.cancel();
    _quiet = Timer(const Duration(seconds: 5), () { _told = DateTime(2000); _typingNow(false); });
    if (DateTime.now().difference(_told).inSeconds < 8) return;
    _told = DateTime.now();
    _typingNow(true);
  }

  Future<void> _menu(String pick) async {
    try {
      switch (pick) {
        case 'name':
          final t = await askText(context, 'Name of the group', text: '${_chat['name']}', lines: 1, max: 60);
          if (t == null || t.isEmpty) return;
          await GkApi.chatPlus('rename', {'cid': '$_id', 'name': t});
          if (mounted) setState(() => _chat['name'] = t);
        case 'leave':
          if (!await sure(context, 'Leave this group?', 'Leave')) return;
          await GkApi.chatPlus('leave', {'cid': '$_id'});
          if (mounted) Navigator.of(context).pop();
        case 'delete':
          if (!await sure(context, 'Delete this chat?', 'Delete', text: 'It is removed from your messages. The other person keeps theirs.')) return;
          await (_tools ? _tool('clear') : GkApi.post('/includes/ajax/chat/actions.php', {'do': 'delete', 'conversation_id': '$_id'}));
          if (mounted) Navigator.of(context).pop();
        case 'block':
          await _block();
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<Json> _tool(String action, [Json? m]) => GkApi.post('/includes/ajax/chat/actions.php', {'do': 'gk_message', 'token': _key, 'action': action, 'conversation_id': '$_id', if (m != null) 'message_id': '${m['id']}'});

  Future<void> _block() async {
    if (!await sure(context, 'Block ${_chat['name'] ?? _name}?', 'Block', text: 'You will not get messages from each other, and you will no longer be friends.')) return;
    await GkApi.post('/includes/ajax/chat/actions.php', {'do': 'gb_privacy', 'token': _key, 'action': 'block', 'conversation_id': '$_id'});
    if (!mounted) return;
    Native.say(context, 'Blocked');
    Navigator.of(context).pop();
  }

  Future<void> _hold(Json m) async {
    final text = '${m['text'] ?? ''}', left = (m['unsend'] as int? ?? 0) * 1000 - DateTime.now().millisecondsSinceEpoch, can = m['me'] == true && m['id'] != null && _key.isNotEmpty && left > 0;
    final face = m['id'] != null && m['locked'] != true && _faces.isNotEmpty;
    final tools = _tools && m['id'] != null && _key.isNotEmpty, theirs = tools && m['me'] != true;
    if (text.isEmpty && !can && !face && !tools) return;
    HapticFeedback.selectionClick();
    final pick = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (face)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
            for (final f in _faces.whereType<List>())
              IconButton(
                tooltip: '${f[2]}',
                style: IconButton.styleFrom(minimumSize: const Size(48, 48), padding: EdgeInsets.zero, backgroundColor: m['react'] == f[0] ? AppConfig.brand.withValues(alpha: .2) : null),
                icon: Text('${f[1]}', style: const TextStyle(fontSize: 28)),
                onPressed: () => Navigator.pop(c, 'react:${m['react'] == f[0] ? '' : f[0]}'),
              ),
          ]),
        ),
      if (text.isNotEmpty) ListTile(leading: const Icon(Icons.copy), title: const Text('Copy'), onTap: () => Navigator.pop(c, 'copy')),
      if (can) ListTile(leading: const Icon(Icons.undo), title: const Text('Unsend for everyone'), onTap: () => Navigator.pop(c, 'unsend')),
      if (tools) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete for me'), onTap: () => Navigator.pop(c, 'hide')),
      if (theirs) ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('Report spam'), onTap: () => Navigator.pop(c, 'report')),
      if (theirs && _chat['group'] != true) ListTile(leading: const Icon(Icons.block), title: const Text('Block'), onTap: () => Navigator.pop(c, 'block')),
      if (tools) ListTile(leading: Icon(Icons.delete_sweep_outlined, color: Theme.of(c).colorScheme.error), title: Text('Delete all', style: TextStyle(color: Theme.of(c).colorScheme.error)), onTap: () => Navigator.pop(c, 'clear')),
    ]))));
    if (pick == 'copy') { await Clipboard.setData(ClipboardData(text: text)); if (mounted) Native.say(context, 'Copied'); }
    if (pick != null && pick.startsWith('react:')) return _react(m, pick.substring(6));
    if (!mounted) return;
    try {
      switch (pick) {
        case 'hide':
          await _tool('hide', m);
          if (mounted) setState(() => _m.remove(m));
        case 'report':
          if (!await sure(context, 'Report this message as spam?', 'Report', text: 'The GoKonek team will read this message. The sender will not know it was you.')) return;
          await _tool('report', m);
          if (mounted) Native.say(context, 'Thank you. The GoKonek team will check it.');
        case 'block':
          await _block();
        case 'clear':
          if (!await sure(context, 'Delete all messages?', 'Delete all', text: 'They are removed from your account only. The other person keeps theirs. This cannot be undone.')) return;
          await _tool('clear');
          if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (pick != 'unsend') return;
    try {
      await GkApi.post('/includes/ajax/chat/actions.php', {'do': 'gb_privacy', 'token': _key, 'action': 'unsend', 'conversation_id': '$_id', 'message_id': '${m['id']}'});
      if (mounted) setState(() => _m.remove(m));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  /// Held for 2 seconds: a Superlike, where this chat has it.
  VoidCallback? _star(Json m) => m['id'] == null || m['locked'] == true || !_faces.whereType<List>().any((f) => f[0] == 'super') ? null : () => m['react'] == 'super' ? starBurst(context) : _react(m, 'super');

  /// The small menu of an opened picture of a chat, besides Download.
  List<PicAct> _picActs(Json m) {
    if (m['id'] == null || _key.isEmpty) return const [];
    void out() { if (mounted) setState(() => _m.removeWhere((x) => x['id'] == m['id'])); }
    return [
      if (_tools) PicAct(Icons.delete_outline, 'Delete for me', (c) async {
        if (!await sure(c, 'Delete this picture?', 'Delete', text: 'It is removed from your chat only. The others keep theirs.')) return false;
        await _tool('hide', m);
        out();
        return true;
      }),
      if (m['me'] == true && (m['unsend'] as int? ?? 0) * 1000 > DateTime.now().millisecondsSinceEpoch) PicAct(Icons.undo, 'Unsend for everyone', (c) async {
        if (!await sure(c, 'Unsend this picture?', 'Unsend', text: 'It is removed for everyone in this chat.')) return false;
        await GkApi.post('/includes/ajax/chat/actions.php', {'do': 'gb_privacy', 'token': _key, 'action': 'unsend', 'conversation_id': '$_id', 'message_id': '${m['id']}'});
        out();
        return true;
      }),
    ];
  }

  /// Shown at once; the website's answer has the full count. The same one again takes it off.
  Future<void> _react(Json m, String k) async {
    final was = m['react'], marks = m['marks'];
    final f = _faces.whereType<List>().where((x) => x[0] == k).firstOrNull;
    void put(dynamic mine, dynamic l) { for (final x in _m) { if (x['id'] == m['id']) { x['react'] = mine; x['marks'] = l; } } }
    setState(() => put(k, f == null ? const [] : [[f[1], 1]]));
    if (k == 'super') StarSeen.put('m${m['id']}', starsIn(marks) + 1);
    if (k == 'newyear') StarSeen.put('Fm${m['id']}', starsIn(marks, '🎆') + 1);
    celebrate(context, k);
    try {
      final s = (await GkApi.post('/includes/ajax/chat/actions.php', {'do': 'react', 'message_id': '${m['id']}', 'reaction': k}))['state'];
      if (mounted && s is Map) setState(() => put(s['mine'], s['marks']));
    } catch (e) {
      if (mounted) { setState(() => put(was, marks)); Native.say(context, e); }
    }
  }

  int get _uid => _chat['uid'] as int? ?? widget.to;

  static List<Json> _list(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];

  Future<void> _load() async {
    if (_busy) return;
    if (!_loaded && _m.isEmpty) {
      // the last messages of this chat, kept on the phone
      final j = await Saved.read('chat_${_id ?? 'u${widget.to}'}');
      if (!mounted) return;
      if (j != null && _m.isEmpty) setState(() { _m = _list(j['messages']); _chat = Map<String, dynamic>.from(j['chat'] as Map? ?? {}); });
    }
    // behind another page or the website: do not mark messages as read
    if (_loaded && (ModalRoute.of(context)?.isCurrent == false || Native.front.value == -2)) return;
    _busy = true;
    try {
      final j = await GkApi.get('chat', _id != null ? {'id': '$_id'} : {'uid': '${widget.to}'});
      if (!mounted) return;
      if (j['ok'] != true) { setState(() => _error = '${j['error'] ?? 'This chat is not available.'}'); return; }
      final fresh = _list(j['messages']);
      final c = j['chat'] is Map ? Map<String, dynamic>.from(j['chat'] as Map) : <String, dynamic>{};
      setState(() {
        _chat = c;
        _id = c['id'] as int? ?? _id;
        Native.chatOpen = _id;
        // the newest page is taken as it is (so unsent messages disappear); older pages stay above it
        final from = fresh.isEmpty ? 0 : fresh.first['id'] as int;
        _m = [..._m.where((x) => (x['id'] as int) < from), ...fresh];
        if (_page == 0) _more = j['more'] == true;
        _key = '${j['key'] ?? ''}';
        _faces = j['reacts'] as List? ?? const [];
        _tools = j['tools'] == true;
        _care = j['care'] is Map ? Map<String, dynamic>.from(j['care'] as Map) : {};
        _typing = '${j['typing'] ?? ''}';
        _seen = '${j['seen'] ?? ''}';
        _loaded = true;
        _error = null;
      });
      if (c.isEmpty && _name.isEmpty && widget.to > 0) {
        try { final p = (await GkApi.get('profile', {'id': '${widget.to}'}))['user']; if (mounted && p is Map) setState(() { _name = '${p['name']}'; _pic = '${p['avatar'] ?? ''}'; }); } catch (_) {/* next time */}
      }
      if (fresh.isNotEmpty && _last != '${fresh.last['id']}${fresh.length}') { _last = '${fresh.last['id']}${fresh.length}'; Saved.page('chat_${_id ?? 'u${widget.to}'}', {'chat': c, 'messages': fresh}); }
    } catch (_) {
      if (mounted && !_loaded) setState(() => _error = 'No connection. Trying again…');
    } finally {
      _busy = false;
    }
  }

  Future<void> _loadOlder() async {
    if (_older || !_more || _id == null) return;
    _older = true;
    try {
      final j = await GkApi.get('chat', {'id': '$_id', 'page': '${_page + 1}'});
      if (!mounted || j['ok'] != true) return;
      final have = {for (final x in _m) x['id']};
      setState(() {
        _page++;
        _more = j['more'] == true;
        _m = [..._list(j['messages']).where((x) => have.add(x['id'])), ..._m];
      });
    } catch (_) {/* scrolling again tries again */} finally {
      _older = false;
    }
  }

  Future<void> _send({XFile? picture, String? voice, XFile? file, String? say, Json? again}) async {
    final text = again != null ? '${again['text']}' : say ?? (picture != null || voice != null || file != null ? '' : _text.text.trim());
    if (text.isEmpty && picture == null && voice == null && file == null && again == null) return;
    final m = again ?? <String, dynamic>{'text': text, 'me': true, 'picture': picture, 'record': voice, 'doc': file};
    if (again == null && picture == null && voice == null && file == null && say == null) { _text.clear(); _quiet?.cancel(); _told = DateTime(2000); }
    setState(() { m['failed'] = null; if (again == null) _out.add(m); });
    try {
      final x = m['picture'] as XFile?;
      final photo = x == null ? null : await GkApi.uploadPhoto(x.path, x.name);
      final d = m['doc'] as XFile?;
      final doc = d == null ? null : (await GkApi.upload(d.path, d.name, type: 'file', handle: 'chat'), d.name);
      final r = await GkApi.message(chat: _id, to: widget.to, text: text, file: doc, photo: photo, voice: m['record'] == null ? null : await GkApi.uploadVoice('${m['record']}'));
      _id ??= int.tryParse('${r['conversation_id']}');
      _busy = false;
      await _load();
      if (mounted) setState(() => _out.remove(m));
    } catch (e) {
      if (mounted) setState(() => m['failed'] = e is GkError ? e.message : 'Not sent. Tap to try again.');
    }
  }

  /// PDF, Word, Excel, PowerPoint, text or ZIP, up to 5 MB. The website checks it again.
  Future<void> _file() async {
    const kinds = {
      'pdf': ('application/pdf', 'com.adobe.pdf'), 'doc': ('application/msword', 'com.microsoft.word.doc'), 'docx': ('application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'org.openxmlformats.wordprocessingml.document'),
      'xls': ('application/vnd.ms-excel', 'com.microsoft.excel.xls'), 'xlsx': ('application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'org.openxmlformats.spreadsheetml.sheet'),
      'ppt': ('application/vnd.ms-powerpoint', 'com.microsoft.powerpoint.ppt'), 'pptx': ('application/vnd.openxmlformats-officedocument.presentationml.presentation', 'org.openxmlformats.presentationml.presentation'),
      'txt': ('text/plain', 'public.plain-text'), 'csv': ('text/csv', 'public.comma-separated-values-text'), 'zip': ('application/zip', 'public.zip-archive'),
    };
    try {
      final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: 'File', extensions: [...kinds.keys], mimeTypes: [for (final k in kinds.values) k.$1], uniformTypeIdentifiers: [for (final k in kinds.values) k.$2])]);
      if (f == null || !mounted) return;
      if (!kinds.containsKey(f.name.split('.').last.toLowerCase())) throw const GkError('Choose a PDF, Word, Excel, PowerPoint, text or ZIP file.');
      if (!kIsWeb && await File(f.path).length() > 5242880) throw const GkError('The file is too big. The limit is 5 MB.');
      if (mounted) await _send(file: f);
    } catch (e) {
      if (mounted) Native.say(context, e is GkError ? e : 'The file could not be opened.');
    }
  }

  Future<void> _place() async {
    final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Share your location?'), content: const Text('Everyone in this chat will see where you are now.'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Share'))]));
    if (yes != true || !mounted) return;
    Native.say(context, 'Finding your location…');
    final p = await whereAmI();
    if (!mounted) return;
    if (p == null) return Native.say(context, 'Your location is not available. Turn on location, then try again.');
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await _send(say: '📍 My location\nhttps://www.google.com/maps?q=${p.$1.toStringAsFixed(6)},${p.$2.toStringAsFixed(6)}');
  }

  /// One tap: sends the emoji when the box is empty, or adds it to what is being written.
  void _tapEmoji(String e) {
    if (_text.text.trim().isEmpty) { _send(say: e); return; }
    final t = _text.text + e;
    _text.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }

  Future<void> _photo(ImageSource from) async {
    final x = await ImagePicker().pickImage(source: from, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (x != null && mounted) await _send(picture: x);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final group = _chat['group'] == true;
    final all = [..._out.reversed, ..._m.reversed];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: widget.to > 0 && !group ? () => Native.push(ProfilePage(id: widget.to)) : null,
          child: Row(children: [
            Avatar('${_chat['avatar'] ?? _pic}', 18),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_chat['name'] ?? _name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (_typing.isNotEmpty || _chat['online'] == true) Text(_typing.isNotEmpty ? '$_typing is typing…' : 'Active now', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ])),
          ]),
        ),
        actions: [
          if (_uid > 0 && !group) IconButton(tooltip: 'Call', icon: const Icon(Icons.call_outlined), onPressed: () => Native.call(_uid, '${_chat['name'] ?? _name}', '${_chat['avatar'] ?? _pic}', false)),
          if (_uid > 0 && !group) IconButton(tooltip: 'Video call', icon: const Icon(Icons.videocam_outlined), onPressed: () => Native.call(_uid, '${_chat['name'] ?? _name}', '${_chat['avatar'] ?? _pic}', true)),
          if (_id != null)
            PopupMenuButton<String>(tooltip: 'More', onSelected: _menu, itemBuilder: (_) => [
              if (group) const PopupMenuItem(value: 'name', child: Text('Rename group')),
              if (group) const PopupMenuItem(value: 'leave', child: Text('Leave group')),
              if (!group && _key.isNotEmpty) const PopupMenuItem(value: 'block', child: Text('Block')),
              const PopupMenuItem(value: 'delete', child: Text('Delete chat')),
            ]),
        ],
      ),
      body: Column(children: [
        if (_chat['deal'] is Map) Material(color: c.primary.withValues(alpha: .08), child: ListTile(
          dense: true,
          leading: Icon(Icons.handshake_outlined, color: c.primary),
          title: Text('${(_chat['deal'] as Map)['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: '${(_chat['deal'] as Map)['stage']}'.isEmpty ? null : Text('GoBusiness deal: ${(_chat['deal'] as Map)['stage']}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Native.open('${(_chat['deal'] as Map)['url']}'),
        )),
        if ('${_chat['price'] ?? ''}'.isNotEmpty) Container(width: double.infinity, color: const Color(0xFFB45309).withValues(alpha: .12), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: Text('Each message here costs ${_chat['price']} from your wallet.', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
        if (_care.isNotEmpty) PageChatBar(_care, put: (s) => _text.value = TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length)), done: _load),
        Expanded(
          child: !_loaded && _out.isEmpty && _m.isEmpty
              ? Center(child: _error == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
              : ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  itemCount: all.length + 1,
                  itemBuilder: (_, i) {
                    if (i == all.length) return all.isEmpty ? Padding(padding: const EdgeInsets.all(30), child: Text('Say hello 👋', textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant))) : const SizedBox(height: 8);
                    return _bubble(context, all[i], group, i == _out.length && all[i]['me'] == true && _seen.isNotEmpty);
                  },
                ),
        ),
        Material(
          color: c.surface,
          elevation: 6,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 6, 2, 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  height: 42,
                  child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [
                    for (final (icon, name, go) in [(Icons.attach_file, 'File', _file), (Icons.location_on_outlined, 'Location', _place)])
                      Padding(padding: const EdgeInsets.only(right: 6), child: ActionChip(visualDensity: VisualDensity.compact, avatar: Icon(icon, size: 18, color: c.primary), label: Text(name), onPressed: go)),
                    for (final e in const ['❤️', '😂', '😮', '😍', '😢', '🔥', '👏', '🙏', '🥳'])
                      Semantics(button: true, label: 'Send $e', excludeSemantics: true, child: InkWell(key: ValueKey('quick $e'), borderRadius: BorderRadius.circular(21), onTap: () => _tapEmoji(e), child: SizedBox(width: 42, child: Center(child: Text(e, style: const TextStyle(fontSize: 23)))))),
                  ]),
                ),
                Row(children: [
                IconButton(tooltip: 'Camera', visualDensity: VisualDensity.compact, icon: Icon(Icons.photo_camera_outlined, color: c.primary), onPressed: () => _photo(ImageSource.camera)),
                IconButton(tooltip: 'Send a photo', visualDensity: VisualDensity.compact, icon: Icon(Icons.photo_outlined, color: c.primary), onPressed: () => _photo(ImageSource.gallery)),
                Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(isDense: true, hintText: 'Message', filled: true, suffixIcon: IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined), onPressed: () => pickEmoji(context, _text)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                ListenableBuilder(listenable: _text, builder: (_, __) => _text.text.trim().isEmpty
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(tooltip: 'Voice message', visualDensity: VisualDensity.compact, icon: Icon(Icons.mic, color: c.primary), onPressed: () async { final v = await recordVoice(context); if (v != null && mounted) _send(voice: v); }),
                        IconButton(tooltip: 'Like', visualDensity: VisualDensity.compact, icon: Icon(Icons.thumb_up, color: c.primary), onPressed: () => _send(say: '👍')),
                      ])
                    : IconButton(tooltip: 'Send', icon: Icon(Icons.send, color: c.primary), onPressed: () => _send())),
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _bubble(BuildContext context, Json m, bool group, bool seen) {
    final c = Theme.of(context).colorScheme, me = m['me'] == true, sending = m['id'] == null, failed = m['failed'] as String?;
    final file = m['file'] as Map?, doc = m['doc'] as XFile?, product = m['product'] as Map?;
    final place = RegExp(r'^📍[^\n]*\s+(https://www\.google\.com/maps\?q=-?[\d.]+,-?[\d.]+)$').firstMatch('${m['text'] ?? ''}'.trim())?.group(1);
    final text = file != null || place != null ? '' : '${m['text'] ?? ''}';
    Widget card(IconData icon, String title, String more, VoidCallback? tap) => Material(
      color: me ? AppConfig.brand.withValues(alpha: sending ? .55 : 1) : c.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: tap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: me ? Colors.white : c.primary),
        const SizedBox(width: 10),
        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: me ? Colors.white : c.onSurface)),
          Text(more, style: TextStyle(fontSize: 12.5, color: me ? Colors.white : c.onSurfaceVariant)),
        ])),
      ]))),
    );
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        child: HoldSuper(less: () => _hold(m), more: _star(m), child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (group && !me) Padding(padding: const EdgeInsets.only(left: 10, bottom: 2), child: Text('${m['name']}', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant))),
            if (text.isNotEmpty)
              GestureDetector(
                onTap: failed != null ? () => _send(again: m) : m['locked'] == true ? () => Native.push(SitePage('/messages/$_id', title: 'Paid message')) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: me ? AppConfig.brand.withValues(alpha: sending ? .55 : 1) : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
                  child: _Words(text, TextStyle(fontSize: 15.5, height: 1.3, color: me ? Colors.white : c.onSurface)),
                ),
              ),
            // the website says so when the other person asks for money or a code
            if (!me && '${m['warn'] ?? ''}'.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFCD34D))),
                child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.shield_outlined, size: 17, color: Color(0xFF78350F)),
                  const SizedBox(width: 7),
                  Flexible(child: Text('${m['warn']}', style: const TextStyle(fontSize: 12.5, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFF78350F)))),
                ]),
              ),
            if (place != null) card(Icons.location_on, me ? 'My location' : 'Shared location', failed != null ? 'Tap to try again' : me ? 'Open in Maps' : 'Tap to go there', () { if (failed != null) { _send(again: m); } else if (me) { Native.open(place); } else { final p = place.split('q=').last.split(','); headTo(context, '${m['name'] ?? _chat['name'] ?? ''}', num.parse(p[0]), num.parse(p[1])); } }),
            if (file != null) card(Icons.insert_drive_file_outlined, '${file['name']}', '${fileSize(file['size'] as num? ?? 0)} • Tap to open', () => Native.outside('${file['url']}'))
            else if (sending && doc != null) card(Icons.insert_drive_file_outlined, doc.name, failed != null ? 'Tap to try again' : 'Sending…', failed != null ? () => _send(again: m) : null),
            if (sending && m['record'] != null) TextButton.icon(onPressed: failed != null ? () => _send(again: m) : null, icon: const Icon(Icons.mic), label: Text(failed != null ? 'Voice message' : 'Sending voice message…')),
            if (sending && m['picture'] != null) GestureDetector(onTap: failed != null ? () => _send(again: m) : null, child: Container(width: 160, height: 90, alignment: Alignment.center, decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)), child: failed == null ? const CircularProgressIndicator(strokeWidth: 2.5) : const Icon(Icons.refresh))),
            if ('${m['image'] ?? ''}'.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: m['day'] == true ? 110 : 230, child: PhotoGrid(['${m['image']}'], less: () => _hold(m), more: _star(m), acts: (_) => _picActs(m)))), // a My Day someone replied to: small, like a thumbnail
            if ('${m['video'] ?? ''}'.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 230, child: VideoThumb(const {}, onTap: () => openVideo(context, '${m['video']}')))),
            if ('${m['voice'] ?? ''}'.isNotEmpty) FilledButton.tonalIcon(onPressed: () => openVideo(context, '${m['voice']}'), icon: const Icon(Icons.play_arrow), label: const Text('Voice message')),
            if (product != null)
              GestureDetector(
                onTap: () => Native.push(PostPage(id: product['id'] as int)),
                child: Container(
                  width: 230,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(border: Border.all(color: c.outlineVariant), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if ('${product['image']}'.isNotEmpty) Pic('${product['image']}', height: 130, parts: 2),
                    Padding(padding: const EdgeInsets.all(10), child: Text('${product['name']}\n${product['price']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  ]),
                ),
              ),
            if ((m['marks'] as List? ?? []).isNotEmpty)
              InkWell(
                onTap: () => _hold(m),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  margin: const EdgeInsets.only(top: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(14), border: '${m['react'] ?? ''}'.isEmpty ? null : Border.all(color: AppConfig.brand)),
                  child: StarPop('m${m['id']}', starsIn(m['marks']), party: starsIn(m['marks'], '🎆'), child: Text([for (final x in (m['marks'] as List).whereType<List>()) '${x[0]}${(x[1] as int? ?? 1) > 1 ? ' ${x[1]}' : ''}'].join('  '), style: TextStyle(fontSize: 14, color: c.onSurface))),
                ),
              )
            else if (m['marks'] == null && (m['top'] as List? ?? []).isNotEmpty) Text([for (final r in m['top'] as List) reactions['$r'] ?? ''].join(), style: const TextStyle(fontSize: 15)),
            if ('${m['by'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(8, 2, 8, 0), child: Text('${m['by']}', style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant))),
            if (failed != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(failed, style: TextStyle(fontSize: 12, color: c.error))),
            if (seen) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Seen', style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant))),
          ]),
        )),
      ),
    );
  }
}

/// The text of a message; the links in it open.
class _Words extends StatefulWidget {
  final String text;
  final TextStyle style;
  const _Words(this.text, this.style);
  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  static final _link = RegExp(r'https?://[^\s<>"]*[^\s<>".,;:!?)\]]', caseSensitive: false);
  final _taps = <String, TapGestureRecognizer>{};
  @override
  void dispose() {
    for (final t in _taps.values) { t.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.text, parts = <TextSpan>[];
    var at = 0;
    for (final m in _link.allMatches(t)) {
      final u = m.group(0)!;
      if (m.start > at) parts.add(TextSpan(text: t.substring(at, m.start)));
      parts.add(TextSpan(text: u, style: const TextStyle(decoration: TextDecoration.underline), recognizer: _taps[u] ??= TapGestureRecognizer()..onTap = () => Native.open(u)));
      at = m.end;
    }
    if (parts.isEmpty) return Text(t, style: widget.style);
    return Text.rich(TextSpan(children: [...parts, if (at < t.length) TextSpan(text: t.substring(at))]), style: widget.style);
  }
}
