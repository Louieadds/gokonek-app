import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'profile.dart';
import 'save.dart';
import 'talk.dart';
import 'video.dart';
import 'widgets.dart';
import 'stars.dart';

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Map _map(dynamic m) => m is Map ? m : const {};

/// What the website allows, and its clock (times of the messages are on the server's clock).
class _Set {
  static Json now = {};
  static Duration _off = Duration.zero;
  static Future<void> load() async {
    final j = await GkApi.get('rooms');
    if (j['ok'] != true) throw GkError('${j['error'] ?? 'Group Chat is not available.'}');
    now = j;
    GkApi.roomKey = '${j['key'] ?? ''}';
    final t = DateTime.tryParse('${'${j['now']}'.replaceFirst(' ', 'T')}Z');
    if (t != null) _off = t.difference(DateTime.now().toUtc());
  }
  static bool can(String k) => _map(now['can'])[k] == true;
  static int get uid => now['uid'] as int? ?? 0;
  static String when(dynamic at) => at == null ? '' : ago(since(at, now: DateTime.now().toUtc().add(_off).toIso8601String().split('.').first));
}

IconData _icon(String t) => t == 'channel' ? Icons.campaign_outlined : t == 'private' ? Icons.person : Icons.groups_outlined;

class _Face extends StatelessWidget {
  final Json x;
  final double r;
  const _Face(this.x, this.r);
  @override
  Widget build(BuildContext context) => '${x['photo'] ?? ''}'.startsWith('http') ? Avatar('${x['photo']}', r) : CircleAvatar(radius: r, backgroundColor: Look.blue.withValues(alpha: .14), child: Icon(_icon('${x['type']}'), size: r * 1.05, color: Look.on(context, Look.blue)));
}

