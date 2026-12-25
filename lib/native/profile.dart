import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'chat.dart';
import 'widgets.dart';

class ProfilePage extends StatefulWidget {
  final int id;
  const ProfilePage({super.key, required this.id});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final _data = Paged('profile', listKey: 'posts', query: {'id': '${widget.id}'})..start();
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
      await GkApi.connect(action, widget.id);
      u.addAll(after);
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
    Widget stat(int n, String l) => Expanded(child: Column(children: [Text(count(n), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), Text(l, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))]));
    return Container(
      color: c.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          if ('${u['cover']}'.isEmpty) Container(height: 170, color: AppConfig.brand.withValues(alpha: .25)) else Pic('${u['cover']}', height: 170),
          Positioned(bottom: -46, child: CircleAvatar(radius: 52, backgroundColor: c.surface, child: Avatar('${u['avatar']}', 48))),
        ]),
        const SizedBox(height: 54),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: NameLine(u, size: 21)),
        if ('${u['bio']}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 0), child: Text('${u['bio']}', textAlign: TextAlign.center)),
        const SizedBox(height: 12),
        Row(children: [stat(u['posts'] as int? ?? 0, 'Posts'), if (on) stat(u['friends'] as int? ?? 0, 'Friends'), stat(u['followers'] as int? ?? 0, 'Followers')]),
        Padding(
          padding: const EdgeInsets.all(12),
          child: rel == 'me'
              ? SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => Native.openWeb('${AppConfig.site}/settings/profile'), icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile')))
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
                        child: Text(switch (rel) { 'none' => 'Add friend', 'asked' => 'Cancel request', 'asked_me' => 'Accept', _ => 'Friends ✓' }, maxLines: 1),
                      ),
                    ),
                  if (on) const SizedBox(width: 8),
                  Expanded(child: FilledButton.tonal(onPressed: _busy ? null : () => _do(u, u['following'] == true ? 'unfollow' : 'follow', {'following': u['following'] != true}), child: Text(u['following'] == true ? 'Following' : 'Follow', maxLines: 1))),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(tooltip: 'Message', onPressed: () => u['chat_web'] == true ? Native.openWeb('${u['url']}') : Native.push(ChatPage(to: widget.id, name: '${u['name']}', avatar: '${u['avatar']}')), icon: const Icon(Icons.chat_bubble_outline)),
                ]),
        ),
      ]),
    );
  }
}
