import 'package:flutter/material.dart';

import 'api.dart';
import 'compose.dart';
import 'day.dart';
import 'explore.dart';
import 'look.dart';
import 'lists.dart';
import 'more.dart';
import 'people.dart';
import 'widgets.dart';

/// Home, drawn by the app. The last feed is kept on the phone, so it shows at once when the app opens.
class HomeScreen extends StatefulWidget {
  final Paged data;
  const HomeScreen(this.data, {super.key});
  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Home tapped while already on Home: back to the top with the newest posts.
  void toTop() {
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    widget.data.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ColoredBox(
      color: pageGrey(context),
      child: Column(children: [
        Material(
          color: c.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            child: Row(children: [
              const Expanded(child: Align(alignment: Alignment.centerLeft, child: Logo())),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Native.push(const ExplorePage()),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.grid_view_outlined, size: 22, color: c.primary), Text('Explore', style: TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w700, color: c.primary))])),
              ),
              IconButton(tooltip: 'Friends', visualDensity: VisualDensity.compact, icon: const Icon(Icons.person_add_alt), onPressed: () => Native.push(const PeoplePage())),
              IconButton(tooltip: 'Search', visualDensity: VisualDensity.compact, icon: const Icon(Icons.search), onPressed: () => Native.push(const SearchPage())),
              ValueListenableBuilder<Json>(
                valueListenable: Native.counts,
                builder: (_, n, __) => IconButton(
                  tooltip: 'Notifications',
                  visualDensity: VisualDensity.compact,
                  icon: Badge.count(count: n['notifs'] as int? ?? 0, isLabelVisible: (n['notifs'] as int? ?? 0) > 0, child: const Icon(Icons.notifications_outlined)),
                  onPressed: () => Native.push(const NotifsPage()),
                ),
              ),
            ]),
          ),
        ),
        Expanded(
          child: PagedList(
            widget.data,
            controller: _scroll,
            header: ListenableBuilder(listenable: widget.data, builder: (context, _) => _top(context, c)),
            empty: 'No posts yet',
            item: (_, p, __) => FeedItem(p, key: ObjectKey(p), changed: () {}, onHidden: () { widget.data.items.remove(p); widget.data.changed(); }),
          ),
        ),
      ]),
    );
  }

  Widget _top(BuildContext context, ColorScheme c) {
    final stories = [for (final s in (widget.data.first['stories'] as List? ?? [])) if (s is Map && (s['items'] as List? ?? []).isNotEmpty) Map<String, dynamic>.from(s)];
    return Column(children: [
      _stories(context, c, stories),
      Container(
        decoration: Look.card(context),
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Avatar('${(widget.data.first['me'] as Map?)?['avatar'] ?? ''}', 20),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () async { if (await Native.push<bool>(const ComposePage()) == true) toTop(); },
              child: Container(
                height: 44,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: c.surfaceContainerHighest.withValues(alpha: .6)),
                child: Text("What's on your mind?", style: TextStyle(color: c.onSurfaceVariant)),
              ),
            ),
          ),
          IconButton(tooltip: 'Post a photo', icon: const Icon(Icons.photo_library_outlined, color: Color(0xFF15803D)), onPressed: () async { if (await Native.push<bool>(const ComposePage(pick: true)) == true) toTop(); }),
        ]),
      ),
      const ExploreStrip(),
      Pills([for (final (l, k) in const [('Newest', ''), ('Popular', 'popular'), ('Discover', 'discover'), ('Saved', 'saved'), ('Memories', 'memories')]) (l, k.isEmpty, () { if (k.isNotEmpty) Native.push(postsPage(k)); })]),
      const SizedBox(height: 8),
    ]);
  }

  Widget _stories(BuildContext context, ColorScheme c, List<Json> stories) => Container(
        decoration: Look.card(context),
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 4, 4, 0), child: Row(children: [const Expanded(child: Text('Stories', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))), TextButton.icon(onPressed: () async { if (await Native.push<bool>(MyDayPage(widget.data)) == true) toTop(); }, icon: const Icon(Icons.auto_awesome_outlined, size: 18), label: const Text('My Day'))])),
          SizedBox(height: 172, child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          itemCount: stories.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return _story(c, null, stories.isEmpty ? 'Add My Day\nBe the first today' : 'Add My Day', '', () async { if (await Native.push<bool>(const StoryCompose()) == true) toTop(); });
            }
            final s = stories[i - 1], m = (s['items'] as List).first as Map;
            return _story(c, '${m['type'] == 'photo' ? m['src'] : m['preview']}', s['mine'] == true ? 'My Day' : '${s['name']}', '${s['avatar']}',
                () async { final r = await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => StoryPage(stories, i - 1, plus: (widget.data.first['story'] as Map?) ?? const {}))); if (r == true) { toTop(); } else if (mounted) { setState(() {}); } }, seen: daySeen(s));
          },
        )),
        ]),
      );

  Widget _story(ColorScheme c, String? image, String name, String avatar, VoidCallback onTap, {bool seen = false}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 104,
              child: Stack(fit: StackFit.expand, children: [
                if (image == null) ColoredBox(color: c.primary.withValues(alpha: .12), child: Icon(Icons.add_circle, size: 40, color: c.primary)) else Pic(image, height: 164, parts: 3),
                if (image != null) const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
                if (avatar.isNotEmpty) Positioned(left: 7, top: 7, child: Semantics(label: seen ? 'Seen' : 'New', child: CircleAvatar(radius: 18.5, backgroundColor: seen ? const Color(0xFFA9D4FF) : c.primary, child: Avatar(avatar, 15.5)))),
                Positioned(left: 8, right: 8, bottom: 8, child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: image == null ? c.onSurface : Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      );
}