/// Group Chat and Channels: the list.
class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  final _q = TextEditingController();
  List<Json> _l = [], _folders = [];
  String _show = '';
  int _folder = 0;
  bool _done = false, _busy = false;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    Saved.read('rooms').then((j) { if (mounted && j != null && _l.isEmpty && !_done) setState(() => _l = _maps(j['chats'])); });
    _load();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) { final s = WidgetsBinding.instance.lifecycleState; if (mounted && ModalRoute.of(context)?.isCurrent != false && Native.front.value != -2 && (s == null || s == AppLifecycleState.resumed)) _load(); });
  }
  @override
  void dispose() { _tick?.cancel(); _q.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (_busy) return;
    _busy = true;
    final arch = _show == 'archived', f = _folder;
    try {
      if (_Set.now.isEmpty || GkApi.roomKey.isEmpty) await _Set.load();
      final j = await GkApi.room('list_chats', {if (arch) 'archived': '1', if (f > 0) 'folder_id': '$f'});
      if (!mounted) return;
      if (arch == (_show == 'archived') && f == _folder) setState(() { _l = _maps(j['chats']); _folders = _maps(j['folders']); _done = true; _error = null; });
      if (!arch && f == 0) Saved.write('rooms', {'chats': _l});
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); } finally { _busy = false; }
  }

  void _to(String s, [int f = 0]) { setState(() { final again = (s == 'archived') != (_show == 'archived') || f != _folder; _show = s; _folder = f; if (again) { _l = []; _done = false; } }); _busy = false; _load(); }

  bool _fits(Json x) => (_show.isEmpty || _show == 'archived' || (_show == 'unread' ? (x['unread'] as int? ?? 0) > 0 : _show == 'channel' ? x['type'] == 'channel' : x['type'] != 'channel' && x['type'] != 'private')) && (_q.text.trim().isEmpty || '${x['title']} ${x['preview']}'.toLowerCase().contains(_q.text.trim().toLowerCase()));

  Future<void> _new() async {
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_Set.can('group')) ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('New group'), subtitle: const Text('Everyone in it can write'), onTap: () => Navigator.pop(c, 'group')),
      if (_Set.can('channel')) ListTile(leading: const Icon(Icons.campaign_outlined), title: const Text('New channel'), subtitle: const Text('Only you and your admins write, others read'), onTap: () => Navigator.pop(c, 'channel')),
    ])));
    if (v == null || !mounted) return;
    final j = await Native.push<Json>(_NewRoom(v));
    if (j != null) { _load(); Native.push(RoomPage(j['chat_id'] as int, first: j)).then((_) => _load()); }
  }

  Future<void> _hold(Json x) async {
    HapticFeedback.selectionClick();
    final muted = x['my_notifications'] == 'none';
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.push_pin_outlined), title: Text(x['is_pinned'] == true ? 'Unpin' : 'Pin on top'), onTap: () => Navigator.pop(c, 'toggle_pin')),
      ListTile(leading: const Icon(Icons.archive_outlined), title: Text(x['is_archived'] == true ? 'Take out of archive' : 'Archive'), onTap: () => Navigator.pop(c, 'toggle_archive')),
      ListTile(leading: Icon(muted ? Icons.notifications_outlined : Icons.notifications_off_outlined), title: Text(muted ? 'Turn notifications on' : 'Mute'), onTap: () => Navigator.pop(c, muted ? 'all' : 'mute')),
    ])));
    if (v == null) return;
    try {
      if (v == 'all' || v == 'mute') { await GkApi.room('set_chat_notifications', {'chat_id': '${x['chat_id']}', 'notifications': v == 'all' ? 'all' : 'none'}); } else { await GkApi.room(v, {'chat_id': '${x['chat_id']}'}); }
      _load();
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, l = _l.where(_fits).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Group Chat & Channels')),
      floatingActionButton: _Set.can('group') || _Set.can('channel') ? FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: const Text('New')) : null,
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 4), child: TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: InputDecoration(isDense: true, filled: true, hintText: 'Search chats', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
        Pills([
          for (final (v, t) in const [('', 'All'), ('unread', 'Unread'), ('group', 'Groups'), ('channel', 'Channels')]) (t, _show == v && _folder == 0, () => _to(v)),
          for (final f in _folders) ('${f['title']}', _folder == f['folder_id'], () => _to('', f['folder_id'] as int? ?? 0)),
          ('Archived', _show == 'archived', () => _to('archived')),
        ]),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 90), itemCount: l.length + 1,
          itemBuilder: (_, i) {
            if (i == l.length) {
              if (_error != null) return Center(child: Padding(padding: const EdgeInsets.all(20), child: TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center))));
              if (!_done) return l.isEmpty ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())) : const SizedBox();
              return l.isNotEmpty ? const SizedBox() : _show == 'archived' ? const Nothing(icon: Icons.archive_outlined, title: 'Nothing archived') : Nothing(icon: Icons.forum_outlined, title: 'No chats here yet', text: 'Start a group for your friends, or a channel for your followers.', button: _Set.can('group') || _Set.can('channel') ? 'Start one' : null, onTap: _new);
            }
            final x = l[i], n = x['unread'] as int? ?? 0, typing = _maps(x['typing']);
            return ListTile(
              leading: _Face(x, 25),
              title: Row(children: [if (x['type'] == 'channel') Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.campaign, size: 17, color: c.primary)), Flexible(child: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w600))), if (x['is_pinned'] == true) Padding(padding: const EdgeInsets.only(left: 5), child: Icon(Icons.push_pin, size: 14, color: c.onSurfaceVariant))]),
              subtitle: Text(typing.isNotEmpty ? '${typing.first['name'] ?? 'Someone'} is typing…' : '${x['preview']}'.isEmpty ? '${x['member_count'] ?? 0} members' : '${x['preview']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: typing.isNotEmpty ? c.primary : null, fontWeight: n > 0 ? FontWeight.w700 : null)),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(_Set.when(x['last_message_at']), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)), if (n > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Badge(backgroundColor: Look.blue, textColor: Colors.white, label: Text(n > 99 ? '99+' : '$n')))]),
              onTap: () { x['unread'] = 0; Native.push(RoomPage(x['chat_id'] as int, first: x)).then((_) => _load()); },
              onLongPress: () => _hold(x),
            );
          },
        ))),
      ]),
    );
  }
}

/// A new group or channel: name, a few words, members.
class _NewRoom extends StatefulWidget {
  final String kind;
  const _NewRoom(this.kind);
  @override
  State<_NewRoom> createState() => _NewRoomState();
}

