import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'chat.dart';
import 'compose.dart';
import 'day.dart';
import 'look.dart';
import 'save.dart';
import 'more.dart';
import 'post.dart';
import 'see.dart';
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
    if (_made.contains(1)) _photos.dispose();
    if (_made.contains(2)) _reels.dispose();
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

  /* All, Photos, Reels */
  int _tab = 0;
  late final _photos = Paged('photos', query: {'id': '$_id', 't': 'user'})..start();
  late final _reels = Paged('profile', listKey: 'posts', query: {'id': '$_id', 'f': 'reel'})..start();
  final _made = <int>{};

  Future<void> _watch(Json u) async {
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => StoryPage([Map<String, dynamic>.from(u['day'] as Map)], 0, plus: u['story'] as Map? ?? const {})));
    if (mounted) setState(() {});
  }

  /// The profile picture: the My Day when there is one, the picture itself, and a new one for the owner.
  Future<void> _face(Json u) async {
    final mine = u['rel'] == 'me', day = u['day'] is Map, pic = '${u['avatar']}';
    void see() { if (pic.isNotEmpty) Native.push(PhotoList([pic], 0)); }
    if (!mine && !day) return see();
    final pick = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (day) ListTile(leading: const Icon(Icons.amp_stories_outlined), title: const Text('See My Day'), onTap: () => Navigator.pop(c, 'day')),
      if (pic.isNotEmpty) ListTile(leading: const Icon(Icons.account_circle_outlined), title: const Text('See profile picture'), onTap: () => Navigator.pop(c, 'see')),
      if (mine) ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Change profile picture'), onTap: () => Navigator.pop(c, 'new')),
    ])));
    if (!mounted) return;
    if (pick == 'day') await _watch(u);
    if (pick == 'see') see();
    if (pick == 'new') await _picture(u, 'picture-user');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _data,
        builder: (context, _) {
          final u = _data.first['user'] as Map<String, dynamic>?;
          final head = u == null ? null : _head(context, u);
          if (_tab > 0) _made.add(_tab);
          return Scaffold(
            backgroundColor: pageGrey(context),
            appBar: AppBar(title: Text('${u?['name'] ?? 'Profile'}'), actions: [
              if (u != null) IconButton(tooltip: 'Open full profile', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb('${u['url']}')),
            ]),
            body: switch (_tab) {
              1 => PagedList(_photos, key: const ValueKey('photos'), header: head, columns: 2, empty: 'No photos yet', item: (_, x, i) => GestureDetector(
                    onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => PhotoList([for (final p in _photos.items) '${p['src']}'], i, acts: ownPics(_photos)))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Pic('${x['src']}', height: 262, parts: 2)),
                  )),
              2 => PagedList(_reels, key: const ValueKey('reels'), header: head, columns: 2, empty: 'No reels yet', item: (_, p, __) => GestureDetector(
                    onTap: () => Native.push(PostPage(id: p['id'] as int)),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(fit: StackFit.expand, children: [
                      Pic('${(p['video'] as Map?)?['thumb'] ?? ''}', height: 262, parts: 2),
                      const Center(child: Icon(Icons.play_circle_fill, size: 46, color: Colors.white, shadows: [Shadow(blurRadius: 10)])),
                    ])),
                  )),
              _ => PagedList(_data, key: const ValueKey('all'), empty: 'No posts yet', header: head, item: (_, p, __) => FeedItem(p, key: ObjectKey(p), changed: () {})),
            },
          );
        },
      );

  Widget _head(BuildContext context, Json u) {
    final c = Theme.of(context).colorScheme, mine = u['rel'] == 'me', cover = '${u['cover']}';
    final day = u['day'] is Map ? u['day'] as Map : null, about = [for (final x in (u['about'] as List? ?? [])) if (x is List && x.length > 2) x], see = [for (final x in (u['see'] as List? ?? [])) if (x is Json) x], people = [for (final x in (u['people'] as List? ?? [])) if (x is Map) x];
    Widget round(IconData i, String tip, VoidCallback? f, {double size = 40}) => Material(
          color: c.surfaceContainerHighest, shape: CircleBorder(side: BorderSide(color: c.surface, width: 3)), clipBehavior: Clip.antiAlias,
          child: IconButton(tooltip: tip, onPressed: f, constraints: BoxConstraints.tightFor(width: size, height: size), padding: EdgeInsets.zero, iconSize: size * .5, icon: Icon(i, color: c.onSurface)),
        );
    Widget part(String title, Widget child, {String more = '', VoidCallback? go}) => Container(
          width: double.infinity, color: c.surface, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.fromLTRB(0, 12, 0, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 6, 4), child: Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
              if (go != null) TextButton(onPressed: go, child: Text(more)) else const SizedBox(height: 40),
            ])),
            child,
          ]),
        );
    return Column(children: [
      Stack(children: [
        // the cover, then the sheet with round corners over its lower edge
        GestureDetector(
          onTap: cover.isEmpty ? null : () => Native.push(PhotoList([cover], 0)),
          child: cover.isEmpty
              ? Container(height: 210, decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1E3A8A), Look.blue, Color(0xFF38BDF8)])), child: CustomPaint(size: Size.infinite, painter: _Waves()))
              : Pic(cover, height: 210),
        ),
        Container(
          margin: const EdgeInsets.only(top: 182),
          width: double.infinity,
          decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
          padding: const EdgeInsets.fromLTRB(16, 78, 16, 14),
          child: Column(children: [
            NameLine(u, size: 24),
            const SizedBox(height: 4),
            Wrap(alignment: WrapAlignment.center, children: [
              for (final (n, l, at) in [if (u['friends_on'] == true) (u['friends'] as int? ?? 0, 'friends', 0), (u['followers'] as int? ?? 0, 'followers', 1), (u['posts'] as int? ?? 0, 'posts', -1)])
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: at < 0 ? null : () => Native.push(friendsPage(_id, '${u['name']}', at: at)),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), child: Text.rich(TextSpan(children: [TextSpan(text: count(n), style: TextStyle(fontWeight: FontWeight.w800, color: c.onSurface)), TextSpan(text: ' $l')]), style: TextStyle(fontSize: 14, color: c.onSurfaceVariant))),
                ),
            ]),
            if ('${u['bio']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${u['bio']}', textAlign: TextAlign.center)),
            const SizedBox(height: 14),
            _buttons(context, u),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, children: [for (final (i, l) in const ['All', 'Photos', 'Reels'].indexed) ChoiceChip(label: Text(l), selected: _tab == i, onSelected: (_) => setState(() => _tab = i))])),
          ]),
        ),
        if (mine) Positioned(right: 12, top: 132, child: round(Icons.photo_camera, 'Change cover', _busy ? null : () => _picture(u, 'cover-user'))),
        Positioned(
          left: 0, right: 0, top: 112,
          child: Center(child: SizedBox(width: 144, height: 140, child: Stack(alignment: Alignment.center, children: [
            Semantics(button: true, label: day == null ? 'Profile picture' : 'My Day and profile picture', child: GestureDetector(
              key: const ValueKey('face'),
              onTap: () => _face(u),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: day == null ? c.surface : daySeen(day) ? const Color(0xFFA9D4FF) : c.primary),
                child: CircleAvatar(radius: 64, backgroundColor: c.surface, child: Avatar('${u['avatar']}', 60)),
              ),
            )),
            if (mine) Positioned(right: 0, bottom: 2, child: round(Icons.photo_camera, 'Change photo', _busy ? null : () => _picture(u, 'picture-user'))),
          ]))),
        ),
      ]),
      if (_tab == 0) ...[
        if (about.isNotEmpty || mine)
          part('About', Column(children: [
            for (final x in about)
              Padding(padding: EdgeInsets.fromLTRB(16, mine && see.isNotEmpty ? 0 : 7, mine && see.isNotEmpty ? 4 : 16, mine && see.isNotEmpty ? 0 : 7), child: Row(children: [
                Icon(const {'work': Icons.work_outline, 'school': Icons.school_outlined, 'city': Icons.location_on_outlined, 'home': Icons.home_outlined, 'heart': Icons.favorite_border, 'gender': Icons.person_outline, 'birth': Icons.cake_outlined, 'web': Icons.link}[x[0]] ?? Icons.event_outlined, size: 23, color: c.onSurfaceVariant),
                const SizedBox(width: 14),
                Expanded(child: Text.rich(TextSpan(children: [if ('${x[1]}'.isNotEmpty) TextSpan(text: '${x[1]} '), TextSpan(text: '${x[2]}', style: const TextStyle(fontWeight: FontWeight.w700))]), style: const TextStyle(fontSize: 15))),
                if (mine) for (final e in see) if (x.length > 3 && e['k'] == x[3]) SeeButton(e, () => setState(() {})),
              ])),
            if (mine && see.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () async { await Native.push(SeePage(see)); if (mounted) setState(() {}); }, icon: const Icon(Icons.lock_person_outlined, size: 20), label: const Text('Who can see my info')))),
            if (mine && about.length < 3) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: SizedBox(width: double.infinity, child: FilledButton.tonal(onPressed: () => Native.open('${AppConfig.site}/settings/profile'), child: const Text('Add your work, school and city')))),
          ]), more: mine ? 'Edit' : '', go: mine ? () => Native.open('${AppConfig.site}/settings/profile') : null),
        if (people.isNotEmpty)
          part('Friends', SizedBox(height: 118, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final p in people)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Native.push(ProfilePage(id: p['id'] as int)),
                child: SizedBox(width: 88, child: Column(children: [
                  const SizedBox(height: 4),
                  Avatar('${p['image']}', 34),
                  const SizedBox(height: 6),
                  Text('${p['title']}', maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15), style: const TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w600)),
                ])),
              ),
          ])), more: 'See all', go: () => Native.push(friendsPage(_id, '${u['name']}'))),
        Highlights(_id, key: ValueKey('h$_id'), name: '${u['name']}', avatar: '${u['avatar']}', mine: mine, title: true),
        if (mine)
          part('Posts', Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
            Avatar('${u['avatar']}', 20),
            const SizedBox(width: 10),
            Expanded(child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: _post,
              child: Container(height: 44, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16), decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: c.surfaceContainerHighest.withValues(alpha: .6)), child: Text("What's on your mind?", maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.onSurfaceVariant))),
            )),
          ]))),
        const SizedBox(height: 10),
      ],
    ]);
  }

  Future<void> _post() async { if (await Native.push<bool>(const ComposePage()) == true) _data.refresh(); }

  Widget _buttons(BuildContext context, Json u) {
    final rel = '${u['rel']}', on = u['friends_on'] == true;
    if (rel == 'me') {
      return Row(children: [
        Expanded(child: FilledButton.icon(onPressed: () async { if (await Native.push<bool>(const StoryCompose()) == true) _data.refresh(); }, icon: const Icon(Icons.add_circle_outline, size: 20), label: const Text('Add to My Day', maxLines: 1, overflow: TextOverflow.ellipsis))),
        const SizedBox(width: 8),
        Expanded(child: FilledButton.tonalIcon(onPressed: () => Native.open('${AppConfig.site}/settings/profile'), icon: const Icon(Icons.edit, size: 18), label: const Text('Edit profile', maxLines: 1, overflow: TextOverflow.ellipsis))),
      ]);
    }
    return Row(children: [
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
    ]);
  }
}

/// Soft shapes on the cover of a member who has not added one.
class _Waves extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    for (final (x, y, r, a) in const [(.08, .1, .34, .10), (.92, .9, .42, .12), (.62, .05, .22, .08), (.3, 1.05, .3, .07)]) {
      canvas.drawCircle(Offset(s.width * x, s.height * y), s.width * r, Paint()..color = Colors.white.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_Waves old) => false;
}
