import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'keep.dart';
import 'lists.dart';
import 'look.dart';
import 'post.dart';
import 'widgets.dart';

String _idOf(Module m) => Uri.parse(m.url).pathSegments.first;

/// The website's own side menu. It is read from the page each time, so what is added on the website shows here by itself.
class SiteMenu {
  static final now = ValueNotifier<List<(String, String, String)>>(_first); // group, label, address
  static bool _read = false;

  static void take(dynamic l) {
    final n = [for (final x in (l as List? ?? [])) if (x is Map && '${x['label'] ?? ''}'.isNotEmpty && '${x['url'] ?? ''}'.startsWith('http')) ('${x['group'] ?? ''}', '${x['label']}', '${x['url']}')];
    if (n.length < 10) return; // a page without the full menu
    now.value = n;
    Saved.write('sitemenu', {'items': [for (final x in n) {'group': x.$1, 'label': x.$2, 'url': x.$3}]});
  }

  static Future<void> load() async {
    if (_read) return;
    _read = true;
    final j = await Saved.read('sitemenu');
    if (j != null && identical(now.value, _first)) take(j['items']);
  }

  /// The groups in the order of the website, without what this phone may not show.
  static Map<String, List<Module>> get groups {
    final o = <String, List<Module>>{};
    for (final (g, l, u) in now.value) {
      if (g == 'News Feed' || StoreRules.isBlocked(Uri.tryParse(u) ?? Uri())) continue;
      final (i, c) = _look(Uri.tryParse(u)?.path ?? '', '${Uri.tryParse(u)?.fragment}');
      final b = RegExp(r'/boosted/(posts|pages|groups|events)/?$').firstMatch(u)?.group(1);
      (o[g.isEmpty ? 'More' : g[0].toUpperCase() + g.substring(1).toLowerCase()] ??= []).add(Module(b == null ? l : 'Boost $b', i, u, c)); // the website says only "Posts" under Boosted
    }
    return o;
  }

  static (IconData, Color) _look(String p, String f) {
    for (final m in modules) { if (p.replaceAll('/', '') == _idOf(m)) return (m.icon, m.color); }
    for (final (k, i, c) in _icons) { if ('$p#$f'.contains(k)) return (i, Color(c)); }
    return (Icons.apps, Look.blue);
  }

  static const _icons = [
    ('calendar', Icons.calendar_month_outlined, 0xFF2563EB), ('budget', Icons.savings_outlined, 0xFF15803D), ('resume', Icons.badge_outlined, 0xFF7C3AED), ('gonotes', Icons.sticky_note_2_outlined, 0xFFB45309),
    ('my/blogs', Icons.edit_note, 0xFF6B4F2A), ('my/products', Icons.inventory_2_outlined, 0xFF0369A1), ('my/jobs', Icons.work_outline, 0xFF0F766E), ('my/courses', Icons.menu_book_outlined, 0xFF7C3AED), ('statistics', Icons.insights, 0xFFC2185B),
    ('agarwood', Icons.park_outlined, 0xFF8A5532), ('goproperty', Icons.home_work_outlined, 0xFF0E7A43), ('goauto', Icons.garage_outlined, 0xFF8E1230), ('goservices', Icons.handyman_outlined, 0xFF4D61CF), ('gobusiness', Icons.storefront_outlined, 0xFF3F4FB8),
    ('saved', Icons.bookmark_border, 0xFF2563EB), ('scheduled', Icons.schedule, 0xFF5B21B6), ('memories', Icons.history, 0xFFB45309), ('boosted/posts', Icons.rocket_launch_outlined, 0xFFC2185B), ('boosted/pages', Icons.flag_outlined, 0xFFB4491F), ('boosted/groups', Icons.groups_outlined, 0xFF0369A1), ('boosted/events', Icons.event_outlined, 0xFF7C3AED), ('boosted', Icons.rocket_launch_outlined, 0xFFC2185B), ('ads', Icons.campaign_outlined, 0xFFB45309), ('wallet', Icons.account_balance_wallet_outlined, 0xFF15803D),
    ('people', Icons.person_search_outlined, 0xFF2563EB), ('pages', Icons.flag_outlined, 0xFFB4491F), ('groups', Icons.groups_outlined, 0xFF0369A1), ('events', Icons.event_outlined, 0xFFB4491F), ('ai-chat', Icons.smart_toy_outlined, 0xFF7C3AED), ('live-map', Icons.map_outlined, 0xFF0F766E), ('chat', Icons.forum_outlined, 0xFF2563EB),
    ('gomatch', Icons.favorite, 0xFFC2185B), ('reels', Icons.slow_motion_video, 0xFFC2185B), ('watch', Icons.ondemand_video_outlined, 0xFFB91C1C), ('blogs', Icons.article_outlined, 0xFF6B4F2A), ('jobs', Icons.work_outline, 0xFF0F766E), ('courses', Icons.school_outlined, 0xFF7C3AED), ('games', Icons.sports_esports_outlined, 0xFF5B21B6), ('developers', Icons.code, 0xFF475569), ('gostay', Icons.hotel_outlined, 0xFF0369A1),
  ];