class _NewRoomState extends State<_NewRoom> {
  final _t = TextEditingController(), _d = TextEditingController();
  List<Json> _who = [];
  bool _busy = false;
  @override
  void dispose() { _t.dispose(); _d.dispose(); super.dispose(); }
  Future<void> _go() async {
    if (_t.text.trim().isEmpty) { Native.say(context, 'Give it a name first.'); return; }
    setState(() => _busy = true);
    try {
      final j = await GkApi.room(widget.kind == 'channel' ? 'create_channel' : 'create_group', {'title': _t.text.trim(), 'description': _d.text.trim(), for (final (i, p) in _who.indexed) 'member_ids[$i]': '${p['id']}'});
      if (mounted) Navigator.of(context).pop(Map<String, dynamic>.from(_map(j['chat'])));
    } catch (e) { if (mounted) { Native.say(context, e); setState(() => _busy = false); } }
  }
  @override
  Widget build(BuildContext context) {
    final ch = widget.kind == 'channel';
    return Scaffold(
      appBar: AppBar(title: Text(ch ? 'New channel' : 'New group')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _t, maxLength: 80, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: ch ? 'Name of the channel' : 'Name of the group')),
        const SizedBox(height: 8),
        TextField(controller: _d, minLines: 2, maxLines: 5, maxLength: 300, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'What is it about? (optional)')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () async { final l = await Native.push<List<Json>>(PickPeople(title: ch ? 'Add subscribers' : 'Add members', button: 'Done')); if (l != null && mounted) setState(() => _who = l); }, icon: const Icon(Icons.person_add_alt), label: Text(_who.isEmpty ? 'Add people' : '${_who.length} chosen')),
        Wrap(spacing: 8, children: [for (final p in _who) InputChip(label: Text('${p['name']}'), onDeleted: () => setState(() => _who = [..._who]..remove(p)))]),
        const SizedBox(height: 20),
        FilledButton(onPressed: _busy ? null : _go, child: Padding(padding: const EdgeInsets.all(12), child: Text(_busy ? 'Creating…' : 'Create'))),
      ]),
    );
  }
}

