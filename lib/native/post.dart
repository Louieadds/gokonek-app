import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'chat.dart';
import 'courses.dart';
import 'extras.dart';
import 'funding.dart';
import 'jobs.dart';
import 'look.dart';
import 'pagecare.dart';
import 'profile.dart';
import 'video.dart';
import 'widgets.dart';
import 'stars.dart';

/// One post with its comments. For a Marketplace product also the price, place and "Message seller".
class PostPage extends StatefulWidget {
  final int id;
  final Json? post;
  /// Opened by a link or a notification: a job then opens as a job.
  final bool link;
  const PostPage({super.key, required this.id, this.post, this.link = false});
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
  String? _photo;

  void _first(Json j) {
    final p = Map<String, dynamic>.from(j['post'] as Map);
    if (widget.link && p['type'] == 'job') WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => JobPage(widget.id))); });
    if (_post == null) { _post = p; } else { _post!.addAll(p); } // the feed's own copy gets the fresh numbers too
    if (widget.link && p['type'] == 'course') WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => CoursePage(widget.id))); });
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

  Future<void> _send({String? voice}) async {
    final t = _text.text.trim();
    if ((t.isEmpty && _photo == null && voice == null) || _sending) return;
    setState(() => _sending = true);
    try {
      final p = _photo == null || voice != null ? null : await GkApi.upload(_photo!, _photo!.split('/').last, handle: 'comment');
      final v = voice == null ? null : await GkApi.uploadVoice(voice);
      await GkApi.comment(_to == null ? 'post' : 'comment', _to == null ? widget.id : _to!['id'] as int, voice != null ? '' : t, photo: p, voice: v);
      if (voice == null) { _text.clear(); _photo = null; }
      _focus.unfocus();
      _to = null;
      await _data.refresh();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _edit(Json x) async {
    final t = await askText(context, 'Edit comment', text: '${x['text']}');
    if (t == null || t.isEmpty || t == x['text']) return;
    try {
      await GkApi.editComment(x['id'] as int, t);
      if (mounted) setState(() => x['text'] = t);
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  /// Older replies, under the comment they belong to.
  Future<void> _replies(Json x) async {
    if (x['loading'] == true) return;
    setState(() => x['loading'] = true);
    try {
      final had = (x['list'] as List? ?? []).whereType<Map>().toList(), page = x['page'] as int? ?? 0;
      final j = await GkApi.get('replies', {'id': '${x['id']}', 'page': '$page'});
      if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}');
      final have = {for (final r in had) r['id']};
      x['list'] = <dynamic>[for (final r in (j['items'] as List)) if (r is Map && have.add(r['id'])) Map<String, dynamic>.from(r), ...had];
      x['page'] = page + 1;
      if (j['more'] != true) x['replies'] = (x['list'] as List).length;
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    x.remove('loading');
    if (mounted) setState(() {});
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
        appBar: AppBar(title: ListenableBuilder(listenable: _data, builder: (_, __) => Text(_post?['product'] != null ? 'Marketplace' : _post?['funding'] is Map ? 'Funding' : 'Post')), actions: [
          IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () { final p = _post; if (p != null) sharePost(context, p, () { if (mounted) setState(() {}); }); }),
          IconButton(tooltip: 'Open full page', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb('${_post?['url'] ?? ''}')),
        ]),
        body: Column(children: [
          Expanded(
            child: PagedList(
              _data,
              empty: 'No comments yet. Be the first.',
              header: ListenableBuilder(listenable: _data, builder: (_, __) => _post == null ? const SizedBox() : Column(children: [if (_post!['product'] != null) _product(context, _post!), if (_post!['funding'] is Map) FundingBox(widget.id, Map<String, dynamic>.from(_post!['funding'] as Map), reload: _data.refresh), Padding(padding: const EdgeInsets.only(top: 10), child: PostCard(_post!, alone: true, changed: () {}))])),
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
          if (p['own'] != true && uid > 0 && x['buy'] == true) const SizedBox(width: 8),
          if (x['buy'] == true) Expanded(child: OutlinedButton(onPressed: () => Native.openWeb('${p['url']}'), child: const Text('Buy'))), // the shopping cart is turned off on the site for now
        ]),
        // the seller: everything they sell, and who they are on GoKonek
        if (p['own'] != true && uid > 0) const SizedBox(height: 8),
        Row(children: [
          for (final (i, t, f) in [if ('${x['store'] ?? ''}'.isNotEmpty) (Icons.storefront_outlined, 'Seller profile', () => Native.open('${x['store']}')), if (uid > 0 || '${p['profile'] ?? ''}'.isNotEmpty) (Icons.person_outline, 'GoKonek profile', () => openPerson(p))]) ...[
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11)), onPressed: f, child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 19), const SizedBox(width: 6), Text(t)])))),
            if (t == 'Seller profile') const SizedBox(width: 8),
          ],
        ]),
      ]),
    );
  }

  Widget _comment(BuildContext context, Json x, {bool reply = false}) {
    final c = Theme.of(context).colorScheme, mine = '${x['mine'] ?? ''}', likes = x['likes'] as int? ?? 0;
    final list = [for (final r in (x['list'] as List? ?? [])) if (r is Map<String, dynamic>) r];
    Widget link(String t, VoidCallback f, {Color? color}) => InkWell(onTap: f, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color ?? c.onSurfaceVariant))));
    void changed() { if (mounted) setState(() {}); }
    void faces() => pickReaction(context, (r) { if (x['mine'] != r) doReact(context, x, r, changed, comment: true); });
    void star() => superlike(context, x, changed, comment: true);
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
              HoldSuper(less: faces, more: star, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: c.surfaceContainerHighest.withValues(alpha: .6), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  NameLine(x, size: 13.5),
                  if ('${x['text']}'.isNotEmpty) Text('${x['text']}', style: const TextStyle(fontSize: 15, height: 1.3)),
                ]),
              )),
              if ('${x['image'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 200, child: PhotoGrid(['${x['image']}'], less: faces, more: star)))),
              if ('${x['voice'] ?? ''}'.isNotEmpty) TextButton.icon(onPressed: () => openVideo(context, '${x['voice']}'), icon: const Icon(Icons.play_circle_outline), label: const Text('Voice comment')),
              Row(children: [Expanded(child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(ago(x['ago']), style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                HoldSuper(
                  less: faces, more: star,
                  child: link(mine.isEmpty ? 'Like' : '${reactions[mine] ?? ''} ${reactionName(mine)}', () => doReact(context, x, mine.isEmpty ? 'like' : mine, () { if (mounted) setState(() {}); }, comment: true), color: mine.isEmpty ? null : c.primary),
                ),
                if (!reply && _post?['comments_off'] != true) link('Reply', () { setState(() => _to = x); _focus.requestFocus(); }),
                if (x['hidden'] == true) Text('Hidden from others', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Look.on(context, const Color(0xFFB45309)))),
                if (x['can_delete'] == true || x['can_edit'] == true || x['care'] is Map)
                  PopupMenuButton<String>(tooltip: 'More',  onSelected: (v) async { if (v.startsWith('care')) { await careComment(context, x, v); if (mounted) setState(() {}); } else { v == 'edit' ? _edit(x) : _delete(x); } }, itemBuilder: (_) => [...careMenu(x), if (x['can_edit'] == true) const PopupMenuItem(value: 'edit', child: Text('Edit')), if (x['can_delete'] == true) const PopupMenuItem(value: 'delete', child: Text('Delete'))], child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.more_horiz, size: 18))),
                ])),
                if (likes > 0) StarPop('c${x['id']}', x['stars'] as int? ?? 0, party: x['party'] as int? ?? 0, child: link('${reactions[mine] ?? ((x['stars'] as int? ?? 0) > 0 ? '🌟' : (x['party'] as int? ?? 0) > 0 ? '🎆' : '👍')} ${count(likes)}', () => Native.push(WhoPage('comment', x['id'] as int)))),
              ]),
              if (!reply && (x['replies'] as int? ?? 0) > list.length) link(x['loading'] == true ? 'Loading…' : 'See more replies (${(x['replies'] as int) - list.length})', () => _replies(x)),
              for (final r in list) _comment(context, r, reply: true),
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
          if (_photo != null) Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: Align(alignment: Alignment.centerLeft, child: Stack(children: [ClipRRect(borderRadius: BorderRadius.circular(12), child: localPic(_photo!, width: 90, height: 90)), Positioned(right: 0, top: 0, child: IconButton.filled(tooltip: 'Remove photo', visualDensity: VisualDensity.compact, iconSize: 15, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setState(() => _photo = null), icon: const Icon(Icons.close)))]))),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 6),
            child: Row(children: [
              IconButton(tooltip: 'Add a photo', icon: Icon(Icons.photo_camera_outlined, color: c.onSurfaceVariant), onPressed: _sending ? null : () async { final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85); if (x != null && mounted) setState(() => _photo = x.path); }),
              Expanded(child: TextField(controller: _text, focusNode: _focus, minLines: 1, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(isDense: true, hintText: 'Write a comment…', filled: true, suffixIcon: IconButton(tooltip: 'Emoji', icon: const Icon(Icons.emoji_emotions_outlined), onPressed: () => pickEmoji(context, _text)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))),
              ListenableBuilder(listenable: _text, builder: (_, __) {
                if (_sending) return const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
                if (_text.text.trim().isEmpty && _photo == null) return IconButton(tooltip: 'Voice comment', icon: Icon(Icons.mic_none, color: c.onSurfaceVariant), onPressed: () async { final v = await recordVoice(context); if (v != null && mounted) _send(voice: v); });
                return IconButton(tooltip: 'Send', onPressed: () => _send(), icon: Icon(Icons.send, color: c.primary));
              }),
            ]),
          ),
        ]),
      ),
    );
  }
}
