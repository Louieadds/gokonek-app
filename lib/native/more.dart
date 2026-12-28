import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'groupadmin.dart';
import 'join.dart';
import 'lists.dart';
import 'look.dart';
import 'ask.dart' show mapOf;
import 'pagecare.dart';
import 'pages.dart';
import 'save.dart';
import 'spaceedit.dart';
import 'widgets.dart';
import 'share_out.dart';

/// The one button of a member, group or page: its words, what it asks the website, and the state after it.
(String, String, String)? actionOf(Json x) {
  final k = x['kind'], s = '${x['state']}', closed = '${x['sub']}'.contains('Closed') || '${x['sub']}'.contains('Secret');
  return switch ((k, s)) {
      ('user', 'none') => ('Add friend', 'friend-add', 'asked'),
      ('user', 'asked') => ('Cancel', 'friend-cancel', 'none'),
      ('user', 'asked_me') => ('Accept', 'friend-accept', 'friends'),
      ('user', 'follow') => ('Follow', 'follow', 'following'),
      ('user', 'following') => ('Following', 'unfollow', 'follow'),
      ('group', '') => ('Join', 'group-join', closed ? 'asked' : 'in'),
      ('group', 'asked') => ('Cancel', 'group-leave', ''),
      ('page', '') => ('Like', 'page-like', 'in'),
      _ => null,
    };
}

/// A member, group or page in a list, with its one button.
class PersonRow extends StatefulWidget {
  final Json x;
  const PersonRow(this.x, {super.key});
  @override
  State<PersonRow> createState() => _PersonRowState();
}

class _PersonRowState extends State<PersonRow> {
  bool _busy = false;

  Future<void> _do(String action, String next) async {
    setState(() => _busy = true);
    try {
      if (action == 'group-join') {
        widget.x['state'] = await joinGroup(context, widget.x['id'] as int) ?? widget.x['state'];
      } else {
        await GkApi.connect(action, widget.x['id'] as int);
        widget.x['state'] = next;
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.x, k = x['kind'], s = '${x['state']}', b = actionOf(x);
    return Container(decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: Material(type: MaterialType.transparency, child: ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Avatar('${x['image']}', 24),
      title: Row(children: [Flexible(child: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))), if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0)))]),
      subtitle: Text('${x['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: b == null ? (s == 'friends' ? const Text('Friends') : s == 'in' ? Text(k == 'group' ? 'Joined' : 'Liked') : null) : FilledButton.tonal(onPressed: _busy ? null : () => _do(b.$2, b.$3), child: Text(b.$1)),
      onTap: () => Native.open('${x['url']}'),
    )));
  }
}

/// Lists behind tabs that keep themselves while another tab is on the screen.
class TabsPage extends StatefulWidget {
  final String title;
  final List<(String, Paged Function())> tabs;
  final int at;
  final Widget Function(BuildContext, Json, int, Paged) item;
  final List<Widget> actions;
  final Widget? button;
  final String empty;
  const TabsPage({super.key, required this.title, required this.tabs, required this.item, this.at = 0, this.actions = const [], this.button, this.empty = 'Nothing here yet'});
  @override
  State<TabsPage> createState() => _TabsPageState();
}

class _TabsPageState extends State<TabsPage> {
  late final List<Paged?> _d = List.filled(widget.tabs.length, null);
  Paged _of(int i) => _d[i] ??= widget.tabs[i].$2()..start();

  @override
  void dispose() {
    for (final d in _d) { d?.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: widget.tabs.length,
        initialIndex: widget.at,
        child: Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: Text(widget.title), actions: widget.actions, bottom: widget.tabs.length < 2 ? null : TabBar(isScrollable: widget.tabs.length > 3, tabs: [for (final t in widget.tabs) Tab(text: t.$1)])),
          floatingActionButton: widget.button,
          body: TabBarView(children: [for (var i = 0; i < widget.tabs.length; i++) Builder(builder: (_) => PagedList(_of(i), key: PageStorageKey(i), empty: widget.empty, item: (c, x, n) => n == 0 ? Padding(padding: EdgeInsets.only(top: x['kind'] == null ? 10 : 0), child: widget.item(c, x, n, _of(i))) : widget.item(c, x, n, _of(i))))]),
        ),
      );
}

Widget _post(BuildContext c, Json x, int i, Paged d) => FeedItem(x, key: ObjectKey(x), changed: () {}, onHidden: () { d.items.remove(x); d.changed(); });
Widget _row(BuildContext c, Json x, int i, Paged d) => PersonRow(x, key: ObjectKey(x));

Widget postsPage(String which) => TabsPage(title: const {'saved': 'Saved', 'memories': 'Memories', 'popular': 'Popular', 'discover': 'Discover'}[which] ?? 'Posts', tabs: [('', () => Paged('posts', listKey: 'posts', query: {'g': which}, saveAs: 'posts_$which'))], item: _post);