/// One group or channel.
class RoomPage extends StatefulWidget {
  final int id;
  final Json first;
  const RoomPage(this.id, {super.key, this.first = const {}});
  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> with WidgetsBindingObserver {
  final _t = TextEditingController();
  late Json _chat = widget.first;
  Json _all = {};
  List<Json> _m = [], _topics = [];
  int? _topic; // null: everything
  Json? _reply, _edit;
  bool _busy = false, _done = false, _more = false, _sending = false, _olderBusy = false;
  double? _up;
  List<Json> _typing = [];
  String? _error;
  Timer? _tick;
  DateTime _told = DateTime(2000);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _t.addListener(_tell);
    _start();
    _tick = Timer.periodic(const Duration(seconds: 4), (_) { if (!HoldSuper.now) _poll(); });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.resumed) _poll(); }
  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); _tick?.cancel(); _t.dispose(); super.dispose(); }

  void _tell() {
    if (_t.text.trim().isEmpty || _edit != null || DateTime.now().difference(_told).inSeconds < 8) return;
    _told = DateTime.now();
    GkApi.room('typing', {'chat_id': '${widget.id}', 'is_typing': '1'}).then((_) {}, onError: (_) {});
  }

  /// Who is in the voice and video room now, and the buttons to join.
  void _rooms() {
    final r = _map(_chat['rooms']), pic = '${_chat['photo'] ?? _chat['picture'] ?? ''}', title = '${_chat['title'] ?? ''}';
    showModalBottomSheet<void>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (d) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (k, on, icon, name) in [('voice', _chat['can_voice'] == true, Icons.headset_mic, 'Voice room'), ('video', _chat['can_video'] == true, Icons.videocam, 'Video room')]) if (on) ...[
        ListTile(
          leading: CircleAvatar(backgroundColor: Theme.of(d).colorScheme.primaryContainer, child: Icon(icon)),
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(_maps(r[k]).isEmpty ? 'No one is here yet' : _maps(r[k]).map((x) => '${x['name']}').join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: FilledButton(onPressed: () { Navigator.pop(d); Talk.now.joinRoom(context, widget.id, title, pic, k == 'video'); }, child: Text(_maps(r[k]).isEmpty ? 'Start' : 'Join')),
        ),
      ],
      const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 18), child: Text('Everyone in this chat can join. You can open other pages while you talk.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13))),
    ]))));
  }

  Map<String, String> get _q => {'chat_id': '${widget.id}', if (_topic != null) 'topic_id': '$_topic'};

  Future<void> _start() async {
    try {
      if (_Set.now.isEmpty || GkApi.roomKey.isEmpty) await _Set.load();
      final (a, b) = await (_info(), GkApi.room('list_messages', {..._q, 'limit': '40'})).wait;
      if (!a || !mounted) return;
      final l = _maps(b['messages']);
      setState(() { _m = l; _more = l.length >= 40; _done = true; _error = null; });
    } catch (e) {
      if (!mounted) return;
      final x = e is ParallelWaitError ? _first(e) : e;
      setState(() => _error = x is GkError ? x.message : 'No connection. Tap to try again');
    }
  }
  static Object? _first(ParallelWaitError e) { final x = e.errors; return x is (AsyncError?, AsyncError?) ? (x.$1 ?? x.$2)?.error : null; }

  Future<bool> _info() async {
    final j = await GkApi.room('get_chat', {'chat_id': '${widget.id}'});
    if (!mounted) return false;
    setState(() { _all = j; _chat = Map<String, dynamic>.from(_map(j['chat'])); _topics = _maps(j['topics']); });
    return true;
  }

  Future<void> _poll() async {
    final s = WidgetsBinding.instance.lifecycleState;
    if (_busy || !_done || !mounted || (s != null && s != AppLifecycleState.resumed) || ModalRoute.of(context)?.isCurrent == false || Native.front.value == -2) return;
    _busy = true;
    final topic = _topic;
    try {
      final j = await GkApi.room('poll', {..._q, 'after_id': '${_m.isEmpty ? 0 : _m.last['message_id']}'});
      if (!mounted || topic != _topic) return;
      final have = {for (final x in _m) x['message_id']}, l = _maps(j['messages']).where((x) => have.add(x['message_id'])).toList(), t = _maps(j['typing']);
      if (l.isNotEmpty || t.length != _typing.length) setState(() { _m.addAll(l); _typing = t; });
    } catch (_) {/* next time */} finally { _busy = false; }
  }

  Future<void> _older() async {
    if (_olderBusy || !_more || _m.isEmpty) return;
    _olderBusy = true;
    try {
      final j = await GkApi.room('list_messages', {..._q, 'before_id': '${_m.first['message_id']}', 'limit': '40'}), l = _maps(j['messages']);
      if (mounted) setState(() { _m = [...l, ..._m]; _more = l.length >= 40; });
    } catch (_) {} finally { _olderBusy = false; }
  }

  void _toTopic(int? t) { setState(() { _topic = t; _m = []; _done = false; _reply = null; }); _start(); }

  Future<void> _send({String type = '', String url = ''}) async {
    final text = type.isEmpty ? _t.text.trim() : '';
    if ((text.isEmpty && url.isEmpty) || _sending) return;
    setState(() => _sending = true);
    try {
      if (_edit != null) {
        final j = await GkApi.room('edit_message', {'message_id': '${_edit!['message_id']}', 'message': text});
        if (mounted) { _swap(j['message_row']); _t.clear(); _edit = null; }
      } else {
        final j = await GkApi.room('send_message', {'chat_id': '${widget.id}', 'message': text, if ((_topic ?? 0) > 0) 'topic_id': '$_topic', if (_reply != null) 'reply_to_message_id': '${_reply!['message_id']}', if (type.isNotEmpty) 'media_type': type, if (url.isNotEmpty) 'media_url': url});
        if (mounted) { final m = _map(j['message_row']); if (type.isEmpty) _t.clear(); _reply = null; if (m['message_id'] != null && !_m.any((x) => x['message_id'] == m['message_id'])) _m.add(Map<String, dynamic>.from(m)); }
      }
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _sending = false);
  }

  void _swap(dynamic row) { if (row is! Map) return; final i = _m.indexWhere((x) => x['message_id'] == row['message_id']); if (i >= 0) setState(() => _m[i] = Map<String, dynamic>.from(row)); }

  Future<void> _attach() async {
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (k, i, t) in const [('camera', Icons.photo_camera_outlined, 'Take a photo'), ('photo', Icons.photo_outlined, 'Photo'), ('video', Icons.videocam_outlined, 'Video')]) ListTile(leading: Icon(i), title: Text(t), onTap: () => Navigator.pop(c, k)),
    ])));
    if (v == null) return;
    final p = ImagePicker();
    final x = v == 'video' ? await p.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 10)) : await p.pickImage(source: v == 'camera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 1920, maxHeight: 1920, imageQuality: 86);
    if (x == null || !mounted) return;
    await _file(x.path, x.name, v == 'video' ? 'video' : 'photos', v == 'video' ? 'x-video' : 'x-image', v == 'video' ? 'video' : 'photo');
  }

  Future<void> _file(String path, String name, String type, String handle, String kind) async {
    setState(() => _up = 0);
    try {
      final u = await GkApi.upload(path, name, type: type, handle: handle, onProgress: (v) { if (mounted) setState(() => _up = v); });
      if (mounted) await _send(type: kind, url: u);
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _up = null);
  }

  /// Held for 2 seconds: a Superlike, where this group has it.
  VoidCallback? _star(Json m) {
    if (!{for (final r in _Set.now['reactions'] as List? ?? reactions.keys) '$r'}.contains('super')) return null;
    return () async {
      if (m['i_reaction'] == 'super') return starBurst(context);
      StarSeen.put('r${m['message_id']}', (int.tryParse('${_map(m['reactions'])['super'] ?? 0}') ?? 0) + 1);
      starBurst(context);
      try { _swap((await GkApi.room('react_message', {'message_id': '${m['message_id']}', 'reaction': 'super'}))['message_row']); } catch (e) { if (mounted) Native.say(context, e); }
    };
  }

  /// The small menu of an opened picture, besides Download.
  List<PicAct> _picActs(Json m) => [
        if (m['user_id'] == _Set.uid || const ['owner', 'admin', 'moderator'].contains(_chat['my_role'])) PicAct(Icons.delete_outline, 'Delete for everyone', (c) async {
          if (!await sure(c, 'Delete this picture?', 'Delete')) return false;
          await GkApi.room('delete_message', {'message_id': '${m['message_id']}'});
          if (mounted) setState(() => _m.removeWhere((x) => x['message_id'] == m['message_id']));
          return true;
        }),
      ];

  Future<void> _hold(Json m) async {
    HapticFeedback.selectionClick();
    final mine = m['user_id'] == _Set.uid, staff = const ['owner', 'admin', 'moderator'].contains(_chat['my_role']), text = '${m['message'] ?? ''}', allow = {for (final r in _Set.now['reactions'] as List? ?? reactions.keys) '$r'};
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [for (final r in reactions.entries) if (allow.contains(r.key)) InkWell(borderRadius: BorderRadius.circular(24), onTap: () => Navigator.pop(c, 'r:${r.key}'), child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(shape: BoxShape.circle, color: m['i_reaction'] == r.key ? Look.blue.withValues(alpha: .18) : null), child: Text(r.value, style: const TextStyle(fontSize: 26))))]),
      if (_can) ListTile(leading: const Icon(Icons.reply), title: const Text('Reply'), onTap: () => Navigator.pop(c, 'reply')),
      if (text.isNotEmpty) ListTile(leading: const Icon(Icons.copy), title: const Text('Copy'), onTap: () => Navigator.pop(c, 'copy')),
      ListTile(leading: const Icon(Icons.forward), title: const Text('Forward'), onTap: () => Navigator.pop(c, 'fwd')),
      if (mine && text.isNotEmpty) ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Edit'), onTap: () => Navigator.pop(c, 'edit')),
      if (mine || staff) ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete for everyone'), onTap: () => Navigator.pop(c, 'del')),
    ])));
    if (v == null || !mounted) return;
    final id = {'message_id': '${m['message_id']}'};
    try {
      for (final k in const ['super', 'newyear']) {
        if (v != 'r:$k' || m['i_reaction'] == k) continue;
        StarSeen.put('${k == 'super' ? '' : 'F'}r${m['message_id']}', (int.tryParse('${_map(m['reactions'])[k] ?? 0}') ?? 0) + 1);
        celebrate(context, k);
      }
      if (v.startsWith('r:')) _swap((await GkApi.room('react_message', {...id, 'reaction': v.substring(2)}))['message_row']);
      if (v == 'reply') setState(() { _reply = m; _edit = null; });
      if (v == 'copy') { await Clipboard.setData(ClipboardData(text: text)); if (mounted) Native.say(context, 'Copied'); }
      if (v == 'edit') setState(() { _edit = m; _reply = null; _t.text = text; });
      if (v == 'del' && await sure(context, 'Delete this message?', 'Delete')) { await GkApi.room('delete_message', id); if (mounted) setState(() => _m.remove(m)); }
      if (v == 'fwd') {
        final l = _maps((await GkApi.room('list_chats'))['chats']);
        if (!mounted) return;
        final to = await chooseOne(context, 'Forward to', [for (final x in l) ['${x['chat_id']}', '${x['title']}']], '');
        if (to != null) { await GkApi.room('forward_message', {...id, 'chat_id': to}); if (mounted) Native.say(context, 'Forwarded'); if (to == '${widget.id}') _poll(); }
      }
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  bool get _can { final r = '${_chat['my_role']}'; return _chat['type'] == 'channel' ? const ['owner', 'admin', 'moderator'].contains(r) : r != 'restricted' && r != 'banned'; }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, l = _m.reversed.toList(), rooms = _map(_chat['rooms']), live = _maps(rooms['voice']).length + _maps(rooms['video']).length, n = _chat['member_count'] as int? ?? 0;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(onTap: _all.isEmpty ? null : () => Native.push(RoomInfoPage(widget.id, _all)).then((_) { if (mounted) _info().ignore(); }), child: Row(children: [_Face(_chat, 18), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_chat['title'] ?? 'Chat'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
          Text(_typing.isNotEmpty ? '${_typing.first['name'] ?? 'Someone'} is typing…' : _chat['type'] == 'private' ? 'Private chat' : '$n ${_chat['type'] == 'channel' ? 'subscriber' : 'member'}${n == 1 ? '' : 's'}', maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.onSurfaceVariant)),
        ]))])),
        actions: [if (_chat['can_voice'] == true || _chat['can_video'] == true) IconButton(tooltip: 'Voice and video room', icon: Badge(isLabelVisible: live > 0, label: Text('$live'), child: const Icon(Icons.headset_mic_outlined)), onPressed: _rooms)],
      ),
      body: Column(children: [
        if (_topics.isNotEmpty) Pills([('All', _topic == null, () => _toTopic(null)), ('General', _topic == 0, () => _toTopic(0)), for (final t in _topics) ('${t['title']}', _topic == t['topic_id'], () => _toTopic(t['topic_id'] as int))]),
        Expanded(child: !_done
            ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _start, child: Text(_error!, textAlign: TextAlign.center)))
            : NotificationListener<ScrollNotification>(
                onNotification: (s) { if (s.metrics.extentAfter < 400) _older(); return false; },
                child: ListView.builder(reverse: true, padding: const EdgeInsets.fromLTRB(10, 10, 12, 10), itemCount: l.length + 1, itemBuilder: (_, i) {
                  if (i == l.length) return Padding(padding: const EdgeInsets.all(24), child: _more ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))) : Text(l.isEmpty ? (_can ? 'Write the first message 👋' : 'Nothing posted yet') : 'The start of this chat', textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)));
                  return _bubble(context, l[i], i + 1 < l.length ? l[i + 1] : null);
                }),
              )),
        if (_up != null) LinearProgressIndicator(value: _up == 0 ? null : _up),
        Material(color: c.surface, elevation: 6, child: SafeArea(top: false, child: _chat.isEmpty || !_can
            ? Padding(padding: const EdgeInsets.all(16), child: Text(_chat.isEmpty ? '' : _chat['type'] == 'channel' ? 'Only admins write in this channel' : 'You cannot write in this chat', textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)))
            : Column(mainAxisSize: MainAxisSize.min, children: [
                if (_reply != null || _edit != null) Container(padding: const EdgeInsets.fromLTRB(14, 6, 4, 0), child: Row(children: [Icon(_edit != null ? Icons.edit : Icons.reply, size: 18, color: c.primary), const SizedBox(width: 8), Expanded(child: Text('${_edit != null ? 'Editing' : _map(_reply!['user'])['name']}: ${_said(_edit ?? _reply!)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))), IconButton(tooltip: 'Cancel', icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() { if (_edit != null) _t.clear(); _edit = _reply = null; }))])),
                Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 6), child: Row(children: [
                  IconButton(tooltip: 'Add a photo or video', icon: Icon(Icons.add_circle_outline, color: c.primary), onPressed: _up != null ? null : _attach),
                  Expanded(child: TextField(controller: _t, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, inputFormatters: [LengthLimitingTextInputFormatter(_Set.now['max'] as int? ?? 4000)], decoration: InputDecoration(isDense: true, hintText: _chat['type'] == 'channel' ? 'Post to the channel' : 'Message', filled: true, suffixIcon: IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined), onPressed: () => pickEmoji(context, _t)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                  ListenableBuilder(listenable: _t, builder: (_, __) => _t.text.trim().isEmpty
                      ? IconButton(tooltip: 'Voice message', icon: Icon(Icons.mic, color: c.primary), onPressed: _up != null ? null : () async { final v = await recordVoice(context); if (v != null && mounted) _file(v, v.split('/').last, 'audio', 'voice_notes', 'voice'); })
                      : IconButton(tooltip: _edit != null ? 'Save' : 'Send', icon: Icon(_edit != null ? Icons.check : Icons.send, color: c.primary), onPressed: _sending ? null : () => _send())),
                ])),
              ]))),
      ]),
    );
  }

  static String _said(Map m) => '${m['message'] ?? ''}'.isNotEmpty ? '${m['message']}' : const {'photo': 'Photo', 'video': 'Video', 'voice': 'Voice message', 'audio': 'Audio', 'file': 'File', 'location': 'Location'}['${m['media_type']}'] ?? '${m['preview'] ?? 'Message'}';

  Widget _bubble(BuildContext context, Json m, Json? before) {
    final c = Theme.of(context).colorScheme, me = m['user_id'] == _Set.uid, u = _map(m['user']), text = '${m['message'] ?? ''}', type = '${m['media_type'] ?? ''}', src = '${m['media_src'] ?? ''}', r = _map(m['reply']), re = _map(m['reactions']), first = before == null || before['user_id'] != m['user_id'];
    final ink = me ? Colors.white : c.onSurface;
    return Padding(
      padding: EdgeInsets.only(top: first ? 10 : 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: me ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
        if (!me) SizedBox(width: 38, child: first ? Align(alignment: Alignment.centerLeft, child: InkWell(onTap: () => Native.push(ProfilePage(id: m['user_id'] as int)), child: Avatar('${u['picture']}', 15))) : null),
        Flexible(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .76), child: HoldSuper(less: () => _hold(m), more: _star(m), child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          if (!me && first) Padding(padding: const EdgeInsets.only(left: 4, bottom: 2), child: Text('${u['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primary))),
          if (m['is_forward'] == true) Text('Forwarded', style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: c.onSurfaceVariant)),
          if (r.isNotEmpty) Container(margin: const EdgeInsets.only(bottom: 2), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(border: Border(left: BorderSide(color: c.primary, width: 3)), color: c.surfaceContainerHighest.withValues(alpha: .6)), child: Text('${r['name'] ?? _map(r['user'])['name'] ?? ''}: ${_said(r)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
          if (type == 'photo') ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 240, child: PhotoGrid([src], less: () => _hold(m), more: _star(m), acts: (_) => _picActs(m))))
          else if (type == 'video') ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 240, child: VideoThumb(const {}, onTap: () => openVideo(context, src))))
          else if (type == 'voice' || type == 'audio') FilledButton.tonalIcon(onPressed: () => openVideo(context, src), icon: const Icon(Icons.play_arrow), label: Text(type == 'voice' ? 'Voice message' : 'Audio'))
          else if (type.isNotEmpty) FilledButton.tonalIcon(onPressed: () => Native.open(type == 'location' && !src.startsWith('http') ? 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(src)}' : src), icon: Icon(type == 'location' ? Icons.place_outlined : Icons.insert_drive_file_outlined), label: Text(type == 'location' ? 'Location' : 'File')),
          if (text.isNotEmpty) Container(margin: EdgeInsets.only(top: type.isEmpty ? 0 : 3), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: me ? Look.blue : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)), child: Text(text, style: TextStyle(fontSize: 15.5, height: 1.3, color: ink))),
          if (re.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Wrap(spacing: 4, runSpacing: 4, children: [for (final e in re.entries) InkWell(borderRadius: BorderRadius.circular(12), onTap: () async { try { _swap((await GkApi.room('react_message', {'message_id': '${m['message_id']}', 'reaction': '${e.key}'}))['message_row']); } catch (x) { if (context.mounted) Native.say(context, x); } }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: m['i_reaction'] == e.key ? c.secondaryContainer : c.surfaceContainerHighest), child: StarPop('r${m['message_id']}', e.key == 'super' ? int.tryParse('${e.value}') ?? 0 : 0, party: e.key == 'newyear' ? int.tryParse('${e.value}') ?? 0 : 0, child: Text('${reactions['${e.key}'] ?? '👍'} ${e.value}', style: const TextStyle(fontSize: 12.5)))))])),
          Padding(padding: const EdgeInsets.only(top: 1, left: 4, right: 4), child: Text('${_Set.when(m['created_at'])}${m['is_edited'] == true ? ' · edited' : ''}', style: TextStyle(fontSize: 11, color: c.onSurfaceVariant))),
        ])))),
      ]),
    );
  }
}