  static const _s = AppConfig.site;
  /// The menu as it was when this app was made, for a phone that has not opened the website yet.
  static const _first = <(String, String, String)>[
    ('Mine', 'GoNotes', '$_s/gonotes'), ('Mine', 'GoCalendar', '$_s/gonotes#/calendar'), ('Mine', 'GoBudget', '$_s/gonotes#/budget'), ('Mine', 'GoResume', '$_s/gonotes#/resume'), ('Mine', 'My Blogs', '$_s/my/blogs'), ('Mine', 'My Products', '$_s/my/products'), ('Mine', 'My Jobs', '$_s/my/jobs'), ('Mine', 'My Courses', '$_s/my/courses'), ('Mine', 'Creator Studio', '$_s/statistics'), ('Mine', 'Saved', '$_s/saved'), ('Mine', 'Scheduled', '$_s/scheduled'), ('Mine', 'Memories', '$_s/memories'),
    ('Advertising', 'Ads Manager', '$_s/ads'), ('Advertising', 'Wallet', '$_s/wallet'), ('Advertising', 'Boosted Posts', '$_s/boosted/posts'), ('Advertising', 'Boosted Pages', '$_s/boosted/pages'),
    ('Explore', 'People', '$_s/people'), ('Explore', 'Pages', '$_s/pages'), ('Explore', 'Groups', '$_s/groups'), ('Explore', 'Events', '$_s/goevents'), ('Explore', 'GoServices', '$_s/goservices'), ('Explore', 'Group Chat at Channels', '$_s/chat'), ('Explore', 'Live Map', '$_s/live-map'), ('Explore', 'GK AI', '$_s/ai-chat'), ('Explore', 'AgarwoodHub', '$_s/agarwood'), ('Explore', 'GoBusiness', '$_s/gobusiness'), ('Explore', 'GoProperty', '$_s/goproperty'), ('Explore', 'GoAuto', '$_s/goauto'), ('Explore', 'Reels', '$_s/reels'), ('Explore', 'Watch', '$_s/watch'), ('Explore', 'Blogs', '$_s/blogs'), ('Explore', 'Market', '$_s/market'), ('Explore', 'Jobs', '$_s/jobs'), ('Explore', 'Courses', '$_s/courses'), ('Explore', 'Games', '$_s/games'),
  ];
}

class _Tile extends StatelessWidget {
  final Module m;
  const _Tile(this.m);
  @override
  Widget build(BuildContext context) {
    // the module's own colour, lighter at night so it stays readable
    final c = Look.on(context, m.color);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Native.open(m.url),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(color: c.withValues(alpha: .13), borderRadius: BorderRadius.circular(16)), child: Icon(m.icon, color: c, size: 28)),
        const SizedBox(height: 6),
        Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

Widget _title(String t, VoidCallback all) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 0),
      child: Row(children: [
        Expanded(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        TextButton(onPressed: all, child: const Text('See all')),
      ]),
    );

