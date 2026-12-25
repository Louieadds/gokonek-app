import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'day.dart';
import 'explore.dart';
import 'lists.dart';
import 'more.dart';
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
            padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
            child: Row(children: [
              Expanded(child: Text(AppConfig.appName, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: c.primary, letterSpacing: -.5))),
              IconButton(tooltip: 'Marketplace', icon: const Icon(Icons.storefront_outlined), onPressed: () => Native.push(const MarketPage())),
              IconButton(tooltip: 'Search', icon: const Icon(Icons.search), onPressed: () => Native.push(const SearchPage())),
              ValueListenableBuilder<Json>(
                valueListenable: Native.counts,
                builder: (_, n, __) => IconButton(
                  tooltip: 'Notifications',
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
      Container(
        color: c.surface,
        margin: const EdgeInsets.only(top: 1),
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
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: c.outlineVariant)),
                child: Text("What's on your mind?", style: TextStyle(color: c.onSurfaceVariant)),
              ),
            ),
          ),
        ]),
      ),
      Container(
        color: c.surface,
        margin: const EdgeInsets.only(bottom: 8),
        height: 176,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          itemCount: stories.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return _story(c, null, 'Add My Day', '', () async { if (await Native.push<bool>(const StoryCompose()) == true) toTop(); });
            }
            final s = stories[i - 1], m = (s['items'] as List).first as Map;
            return _story(c, '${m['type'] == 'photo' ? m['src'] : m['preview']}', s['mine'] == true ? 'My Day' : '${s['name']}', '${s['avatar']}',
                () async { final r = await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => StoryPage(stories, i - 1, plus: (widget.data.first['story'] as Map?) ?? const {}))); if (r == true) toTop(); });
          },
        ),
      ),
      const ExploreStrip(),
    ]);
  }

  Widget _story(ColorScheme c, String? image, String name, String avatar, VoidCallback onTap) => Padding(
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
                if (avatar.isNotEmpty) Positioned(left: 7, top: 7, child: CircleAvatar(radius: 18, backgroundColor: c.primary, child: Avatar(avatar, 15.5))),
                Positioned(left: 8, right: 8, bottom: 8, child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: image == null ? c.onSurface : Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      );
}
