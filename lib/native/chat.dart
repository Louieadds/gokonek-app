import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'post.dart';
import 'profile.dart';
import 'video.dart';
import 'widgets.dart';

/// Messages: the list of chats.
class ChatsScreen extends StatelessWidget {
  final Paged data;
  const ChatsScreen(this.data, {super.key});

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
            IconButton(tooltip: 'New message or group', icon: const Icon(Icons.edit_square), onPressed: () => Native.openWeb('${AppConfig.site}/messages/new')),
          ]),
        ),
        Expanded(
          child: PagedList(
            data,
            empty: 'No messages yet',
            item: (_, x, __) {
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
                  if (x['web'] == true) return Native.openWeb('${x['link']}');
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
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<Json> _m = [];
  final List<Json> _out = []; // on their way
  Json _chat = {};
  String _typing = '', _seen = '';
  bool _more = false, _loaded = false, _older = false, _busy = false;
  int _page = 0;
  String _last = '';
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(() { if (_scroll.position.extentAfter < 400) _loadOlder(); });
    _load();
    _start();
  }

  void _start() => _tick ??= Timer.periodic(const Duration(seconds: 4), (_) => _load());

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) { _load(); _start(); } else { _tick?.cancel(); _tick = null; }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    if (Native.chatOpen == _id) Native.chatOpen = null;
    _text.dispose();
    _scroll.dispose();
    super.dispose();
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
      if (c['web'] == true) { Navigator.of(context).pop(); Native.openWeb('${c['link']}'); return; }
      setState(() {
        _chat = c;
        _id = c['id'] as int? ?? _id;
        Native.chatOpen = _id;
        // the newest page is taken as it is (so unsent messages disappear); older pages stay above it
        final from = fresh.isEmpty ? 0 : fresh.first['id'] as int;
        _m = [..._m.where((x) => (x['id'] as int) < from), ...fresh];
        if (_page == 0) _more = j['more'] == true;
        _typing = '${j['typing'] ?? ''}';
        _seen = '${j['seen'] ?? ''}';
        _loaded = true;
        _error = null;
      });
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

  Future<void> _send({XFile? picture, Json? again}) async {
    final text = again != null ? '${again['text']}' : picture != null ? '' : _text.text.trim();
    if (text.isEmpty && picture == null && again == null) return;
    final m = again ?? <String, dynamic>{'text': text, 'me': true, 'picture': picture};
    if (again == null && picture == null) _text.clear();
    setState(() { m['failed'] = null; if (again == null) _out.add(m); });
    try {
      final x = m['picture'] as XFile?;
      final photo = x == null ? null : await GkApi.uploadPhoto(x.path, x.name);
      final r = await GkApi.message(chat: _id, to: widget.to, text: text, photo: photo);
      _id ??= int.tryParse('${r['conversation_id']}');
      _busy = false;
      await _load();
      if (mounted) setState(() => _out.remove(m));
    } catch (e) {
      if (mounted) setState(() => m['failed'] = e is GkError ? e.message : 'Not sent. Tap to try again.');
    }
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (x != null && mounted) await _send(picture: x);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final group = _chat['group'] == true, web = '${_chat['link'] ?? '${AppConfig.site}/messages'}';
    final all = [..._out.reversed, ..._m.reversed];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: widget.to > 0 && !group ? () => Native.push(ProfilePage(id: widget.to)) : null,
          child: Row(children: [
            Avatar('${_chat['avatar'] ?? widget.avatar}', 18),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_chat['name'] ?? widget.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (_typing.isNotEmpty || _chat['online'] == true) Text(_typing.isNotEmpty ? '$_typing is typing…' : 'Active now', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            ])),
          ]),
        ),
        actions: [
          if (_uid > 0 && !group) IconButton(tooltip: 'Call', icon: const Icon(Icons.call_outlined), onPressed: () => Native.call(_uid, '${_chat['name'] ?? widget.name}', '${_chat['avatar'] ?? widget.avatar}', false)),
          if (_uid > 0 && !group) IconButton(tooltip: 'Video call', icon: const Icon(Icons.videocam_outlined), onPressed: () => Native.call(_uid, '${_chat['name'] ?? widget.name}', '${_chat['avatar'] ?? widget.avatar}', true)),
          if (_id != null) IconButton(tooltip: 'Full chat: unsend, group and more', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb(web)),
        ],
      ),
      body: Column(children: [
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
              child: Row(children: [
                IconButton(tooltip: 'Send a photo', icon: Icon(Icons.photo_outlined, color: c.primary), onPressed: _photo),
                Expanded(child: TextField(controller: _text, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(isDense: true, hintText: 'Message', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
                IconButton(tooltip: 'Send', icon: Icon(Icons.send, color: c.primary), onPressed: () => _send()),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _bubble(BuildContext context, Json m, bool group, bool seen) {
    final c = Theme.of(context).colorScheme, me = m['me'] == true, sending = m['id'] == null, failed = m['failed'] as String?;
    final text = '${m['text'] ?? ''}', product = m['product'] as Map?;
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (group && !me) Padding(padding: const EdgeInsets.only(left: 10, bottom: 2), child: Text('${m['name']}', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant))),
            if (text.isNotEmpty)
              GestureDetector(
                onTap: failed != null ? () => _send(again: m) : m['locked'] == true ? () => Native.openWeb('${_chat['link']}') : null,
                onLongPress: () { Clipboard.setData(ClipboardData(text: text)); Native.say(context, 'Copied'); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: me ? AppConfig.brand.withValues(alpha: sending ? .55 : 1) : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
                  child: Text(text, style: TextStyle(fontSize: 15.5, height: 1.3, color: me ? Colors.white : c.onSurface)),
                ),
              ),
            if (sending && m['picture'] != null) GestureDetector(onTap: failed != null ? () => _send(again: m) : null, child: Container(width: 160, height: 90, alignment: Alignment.center, decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)), child: failed == null ? const CircularProgressIndicator(strokeWidth: 2.5) : const Icon(Icons.refresh))),
            if ('${m['image'] ?? ''}'.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 230, child: PhotoGrid(['${m['image']}']))),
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
            if (failed != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(failed, style: TextStyle(fontSize: 12, color: c.error))),
            if (seen) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Seen', style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant))),
          ]),
        ),
      ),
    );
  }
}
