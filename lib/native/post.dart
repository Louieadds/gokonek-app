import 'package:flutter/material.dart';

import 'api.dart';
import 'chat.dart';
import 'profile.dart';
import 'video.dart';
import 'widgets.dart';

/// One post with its comments. For a Marketplace product also the price, place and "Message seller".
class PostPage extends StatefulWidget {
  final int id;
  final Json? post;
  const PostPage({super.key, required this.id, this.post});
  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  late final _data = Paged('comments', listKey: 'comments', query: {'id': '${widget.id}'}, onFirst: _first);
  late Json? _post = widget.post;
  final _text = TextEditingController();
  final _focus = FocusNode();
  Json? _to; // the comment being answered
  bool _sending = false;

  void _first(Json j) {
    final p = Map<String, dynamic>.from(j['post'] as Map);
    if (_post == null) { _post = p; } else { _post!.addAll(p); } // the feed's own copy gets the fresh numbers too
  }

  @override
  void initState() {
    super.initState();
    _data.start();
  }

  @override
  void dispose() {
    _data.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await GkApi.comment(_to == null ? 'post' : 'comment', _to == null ? widget.id : _to!['id'] as int, t);
      _text.clear();
      _focus.unfocus();
      _to = null;
      await _data.refresh();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _delete(Json x) async {
    final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Delete this comment?'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete'))]));
    if (yes != true) return;
    try {
      await GkApi.postAction('delete_comment', x['id'] as int);
      await _data.refresh();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: ListenableBuilder(listenable: _data, builder: (_, __) => Text(_post?['product'] != null ? 'Marketplace' : 'Post')), actions: [
          IconButton(tooltip: 'Open full page', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb('${_post?['url'] ?? ''}')),
        ]),
        body: Column(children: [
          Expanded(
            child: PagedList(
              _data,
              empty: 'No comments yet. Be the first.',
              header: ListenableBuilder(listenable: _data, builder: (_, __) => _post == null ? const SizedBox() : Column(children: [if (_post!['product'] != null) _product(context, _post!), PostCard(_post!, alone: true, changed: () {})])),
              item: (_, x, __) => _comment(context, x),
            ),
          ),
          ListenableBuilder(listenable: _data, builder: (_, __) => _post?['comments_off'] == true || _post?['locked'] == true ? const SizedBox() : _box(context)),
        ]),
      );

  Widget _product(BuildContext context, Json p) {
    final c = Theme.of(context).colorScheme, x = p['product'] as Map, uid = p['uid'] as int? ?? 0;
    return Container(
      color: c.surface,
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${x['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('${x['price']}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.primary)),
        const SizedBox(height: 4),
        Text(['${x['category']}', '${x['place']}', if ('${x['status']}'.isNotEmpty) '${x['status']}' == 'new' ? 'New' : 'Used', if (x['sold'] == true) 'Sold'].where((s) => s.isNotEmpty).join(' · '), style: TextStyle(color: c.onSurfaceVariant)),
        const SizedBox(height: 10),
        Row(children: [
          if (p['own'] != true && uid > 0) Expanded(child: FilledButton.icon(onPressed: () => Native.push(ChatPage(to: uid, name: '${p['name']}', avatar: '${p['avatar']}')), icon: const Icon(Icons.chat_bubble_outline), label: const Text('Message seller'))),
          if (p['own'] != true && uid > 0) const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => Native.openWeb('${p['url']}'), child: const Text('Buy on the website'))),
        ]),
      ]),
    );
  }

  Widget _comment(BuildContext context, Json x, {bool reply = false}) {
    final c = Theme.of(context).colorScheme, mine = '${x['mine'] ?? ''}', likes = x['likes'] as int? ?? 0;
    final list = [for (final r in (x['list'] as List? ?? [])) if (r is Map<String, dynamic>) r];
    Widget link(String t, VoidCallback f, {Color? color}) => InkWell(onTap: f, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color ?? c.onSurfaceVariant))));
    return StatefulBuilder(
      key: ObjectKey(x),
      builder: (context, set) => Container(
        color: c.surface,
        padding: EdgeInsets.fromLTRB(reply ? 0 : 12, 6, reply ? 0 : 12, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(onTap: () => (x['uid'] as int? ?? 0) > 0 ? Native.push(ProfilePage(id: x['uid'] as int)) : openPerson(x), child: Avatar('${x['avatar']}', reply ? 14 : 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: c.surfaceContainerHighest.withValues(alpha: .6), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NameLine(x, size: 13.5),
                  if ('${x['text']}'.isNotEmpty) Text('${x['text']}', style: const TextStyle(fontSize: 15, height: 1.3)),
                ]),
              ),
              if ('${x['image'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 200, child: PhotoGrid(['${x['image']}'])))),
              if ('${x['voice'] ?? ''}'.isNotEmpty) TextButton.icon(onPressed: () => openVideo(context, '${x['voice']}'), icon: const Icon(Icons.play_circle_outline), label: const Text('Voice comment')),
              Row(children: [
                Text(ago(x['ago']), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                link(mine.isEmpty ? 'Like' : '${reactions[mine] ?? ''} ${mine[0].toUpperCase()}${mine.substring(1)}', () => doReact(context, x, mine.isEmpty ? 'like' : '${x['mine']}'.isEmpty ? 'like' : '${x['mine']}', () { if (mounted) setState(() {}); }, comment: true), color: mine.isEmpty ? null : c.primary),
                if (!reply && _post?['comments_off'] != true) link('Reply', () { setState(() => _to = x); _focus.requestFocus(); }),
                if (x['can_delete'] == true) link('Delete', () => _delete(x)),
                const Spacer(),
                if (likes > 0) Text('👍 ${count(likes)}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
              ]),
              for (final r in list) _comment(context, r, reply: true),
              if ((x['replies'] as int? ?? 0) > list.length) link('See all ${x['replies']} replies', () => Native.openWeb('${_post?['url']}')),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _box(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_to != null) ListTile(dense: true, title: Text('Replying to ${_to!['name']}'), trailing: IconButton(tooltip: 'Cancel reply', icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _to = null))),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            child: Row(children: [
              Expanded(child: TextField(controller: _text, focusNode: _focus, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(isDense: true, hintText: 'Write a comment…', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
              IconButton(tooltip: 'Send', onPressed: _sending ? null : _send, icon: _sending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.send, color: c.primary)),
            ]),
          ),
        ]),
      ),
    );
  }
}
