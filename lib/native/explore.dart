import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'lists.dart';
import 'post.dart';
import 'widgets.dart';

String _idOf(Module m) => Uri.parse(m.url).pathSegments.first;

/// Everything else a member can browse, after the modules.
const _places = [
  Module('Reels', Icons.slow_motion_video, '${AppConfig.site}/reels', Color(0xFFC2185B)),
  Module('Groups', Icons.groups, '${AppConfig.site}/groups', Color(0xFF1D4F91)),
  Module('Pages', Icons.flag, '${AppConfig.site}/pages', Color(0xFFB4491F)),
  Module('Blogs', Icons.article, '${AppConfig.site}/blogs', Color(0xFF6B4F2A)),
  Module('People', Icons.person_search, '${AppConfig.site}/people', Color(0xFF0E7A43)),
];

class _Tile extends StatelessWidget {
  final Module m;
  const _Tile(this.m);
  @override
  Widget build(BuildContext context) {
    // the module's own colour, lighter at night so it stays readable
    final c = Theme.of(context).brightness == Brightness.dark ? Color.lerp(m.color, Colors.white, .45)! : m.color;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Native.open(m.url),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(color: c.withValues(alpha: .13), borderRadius: BorderRadius.circular(16)), child: Icon(m.icon, color: c, size: 28)),
        const SizedBox(height: 6),
        Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
        color: Theme.of(context).colorScheme.surface,
        margin: const EdgeInsets.only(bottom: 8),
        child: Column(children: [
          _title('Explore', () => Native.push(const ExplorePage())),
          SizedBox(
            height: 92,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), children: [for (final m in modules) SizedBox(width: 88, child: _Tile(m))]),
          ),
        ]),
      );
}

/// Explore: every module, then the newest listings of each.
class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Explore'), actions: [IconButton(tooltip: 'Search', icon: const Icon(Icons.search), onPressed: () => Native.open('${AppConfig.site}/search'))]),
        body: ListView.builder(
          itemCount: modules.length + 1,
          itemBuilder: (_, i) => i == 0
              ? Container(
                  color: Theme.of(context).colorScheme.surface,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                  child: GridView.count(crossAxisCount: 4, shrinkWrap: true, padding: EdgeInsets.zero, childAspectRatio: .92, physics: const NeverScrollableScrollPhysics(), children: [for (final m in [...modules, ..._places]) _Tile(m)]),
                )
              : _Newest(modules[i - 1], key: ValueKey(modules[i - 1].label)),
        ),
      );
}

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
