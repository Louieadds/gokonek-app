import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'post.dart';
import 'widgets.dart';
import 'game.dart';

/// What each page says on top: title, line, colour, icon, words when empty, the site's form to add one.
const _kinds = <String, (String, String, Color, IconData, String, String, String)>{
  'watch': ('Watch', 'Explore the latest videos', Color(0xFFB91C1C), Icons.ondemand_video_outlined, 'No videos yet', 'Upload video', 'video'),
  'blogs': ('Blogs', 'Read and share stories, tips and guides', Color(0xFF6B4F2A), Icons.article_outlined, 'No blogs yet', 'Write a blog', 'web:/blogs/new'),
  'courses': ('Courses', 'Discover new courses', Color(0xFF7C3AED), Icons.school_outlined, 'No courses yet', 'Post a course', 'posts/course.php?do=create'),
  'offers': ('Offers', 'Discover new offers', Color(0xFFB45309), Icons.local_offer_outlined, 'No offers yet', 'Post an offer', 'posts/offer.php?do=create'),
};

/// Watch, Blogs, Courses and Offers.
class BrowsePage extends StatefulWidget {
  final String kind;
  const BrowsePage(this.kind, {super.key});
  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  final _q = TextEditingController();
  int _cat = 0;
  List<Map> _cats = [];
  bool get _video => widget.kind == 'watch';
  /// Watch and Blogs also have: from people I follow, saved, mine; and the order.
  bool get _more => _video || widget.kind == 'blogs';
  String _show = '', _sort = '';
  late Paged _data = _make();
  Paged _make() => Paged('browse',
      query: {'t': widget.kind, if (_more) 'cards': '1', if (_show.isNotEmpty) 'tab': _show, if (_sort.isNotEmpty) 'sort': _sort, if (_cat > 0) 'cat': '$_cat', if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()},
      saveAs: _cat == 0 && _q.text.trim().isEmpty && _show.isEmpty && _sort.isEmpty ? 'b2_${widget.kind}' : null,
      onFirst: (j) { final l = (j['cats'] as List? ?? []).whereType<Map>().toList(); if (l.isNotEmpty) _cats = l; })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _data.dispose();
    _q.dispose();
    super.dispose();
  }

  Future<void> _add(String to) async {
    if (to == 'video') { if (await Native.push<bool>(const ComposePage(video: true)) == true) _again(); return; }
    if (to.startsWith('web:')) return Native.open('${AppConfig.site}${to.substring(4)}');
    if (await Native.push<bool>(FormPage(modal: to)) == true) _again();
  }

  /// A video or a blog, with its numbers.
  Widget _card(BuildContext context, Json x) {
    final c = Theme.of(context).colorScheme, small = TextStyle(fontSize: 12.5, color: c.onSurfaceVariant), image = '${x[_video ? 'thumb' : 'cover'] ?? ''}', views = x['views'] as int? ?? 0, says = x['comments'] as int? ?? 0, cat = '${x[_video ? 'category' : 'category_name'] ?? ''}';
    return Container(
      key: ObjectKey(x),
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Material(type: MaterialType.transparency, child: InkWell(
        onTap: () => _video ? Native.push(PostPage(id: x['id'] as int)) : Native.open('${x['url']}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_video || image.isNotEmpty) Stack(alignment: Alignment.center, children: [
            Pic(image, height: 190),
            if (_video) const CircleAvatar(radius: 26, backgroundColor: Colors.black54, child: Icon(Icons.play_arrow, color: Colors.white, size: 34)),
            if ('${x['length'] ?? ''}'.isNotEmpty) Positioned(right: 8, bottom: 8, child: Badge2('${x['length']}', Colors.black87)),
          ]),
          Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (x['pending'] == true) const Padding(padding: EdgeInsets.only(bottom: 6), child: Badge2('Waiting for approval', Color(0xFF92400E))),
            Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700)),
            if (!_video && '${x['text'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${x['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.onSurfaceVariant))),
            const SizedBox(height: 6),
            Text([if (cat.isNotEmpty) cat, if ((x['minutes'] as int? ?? 0) > 0) '${x['minutes']} min read', '${count(views)} view${views == 1 ? '' : 's'}', if (says > 0) '${count(says)} comment${says == 1 ? '' : 's'}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
            const SizedBox(height: 6),
            Row(children: [Avatar('${x['picture'] ?? ''}', 10), const SizedBox(width: 6), Expanded(child: Text('${x['name']} · ${ago(x['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small))]),
          ])),
        ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (title, text, color, icon, none, add, to) = _kinds[widget.kind]!;
    final c = Theme.of(context).colorScheme;
    final find = _cat > 0 || _q.text.trim().isNotEmpty || _show.isNotEmpty;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(title)),
      floatingActionButton: add.isEmpty ? null : FloatingActionButton.extended(backgroundColor: color, onPressed: () => _add(to), icon: const Icon(Icons.add), label: Text(add)),
      body: PagedList(
        _data,
        key: ObjectKey(_data),
        empty: '',
        header: ListenableBuilder(
          listenable: _data,
          builder: (context, _) => Column(children: [
            Hero2(id: widget.kind, title: title, text: text, color: color, hint: 'Search $title', search: _q, go: _again),
            if (_more) Pills([
              for (final (k, l) in const [('', 'All'), ('following', 'Following'), ('saved', 'Saved'), ('mine', 'Mine')]) (l, _show == k, () { _show = k; _again(); }),
              for (final (k, l) in [(_video ? 'watched' : 'read', _video ? 'Most watched' : 'Most read'), ('talked', 'Most talked about')]) (l, _sort == k, () { _sort = _sort == k ? '' : k; _again(); }),
            ]),
            if (_cats.isNotEmpty) Pills([('All', _cat == 0, () { _cat = 0; _again(); }), for (final x in _cats) ('${x['name']}', _cat == x['id'], () { _cat = x['id'] as int; _again(); })]),
            if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: icon, title: find ? 'Nothing found' : none, text: find ? 'Try another word or category.' : '', button: find ? 'Show all' : add.isEmpty ? null : add, onTap: find ? () { _cat = 0; _show = ''; _q.clear(); _again(); } : () => _add(to)) else const SizedBox(height: 6),
          ]),
        ),
        item: (_, x, __) => _more
            ? _card(context, x)
            : Container(
                decoration: Look.card(context),
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () => Native.open('${x['url']}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if ('${x['image']}'.isNotEmpty) Pic('${x['image']}', height: 170),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w700)),
                            if ('${x['sub']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${x['sub']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: widget.kind == 'courses' ? Look.priceOn(context) : c.onSurfaceVariant, fontSize: 13.5, fontWeight: FontWeight.w500))),
                            const SizedBox(height: 6),
                            Row(children: [Avatar('${x['avatar']}', 10), const SizedBox(width: 6), Expanded(child: Text('${x['by']} · ${ago(x['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)))]),
                          ])),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The list of games; a game itself is a page of its maker, so it opens in the window of the website.