/// The modules in one row on Home.
class ExploreStrip extends StatelessWidget {
  const ExploreStrip({super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: Look.card(context),
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
        child: Column(children: [
          _title('Explore', () => Native.push(const ExplorePage())),
          SizedBox(
            height: 92,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), children: [for (final m in modules) SizedBox(width: 84, child: _Tile(m))]),
          ),
        ]),
      );
}

/// Explore: every module, then the newest listings of each.
class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  @override
  void initState() { super.initState(); SiteMenu.load(); }
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Explore'), actions: [IconButton(tooltip: 'Saved listings', icon: const Icon(Icons.favorite_border), onPressed: () => Native.push(HeartsPage(Kept.hearts, 'Saved listings'))), IconButton(tooltip: 'Search', icon: const Icon(Icons.search), onPressed: () => Native.open('${AppConfig.site}/search'))]),
        body: ListView.builder(
          itemCount: modules.length + 2,
          itemBuilder: (_, i) => i == 0
              ? ValueListenableBuilder(valueListenable: SiteMenu.now, builder: (_, __, ___) {
                  final g = SiteMenu.groups, order = ['Explore', 'Mine', 'Advertising', ...g.keys.where((k) => !const ['Explore', 'Mine', 'Advertising'].contains(k))];
                  return Column(children: [for (final k in order) if (g[k] != null) _group(context, k, g[k]!)]);
                })
              : i == 1 ? const _Seen() : _Newest(modules[i - 2], key: ValueKey(modules[i - 2].label)),
        ),
      );
}

/// The listings opened last, to go back to them.
class _Seen extends StatefulWidget {
  const _Seen();
  @override
  State<_Seen> createState() => _SeenState();
}

class _SeenState extends State<_Seen> {
  @override
  void initState() { super.initState(); Kept.seen.load(); }
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Kept.seen,
        builder: (_, __) => Kept.seen.items.isEmpty ? const SizedBox() : Column(children: [
          _title('Recently viewed', () => Native.push(HeartsPage(Kept.seen, 'Recently viewed'))),
          SizedBox(height: 262, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final x in Kept.seen.items.take(10)) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: SizedBox(width: 170, child: ListingTile(x, color: Color(x['color'] as int? ?? 0xFF2563EB), onTap: () => Native.open('${x['url']}'))))])),
        ]),
      );
}

Widget _group(BuildContext context, String name, List<Module> l) => Container(
      decoration: Look.card(context),
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 2),
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: 12, bottom: 4), child: Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        GridView.count(crossAxisCount: 4, shrinkWrap: true, padding: EdgeInsets.zero, childAspectRatio: .9, physics: const NeverScrollableScrollPhysics(), children: [for (final m in l) _Tile(m)]),
      ]),
    );

class _Newest extends StatefulWidget {
  final Module m;
  const _Newest(this.m, {super.key});
  @override
  State<_Newest> createState() => _NewestState();
}

class _NewestState extends State<_Newest> with AutomaticKeepAliveClientMixin {
  late final _market = _idOf(widget.m) == 'market';
  late final _data = _market ? Paged('market', saveAs: 'market') : Paged('module', query: {'m': _idOf(widget.m)}, saveAs: 'm_${_idOf(widget.m)}');
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() { super.initState(); _data.start(); }
  @override
  void dispose() { _data.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _data,
      builder: (context, _) {
        final l = _data.items.take(10).toList();
        if (l.isEmpty && (_data.loaded || _data.failed)) return const SizedBox(); // nothing posted yet: its icon above still opens it
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(children: [
            _title(widget.m.label, () => Native.open(widget.m.url)),
            SizedBox(
              height: 262,
              child: l.isEmpty
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
                  : ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
                      for (final x in l)
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: SizedBox(width: 170, child: ListingTile(x, color: widget.m.color, onTap: () => _market ? Native.push(PostPage(id: x['id'] as int)) : Native.open('${x['url']}')))),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}