Widget friendsPage(int id, String name, {int at = 0}) => TabsPage(title: name, at: at, empty: 'No one here yet', item: _row, tabs: [
      for (final (l, t) in const [('Friends', 'friends'), ('Followers', 'followers'), ('Following', 'followings')]) (l, () => Paged('people', query: {'t': t, 'id': '$id'})),
    ]);

class SearchPage extends StatefulWidget {
  final String q;
  final int tab;
  const SearchPage({super.key, this.q = '', this.tab = 0});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final _t = TextEditingController(text: widget.q);
  late String _q = widget.q;
  static const _tabs = [('Posts', 'posts'), ('People', 'users'), ('Products', 'market'), ('Pages', 'pages'), ('Groups', 'groups'), ('Blogs', 'blogs')];
  final _d = <String, Paged>{};

  Paged _of(String t) => _d['$t|$_q'] ??= (t == 'market' ? Paged('market', query: {'q': _q}) : Paged('search', query: {'t': t, 'q': _q}))..start();

  @override
  void dispose() {
    for (final d in _d.values) { d.dispose(); }
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: _tabs.length,
        initialIndex: widget.tab,
        child: Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(
            titleSpacing: 0,
            title: TextField(controller: _t, autofocus: widget.q.isEmpty, textInputAction: TextInputAction.search, onSubmitted: (v) => setState(() => _q = v.trim()), decoration: InputDecoration(border: InputBorder.none, hintText: 'Search GoKonek', suffixIcon: IconButton(tooltip: 'Clear', icon: const Icon(Icons.close, size: 20), onPressed: () { _t.clear(); setState(() => _q = ''); }))),
            bottom: TabBar(isScrollable: true, tabs: [for (final t in _tabs) Tab(text: t.$1)]),
          ),
          body: _q.isEmpty
              ? const Center(child: Text('Search for people, posts, products, pages and groups'))
              : TabBarView(children: [
                  for (final t in _tabs)
                    PagedList(_of(t.$2), key: ValueKey('${t.$2}$_q'), columns: t.$2 == 'market' ? 2 : 1, empty: 'No results for "$_q"', item: (c, x, i) => switch (t.$2) {
                      'posts' || 'blogs' => FeedItem(x, key: ObjectKey(x), changed: () {}),
                      'market' => ListingTile(x, color: AppConfig.brand, onTap: () => Native.open('${x['url']}')),
                      _ => PersonRow(x, key: ObjectKey(x)),
                    }),
                ]),
        ),
      );
}

/// A group or a page: cover, join / like, and its posts.
class SpacePage extends StatefulWidget {
  final String kind, name;
  const SpacePage(this.kind, this.name, {super.key});
  @override
  State<SpacePage> createState() => _SpacePageState();
}

