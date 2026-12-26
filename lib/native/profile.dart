import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'chat.dart';
import 'compose.dart';
import 'day.dart';
import 'look.dart';
import 'more.dart';
import 'widgets.dart';

class ProfilePage extends StatefulWidget {
  final int id;
  final String username;
  const ProfilePage({super.key, this.id = 0, this.username = ''});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final _data = Paged('profile', listKey: 'posts', query: widget.id > 0 ? {'id': '${widget.id}'} : {'u': widget.username}, saveAs: widget.id > 0 ? 'user_${widget.id}' : null)..start();
  int get _id => (_data.first['user'] as Map?)?['id'] as int? ?? widget.id;
  bool _busy = false;

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<void> _do(Json u, String action, Map<String, dynamic> after) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await GkApi.connect(action, _id);
      u.addAll(after);
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _picture(Json u, String handle) async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
    if (x == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await GkApi.upload(x.path, x.name, handle: handle, more: {'id': '$_id'});
      await _data.refresh();
      if (mounted) Native.say(context, 'Changed');
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _unfriend(Json u) async {
    final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: Text('Remove ${u['name']} from your friends?'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove'))]));
    if (yes == true) await _do(u, 'friend-remove', {'rel': 'none'});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _data,
        builder: (context, _) {
          final u = _data.first['user'] as Map<String, dynamic>?;
          return Scaffold(
            backgroundColor: pageGrey(context),
            appBar: AppBar(title: Text('${u?['name'] ?? 'Profile'}'), actions: [
              if (u != null) IconButton(tooltip: 'Open full profile', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb('${u['url']}')),
            ]),
            body: PagedList(_data, empty: 'No posts yet', header: u == null ? null : _head(context, u), item: (_, p, __) => FeedItem(p, key: ObjectKey(p), changed: () {})),
          );
        },
      );

  Widget _head(BuildContext context, Json u) {
    final c = Theme.of(context).colorScheme, rel = '${u['rel']}', on = u['friends_on'] == true;
    Widget stat(int n, String l, int at) => Expanded(child: InkWell(onTap: at < 0 ? null : () => Native.push(friendsPage(_id, '${u['name']}', at: at)), child: Column(children: [Text(count(n), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), Text(l, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))])));
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(children: [
        // the picture stands inside the box, not below it, or it could not be tapped
        Stack(alignment: Alignment.bottomCenter, children: [
          Padding(padding: const EdgeInsets.only(bottom: 46), child: '${u['cover']}'.isEmpty ? Container(height: 170, decoration: const BoxDecoration(gradient: Look.fade)) : GestureDetector(onTap: () => Native.push(PhotoList(['${u['cover']}'], 0)), child: Pic('${u['cover']}', height: 170))),
          Semantics(button: true, label: 'Profile picture', child: GestureDetector(key: const ValueKey('face'), onTap: '${u['avatar']}'.isEmpty ? null : () => Native.push(PhotoList(['${u['avatar']}'], 0)), child: CircleAvatar(radius: 52, backgroundColor: c.surface, child: Avatar('${u['avatar']}', 48)))),
        ]),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: NameLine(u, size: 21)),
        if ('${u['bio']}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 0), child: Text('${u['bio']}', textAlign: TextAlign.center)),
        const SizedBox(height: 10),
        Highlights(_id, key: ValueKey('h$_id'), name: '${u['name']}', avatar: '${u['avatar']}', mine: rel == 'me', title: true),
        const SizedBox(height: 12),
        Row(children: [stat(u['posts'] as int? ?? 0, 'Posts', -1), if (on) stat(u['friends'] as int? ?? 0, 'Friends', 0), stat(u['followers'] as int? ?? 0, 'Followers', 1), Expanded(child: IconButton(tooltip: 'Photos', icon: const Icon(Icons.photo_library_outlined), onPressed: () => Native.push(PhotosPage(_id))))]),
        Padding(
          padding: const EdgeInsets.all(12),
          child: rel == 'me'
              ? Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
                  FilledButton.icon(onPressed: () async { if (await Native.push<bool>(const ComposePage()) == true) _data.refresh(); }, icon: const Icon(Icons.edit), label: const Text('Post')),
                  OutlinedButton(onPressed: () => Native.open('${AppConfig.site}/settings/profile'), child: const Text('Edit profile')),
                  OutlinedButton(onPressed: _busy ? null : () => _picture(u, 'picture-user'), child: const Text('Change photo')),
                  OutlinedButton(onPressed: _busy ? null : () => _picture(u, 'cover-user'), child: const Text('Change cover')),
                ])
              : Row(children: [
                  if (on)
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : () => switch (rel) {
                          'none' => _do(u, 'friend-add', {'rel': 'asked', 'following': true}),
                          'asked' => _do(u, 'friend-cancel', {'rel': 'none', 'following': false}),
                          'asked_me' => _do(u, 'friend-accept', {'rel': 'friends'}),
                          _ => _unfriend(u),
                        },
                        child: Text(switch (rel) { 'none' => 'Add friend', 'asked' => 'Cancel request', 'asked_me' => 'Accept', _ => 'Friends' }, maxLines: 1),
                      ),
                    ),
                  if (on) const SizedBox(width: 8),
                  Expanded(child: FilledButton.tonal(onPressed: _busy ? null : () => _do(u, u['following'] == true ? 'unfollow' : 'follow', {'following': u['following'] != true}), child: Text(u['following'] == true ? 'Following' : 'Follow', maxLines: 1))),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(tooltip: 'Message', onPressed: () => u['chat_web'] == true ? Native.openWeb('${u['url']}') : Native.push(ChatPage(to: _id, name: '${u['name']}', avatar: '${u['avatar']}')), icon: const Icon(Icons.chat_bubble_outline)),
                ]),
        ),
      ]),
    );
  }
}