/// About a group or channel: members, topics and its settings.
class RoomInfoPage extends StatefulWidget {
  final int id;
  final Json all;
  const RoomInfoPage(this.id, this.all, {super.key});
  @override
  State<RoomInfoPage> createState() => _RoomInfoPageState();
}

class _RoomInfoPageState extends State<RoomInfoPage> {
  late Json _chat = Map<String, dynamic>.from(_map(widget.all['chat']));
  late List<Json> _members = _maps(widget.all['members']), _topics = _maps(widget.all['topics']);

  Future<void> _do(String a, Map<String, String> b) async {
    try {
      final j = await GkApi.room(a, {'chat_id': '${widget.id}', ...b});
      if (!mounted) return;
      setState(() {
        if (j['chat'] is Map) _chat = Map<String, dynamic>.from(j['chat'] as Map);
        if (j['members'] is List) _members = _maps(j['members']);
        if (j['topics'] is List) _topics = _maps(j['topics']);
        if (j['topic'] is Map) _topics = [..._topics, Map<String, dynamic>.from(j['topic'] as Map)];
        if (j['notifications'] is String) _chat['my_notifications'] = j['notifications'];
      });
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _role(Json m) async {
    final v = await chooseOne(context, '${m['name']}', [for (final (k, l) in [('admin', 'Admin'), ('moderator', 'Moderator'), (_chat['type'] == 'channel' ? 'subscriber' : 'member', _chat['type'] == 'channel' ? 'Subscriber' : 'Member'), ('restricted', 'Can only read')]) [k, l]], '${m['role']}');
    if (v == null || !mounted || v == m['role']) return;
    await _do('set_member_role', {'user_id': '${m['user_id']}', 'role': v});
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, admin = _chat['can_manage_settings'] == true, muted = _chat['my_notifications'] == 'none', st = _map(widget.all['stats']);
    Widget box(List<Widget> l) => Container(margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('About')),
      body: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        box([
          const SizedBox(height: 18),
          Center(child: _Face(_chat, 44)),
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text('${_chat['title']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          Text('${_chat['member_count'] ?? _members.length} ${_chat['type'] == 'channel' ? 'subscribers' : 'members'} · ${st['messages'] ?? 0} messages', textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)),
          if ('${_chat['description'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text('${_chat['description']}', textAlign: TextAlign.center)),
          const SizedBox(height: 10),
          SwitchListTile(value: !muted, onChanged: (on) => _do('set_chat_notifications', {'notifications': on ? 'all' : 'none'}), title: const Text('Notifications')),
          if (admin) ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Change the name'), onTap: () async { final t = await askText(context, 'Name', text: '${_chat['title']}', lines: 1, max: 80); if (t != null && t.isNotEmpty) _do('update_chat_settings', {'title': t}); }),
          if (admin) ListTile(leading: const Icon(Icons.notes), title: const Text('Change the description'), onTap: () async { final t = await askText(context, 'Description', text: '${_chat['description'] ?? ''}', max: 300); if (t != null) _do('update_chat_settings', {'description': t}); }),
        ]),
        if (_topics.isNotEmpty || (_chat['can_manage_topics'] == true && _Set.can('topics') && _chat['type'] != 'private')) box([
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text('Topics', style: TextStyle(fontWeight: FontWeight.w800, color: c.onSurface))),
          for (final t in _topics) ListTile(leading: const Icon(Icons.tag), title: Text('${t['title']}', maxLines: 1, overflow: TextOverflow.ellipsis), trailing: Text('${t['message_count'] ?? 0}')),
          if (_chat['can_manage_topics'] == true) ListTile(leading: const Icon(Icons.add), title: const Text('New topic'), onTap: () async { final t = await askText(context, 'New topic', lines: 1, max: 80, button: 'Create'); if (t != null && t.isNotEmpty) _do('create_topic', {'title': t}); }),
        ]),
        box([
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text(_chat['type'] == 'channel' ? 'Subscribers' : 'Members', style: TextStyle(fontWeight: FontWeight.w800, color: c.onSurface))),
          for (final m in _members) ListTile(
            leading: Avatar('${m['picture']}', 20), title: NameLine(m, size: 15), subtitle: m['role'] == 'member' || m['role'] == 'subscriber' ? null : Text(const {'owner': 'Owner', 'admin': 'Admin', 'moderator': 'Moderator', 'restricted': 'Can only read'}['${m['role']}'] ?? ''),
            trailing: _chat['can_manage_roles'] == true && m['role'] != 'owner' && m['user_id'] != _Set.uid ? IconButton(tooltip: 'Role of ${m['name']}', icon: const Icon(Icons.more_vert), onPressed: () => _role(m)) : null,
            onTap: () => Native.push(ProfilePage(id: m['user_id'] as int)),
          ),
        ]),
      ]),
    );
  }
}