class _SpacePageState extends State<SpacePage> {
  late final _d = Paged('space', listKey: 'posts', query: {'t': widget.kind, 'u': widget.name}, saveAs: 'space_${widget.kind}_${widget.name}')..start();
  bool _busy = false;

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  Future<void> _do(Json s) async {
    final group = widget.kind == 'group', out = '${s['state']}'.isNotEmpty;
    setState(() => _busy = true);
    try {
      if (group && !out) {
        if (await joinGroup(context, s['id'] as int) != null) await _d.refresh();
        if (mounted) setState(() => _busy = false);
        return;
      }
      await GkApi.connect(group ? 'group-leave' : (out ? 'page-unlike' : 'page-like'), s['id'] as int);
      await _d.refresh();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _manage(int i) async {
    final name = '${_group['url']}'.split('/').last;
    await Native.push(switch (i) { 0 => GroupRequestsPage(name), 1 => GroupRulesPage(name), 4 => GroupBlockedPage(name), 5 => GroupHistoryPage(name), 6 => GroupPendingPage(name), _ => GroupMembersPage(name) });
    if ((i == 0 || i == 3 || i == 6) && mounted) await _d.refresh();
  }

  /// Everything about the group or page itself. A new address opens as a new screen; a deleted one closes this screen.
  Future<void> _settings() async {
    final was = '${_group['url']}'.split('/').last, to = await Native.push<String>(widget.kind == 'page' ? PageEditPage(was) : GroupEditPage(was));
    if (!mounted) return;
    if (to == null || to == was) return _d.refresh();
    Navigator.pop(context);
    if (to.isNotEmpty) await Native.push(SpacePage(widget.kind, to));
  }

  Json get _group => _d.first['space'] as Json;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _d,
        builder: (context, _) {
          final s = _d.first['space'] as Map<String, dynamic>?;
          return Scaffold(
            backgroundColor: pageGrey(context),
            appBar: AppBar(title: Text('${s?['title'] ?? ''}'), actions: [
              if (s != null && (s['admin'] == true || s['mod'] == true) && widget.kind == 'group')
                PopupMenuButton<int>(
                  tooltip: 'Manage group',
                  icon: Badge(isLabelVisible: (s['asks'] as int? ?? 0) + (s['waits'] as int? ?? 0) > 0, label: Text('${(s['asks'] as int? ?? 0) + (s['waits'] as int? ?? 0)}'), child: const Icon(Icons.settings_outlined)),
                  onSelected: (i) => i == 2 ? _settings() : _manage(i),
                  itemBuilder: (_) => [
                    if (s['privacy'] != 'public') PopupMenuItem(value: 0, child: Text((s['asks'] as int? ?? 0) > 0 ? 'Join requests (${s['asks']})' : 'Join requests')),
                    if ((s['waits'] as int? ?? 0) > 0) PopupMenuItem(value: 6, child: Text('Posts to approve (${s['waits']})')),
                    const PopupMenuItem(value: 3, child: Text('Members')),
                    if (s['admin'] == true) ...const [
                      PopupMenuItem(value: 1, child: Text('Rules and questions')),
                      PopupMenuItem(value: 4, child: Text('Blocked')),
                      PopupMenuItem(value: 5, child: Text('History')),
                      PopupMenuItem(value: 2, child: Text('All settings')),
                    ],
                  ],
                )
              else if (s != null) IconButton(tooltip: s['admin'] == true ? 'Settings' : 'Share', icon: Icon(s['admin'] == true ? Icons.settings_outlined : Icons.ios_share), onPressed: () => s['admin'] == true ? _settings() : shareLink(context, '${s['url']}', title: '${s['title']}')),
            ]),
            floatingActionButton: s?['post'] != true ? null : FloatingActionButton.extended(onPressed: () async { final ok = await Native.push<bool>(ComposePage(handle: widget.kind, id: s!['id'] as int, where: '${s['title']}')); if (ok == true) _d.refresh(); }, icon: const Icon(Icons.edit), label: const Text('Post')),
            body: PagedList(_d, header: s == null ? null : Column(children: [for (final a in s['appeal'] is List ? s['appeal'] as List : const []) if (a is Map) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: AppealCard(a.cast<String, dynamic>(), done: _d.refresh)), if (widget.kind == 'page') PageNotes(s, invite: mapOf(_d.first['invite']), appeal: mapOf(_d.first['appeal']), done: _d.refresh), _head(context, s), if (widget.kind == 'page' && _d.first['business'] is Map) PageBusiness(s, Map<String, dynamic>.from(_d.first['business'] as Map), reload: _d.refresh)]), empty: s?['open'] == false ? 'Join this group to see its posts.' : s?['paid'] == true ? 'Subscribe on the website to see the posts.' : 'No posts yet', item: (_, p, __) => FeedItem(p, key: ObjectKey(p), changed: () {})),
          );
        },
      );

  Widget _head(BuildContext context, Json s) {
    final c = Theme.of(context).colorScheme, group = widget.kind == 'group', st = '${s['state']}';
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if ('${s['cover']}'.isEmpty) Container(height: 110, decoration: const BoxDecoration(gradient: Look.fade)) else Pic('${s['cover']}', height: 170),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar('${s['avatar']}', 28),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${s['title']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)), Text('${count(s['count'] as int? ?? 0)} ${group ? 'members · ${s['privacy']}' : 'likes'}', style: TextStyle(color: c.onSurfaceVariant))])),
            ]),
            if ('${s['about']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${s['about']}', maxLines: 6, overflow: TextOverflow.ellipsis)),
            if ((s['asks'] as int? ?? 0) > 0) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton.icon(onPressed: () => _manage(0), icon: const Icon(Icons.group_add_outlined, size: 19), label: Text(s['asks'] == 1 ? '1 person wants to join' : '${s['asks']} people want to join'))),
            if ((s['waits'] as int? ?? 0) > 0) Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton.tonalIcon(onPressed: () => _manage(6), icon: const Icon(Icons.fact_check_outlined, size: 19), label: Text(s['waits'] == 1 ? '1 post waits for approval' : '${s['waits']} posts wait for approval'))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: st.isEmpty ? FilledButton(onPressed: _busy ? null : () => _do(s), child: Text(group ? 'Join group' : 'Like')) : OutlinedButton(onPressed: _busy ? null : () => _do(s), child: Text(st == 'asked' ? 'Cancel request' : group ? 'Leave group' : 'Unlike'))),
              const SizedBox(width: 8),
              Expanded(child: FilledButton.tonal(onPressed: () => Native.push(PhotosPage(s['id'] as int, kind: widget.kind)), child: const Text('Photos'))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class PhotosPage extends StatefulWidget {
  final int id;
  final String kind;
  const PhotosPage(this.id, {super.key, this.kind = 'user'});
  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
  late final _d = Paged('photos', query: {'id': '${widget.id}', 't': widget.kind})..start();
  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Photos')),
        body: PagedList(_d, columns: 2, empty: 'No photos yet', item: (_, x, i) => GestureDetector(
              onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList([for (final p in _d.items) '${p['src']}'], i, acts: ownPics(_d)))),
              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Pic('${x['src']}', height: 262, parts: 2)),
            )),
      );
}