class GamesPage extends StatefulWidget {
  const GamesPage({super.key});
  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  int _tab = 0;
  late Paged _data = _make();
  Paged _make() => Paged('games', query: {if (_tab == 1) 't': 'mine'}, saveAs: 'games_$_tab')..start();
  @override
  void dispose() { _data.dispose(); super.dispose(); }
  void _to(int i) {
    final old = _data;
    setState(() { _tab = i; _data = _make(); });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Games')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          columns: 2,
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (_, __) => Column(children: [
            TopTabs(const [('Discover', 0), ('Your Games', 0)], _tab, _to),
            const Hero2(id: 'games', title: 'Games', text: 'Play for free and beat the best score', color: Color(0xFF5B21B6)),
            if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: Icons.sports_esports_outlined, title: _tab == 1 ? 'You have not played a game yet' : 'No games yet'),
          ])),
          item: (_, x, __) => Container(
            decoration: Look.card(context),
            clipBehavior: Clip.antiAlias,
            child: Material(type: MaterialType.transparency, child: InkWell(onTap: () => Native.push(GamePage(x['id'] as int, title: '${x['title']}')), child: Column(children: [
              Pic('${x['image']}', height: 168, parts: 2),
              Expanded(child: Padding(padding: const EdgeInsets.all(8), child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), SizedBox(width: double.infinity, height: 36, child: FilledButton(style: FilledButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => Native.push(GamePage(x['id'] as int, title: '${x['title']}')), child: const Text('Play')))]))),
            ]))),
          ),
        ),
      );
}
