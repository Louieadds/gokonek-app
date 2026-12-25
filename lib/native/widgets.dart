import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'api.dart';
import 'form.dart';
import 'post.dart';
import 'profile.dart';
import 'site.dart';
import 'video.dart';

const reactions = {'like': '👍', 'love': '❤️', 'haha': '😂', 'yay': '🥳', 'wow': '😮', 'sad': '😢', 'angry': '😡'};

String ago(dynamic v) {
  final s = v is int ? v : 0;
  if (s < 60) return 'Just now';
  if (s < 3600) return '${s ~/ 60}m';
  if (s < 86400) return '${s ~/ 3600}h';
  if (s < 604800) return '${s ~/ 86400}d';
  if (s < 31536000) return '${s ~/ 604800}w';
  return '${s ~/ 31536000}y';
}

String count(int v) => v < 1000 ? '$v' : v < 1000000 ? '${(v / 1000).toStringAsFixed(1)}K' : '${(v / 1000000).toStringAsFixed(1)}M';

Color pageGrey(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF0E0F12) : const Color(0xFFF0F1F4);

class Avatar extends StatelessWidget {
  final String url;
  final double r;
  const Avatar(this.url, this.r, {super.key});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: r,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        foregroundImage: url.startsWith('http') ? ResizeImage(CachedNetworkImageProvider(url), width: r > 30 ? 320 : 160) : null,
        onForegroundImageError: url.startsWith('http') ? (_, __) {} : null,
        child: Icon(Icons.person, size: r, color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}

/// A picture, decoded at screen size so long lists stay smooth on phones with little memory.
class Pic extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? height;
  final int parts; // how many of these fit side by side
  const Pic(this.url, {super.key, this.fit = BoxFit.cover, this.height, this.parts = 1});
  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    final grey = Theme.of(context).colorScheme.surfaceContainerHighest;
    if (!url.startsWith('http')) return Container(height: height ?? 160, color: grey, alignment: Alignment.center, child: const Icon(Icons.image_outlined));
    return CachedNetworkImage(
      imageUrl: url,
      width: double.infinity,
      height: height,
      fit: fit,
      memCacheWidth: (m.size.width * m.devicePixelRatio / parts).round().clamp(240, 1440),
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => Container(height: height ?? 260, color: grey),
      errorWidget: (_, __, ___) => Container(height: height ?? 160, color: grey, alignment: Alignment.center, child: const Icon(Icons.broken_image_outlined)),
    );
  }
}

class NameLine extends StatelessWidget {
  final Json p;
  final double size;
  const NameLine(this.p, {super.key, this.size = 15.5});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text('${p['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: size))),
        if (p['verified'] == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0))),
      ]);
}

/// Members open in the app; pages and the rest open on the website.
void openPerson(Json p) {
  final id = p['uid'] is int ? p['uid'] as int : 0;
  if (id > 0) {
    Native.push(ProfilePage(id: id));
  } else if ('${p['profile'] ?? ''}'.isNotEmpty) {
    Native.open('${p['profile']}');
  }
}

/// Like / unlike with the result on screen at once, put back when the website says no.
Future<void> doReact(BuildContext context, Json p, String reaction, VoidCallback changed, {bool comment = false}) async {
  if (p['sending'] == true) return;
  final was = '${p['mine'] ?? ''}', likes = p['likes'] as int? ?? 0, off = was == reaction;
  p['sending'] = true;
  p['mine'] = off ? '' : reaction;
  p['likes'] = likes + (off ? -1 : (was.isEmpty ? 1 : 0));
  changed();
  HapticFeedback.selectionClick();
  try {
    await GkApi.react(p['id'] as int, reaction, !off, comment: comment);
  } catch (e) {
    p['likes'] = likes;
    p['mine'] = was;
    if (context.mounted) Native.say(context, e);
  }
  p.remove('sending');
  changed();
}

void pickReaction(BuildContext context, ValueChanged<String> onPick) => showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Row(children: [
            for (final e in reactions.entries)
              Expanded(
                child: IconButton(
                  tooltip: e.key,
                  icon: FittedBox(child: Text(e.value, style: const TextStyle(fontSize: 30))),
                  onPressed: () { Navigator.pop(ctx); onPick(e.key); },
                ),
              ),
          ]),
        ),
      ),
    );

/// A scrolling list over a [Paged]: pull to refresh, loads more by itself, says when there is nothing or no signal.
class PagedList extends StatefulWidget {
  final Paged data;
  final Widget Function(BuildContext, Json, int) item;
  final Widget? header;
  final String empty;
  final ScrollController? controller;
  final int columns;
  const PagedList(this.data, {super.key, required this.item, this.header, this.empty = 'Nothing here yet', this.controller, this.columns = 1});
  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> {
  late final ScrollController _own = ScrollController();
  ScrollController get _c => widget.controller ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: widget.data.refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 1600) widget.data.loadMore();
            return false;
          },
          child: ListenableBuilder(
            listenable: widget.data,
            builder: (context, _) {
              final d = widget.data, l = d.items, n = widget.columns;
              return CustomScrollView(controller: _c, physics: const AlwaysScrollableScrollPhysics(), slivers: [
                if (widget.header != null) SliverToBoxAdapter(child: widget.header),
                if (n == 1)
                  SliverList.builder(itemCount: l.length, itemBuilder: (c, i) => widget.item(c, l[i], i))
                else
                  SliverPadding(
                    padding: const EdgeInsets.all(8),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 262),
                      itemCount: l.length,
                      itemBuilder: (c, i) => widget.item(c, l[i], i),
                    ),
                  ),
                SliverToBoxAdapter(child: _end(context, d)),
              ]);
            },
          ),
        ),
      );

  Widget _end(BuildContext context, Paged d) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
        child: Center(
          child: d.failed
              ? TextButton.icon(onPressed: d.retry, icon: const Icon(Icons.refresh), label: Text(d.error ?? 'No connection. Tap to try again'))
              : d.busy || (d.more && d.items.isNotEmpty) || !d.loaded
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(d.items.isEmpty ? widget.empty : 'You are all caught up', textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      );
}

/// A post or an ad in a feed.
class FeedItem extends StatelessWidget {
  final Json item;
  final VoidCallback changed;
  final VoidCallback? onHidden;
  const FeedItem(this.item, {super.key, required this.changed, this.onHidden});
  @override
  Widget build(BuildContext context) {
    if (item['type'] != 'ad') return PostCard(item, changed: changed, onHidden: onHidden);
    // counted (and charged) only when at least half of it was on the screen for a second, like on the website
    return VisibilityDetector(
      key: ValueKey('ad${item['ad']}${identityHashCode(item)}'),
      onVisibilityChanged: (v) {
        item['half'] = v.visibleFraction >= .5;
        if (item['half'] == true) Future.delayed(const Duration(seconds: 1), () { if (item['half'] == true) GkApi.adSeen(item); });
      },
      child: item['post'] is Map ? _promoted(context) : _ad(context),
    );
  }

  Widget _promoted(BuildContext context) {
    if (item['post'] is! Json) item['post'] = Map<String, dynamic>.from(item['post'] as Map);
    return PostCard(item['post'] as Json, changed: changed, sponsored: true, onOpened: () => GkApi.adTap(item));
  }

  Widget _ad(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    void tap() { GkApi.adTap(item); Native.open('${item['url']}'); }
    return Container(
      color: c.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 8),
          child: Row(children: [
            Avatar('${item['avatar']}', 20),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NameLine(item), Text('Sponsored', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))])),
            IconButton(
              tooltip: 'Why am I seeing this ad?',
              icon: const Icon(Icons.info_outline, size: 20),
              onPressed: () => showDialog(context: context, builder: (d) => AlertDialog(title: const Text('Why am I seeing this ad?'), content: Text('This advertiser wants to reach:\n\n• ${(item['why'] as List? ?? []).join('\n• ')}'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close'))])),
            ),
          ]),
        ),
        if ('${item['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: Text('${item['text']}', maxLines: 6, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.38))),
        if ('${item['image']}'.isNotEmpty)
          GestureDetector(onTap: tap, child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 460), child: Pic('${item['image']}')))
        else if ('${item['video']}'.isNotEmpty)
          VideoThumb(const {}, onTap: () => openVideo(context, '${item['video']}')),
        Container(
          color: c.surfaceContainerHighest.withValues(alpha: .5),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ('${item['site']}'.isNotEmpty) Text('${item['site']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
              Text('${item['title']}'.isEmpty ? '${item['name']}' : '${item['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            ])),
            const SizedBox(width: 10),
            FilledButton.tonal(onPressed: tap, child: Text('${item['cta']}')),
          ]),
        ),
      ]),
    );
  }
}

class PostCard extends StatefulWidget {
  final Json post;
  final VoidCallback changed;
  final VoidCallback? onHidden, onOpened;
  final bool sponsored, alone; // alone: on its own page, all text shown
  const PostCard(this.post, {super.key, required this.changed, this.onHidden, this.onOpened, this.sponsored = false, this.alone = false});
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late bool _full = widget.alone;

  void _openPost() {
    widget.onOpened?.call();
    if (widget.alone) return;
    if (widget.post['locked'] == true) return Native.openWeb('${widget.post['url']}');
    Native.push(PostPage(id: widget.post['id'] as int, post: widget.post)).then((_) => widget.changed());
  }

  Future<void> _more() async {
    final p = widget.post, saved = p['saved'] == true, own = p['own'] == true, plain = p['product'] == null && !const ['article', 'job', 'offer', 'course', 'funding', 'live'].contains(p['type']);
    final pick = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        ListTile row(IconData i, String l, String v) => ListTile(leading: Icon(i), title: Text(l), onTap: () => Navigator.pop(ctx, v));
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            row(saved ? Icons.bookmark : Icons.bookmark_border, saved ? 'Remove from Saved' : 'Save post', 'save'),
            row(Icons.link, 'Copy link', 'link'),
            if (own && plain) row(Icons.edit_outlined, 'Edit text', 'edit'),
            if (own) row(Icons.delete_outline, 'Delete post', 'delete'),
            if (widget.onHidden != null && !own) row(Icons.visibility_off_outlined, 'Hide this post', 'hide'),
            if (!own) row(Icons.flag_outlined, 'Report', 'report'),
            row(Icons.open_in_new, own ? 'More options on the website' : 'Open on the website', 'web'),
          ]),
        );
      },
    );
    if (!mounted || pick == null) return;
    final id = p['id'] as int;
    try {
      switch (pick) {
        case 'save':
          await GkApi.postAction(saved ? 'unsave_post' : 'save_post', id);
          p['saved'] = !saved;
          if (mounted) Native.say(context, saved ? 'Removed from Saved' : 'Saved');
        case 'link':
          await Clipboard.setData(ClipboardData(text: '${p['url']}'));
          if (mounted) Native.say(context, 'Link copied');
        case 'hide':
          await GkApi.postAction('hide_post', id);
          widget.onHidden?.call();
        case 'report':
          Native.push(FormPage(modal: 'data/report.php?do=create&handle=post&id=$id', title: 'Report this post'));
        case 'edit':
          final t = await _ask('Edit post', '${p['text']}', 'Save');
          if (t == null) return;
          await GkApi.post('/includes/ajax/posts/edit.php', {'handle': 'post', 'id': '$id', 'message': t});
          p['text'] = t;
          _changed();
        case 'delete':
          final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Delete this post?'), content: const Text('This cannot be undone.'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete'))]));
          if (yes != true) return;
          await GkApi.postAction('delete_post', id);
          if (!mounted) return;
          Native.say(context, 'Deleted');
          widget.alone ? Navigator.of(context).maybePop() : widget.onHidden?.call();
        case 'web':
          Native.openWeb('${p['url']}');
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<String?> _ask(String title, String text, String button) {
    final t = TextEditingController(text: text);
    return showDialog<String>(context: context, builder: (d) => AlertDialog(title: Text(title), content: TextField(controller: t, autofocus: true, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: Text(button))]));
  }

  Future<void> _share() async {
    final p = widget.post, open = p['privacy'] == 'public' || '${p['group']}'.isNotEmpty;
    final pick = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (open) ListTile(leading: const Icon(Icons.reply, textDirection: TextDirection.rtl), title: const Text('Share on my timeline'), onTap: () => Navigator.pop(ctx, 'time')),
      ListTile(leading: const Icon(Icons.link), title: const Text('Copy link'), onTap: () => Navigator.pop(ctx, 'link')),
      ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('To a page, group or chat'), onTap: () => Navigator.pop(ctx, 'web')),
    ])));
    if (!mounted || pick == null) return;
    if (pick == 'web') return Native.openWeb('${p['url']}');
    if (pick == 'link') { await Clipboard.setData(ClipboardData(text: '${p['url']}')); if (mounted) Native.say(context, 'Link copied'); return; }
    final t = await _ask('Say something (optional)', '', 'Share');
    if (t == null) return;
    try {
      await GkApi.post('/includes/ajax/posts/share.php?do=publish&post_id=${p['id']}', {'share_to': 'timeline', 'message': t});
      p['shares'] = (p['shares'] as int? ?? 0) + 1;
      if (mounted) { Native.say(context, 'Shared on your timeline'); _changed(); }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final c = Theme.of(context).colorScheme;
    final likes = p['likes'] as int? ?? 0, comments = p['comments'] as int? ?? 0, shares = p['shares'] as int? ?? 0;
    final mine = '${p['mine'] ?? ''}';
    final small = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return Container(
      color: c.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ..._content(p, c),
        if (likes + comments + shares > 0)
          InkWell(
            onTap: _openPost,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
              child: Row(children: [
                if (likes > 0) Text('${(p['top'] as List? ?? []).map((k) => reactions[k] ?? '').join()} ${count(likes)}', style: small),
                const SizedBox(width: 12),
                Expanded(child: Text([if (comments > 0) '${count(comments)} comment${comments == 1 ? '' : 's'}', if (shares > 0) '${count(shares)} share${shares == 1 ? '' : 's'}'].join(' · '), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
              ]),
            ),
          ),
        Row(children: [
          _action(
            mine.isEmpty ? const Icon(Icons.thumb_up_outlined, size: 20) : Text(reactions[mine] ?? '👍', style: const TextStyle(fontSize: 18)),
            mine.isEmpty ? 'Like' : '${mine[0].toUpperCase()}${mine.substring(1)}',
            mine.isEmpty ? null : c.primary,
            () => doReact(context, p, mine.isEmpty ? 'like' : mine, _changed),
            onLong: () => pickReaction(context, (r) { if (p['mine'] != r) doReact(context, p, r, _changed); }),
          ),
          if (p['comments_off'] != true && !widget.alone) _action(const Icon(Icons.mode_comment_outlined, size: 20), 'Comment', null, _openPost),
          _action(const Icon(Icons.reply, size: 20, textDirection: TextDirection.rtl), 'Share', null, _share),
        ]),
      ]),
    );
  }

  void _changed() {
    if (mounted) setState(() {});
    widget.changed();
  }

  Widget _action(Widget icon, String label, Color? color, VoidCallback onTap, {VoidCallback? onLong}) => Expanded(
        child: TextButton.icon(
          onPressed: onTap,
          onLongPress: onLong,
          style: TextButton.styleFrom(foregroundColor: color ?? Theme.of(context).colorScheme.onSurfaceVariant, minimumSize: const Size(0, 46)),
          icon: icon,
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );

  List<Widget> _content(Json p, ColorScheme c, {bool nested = false}) {
    final photos = [for (final x in (p['photos'] as List? ?? [])) '$x'];
    final text = '${p['text'] ?? ''}', group = '${p['group'] ?? ''}';
    final card = p['card'] as Map?, video = p['video'] as Map?, origin = p['origin'] as Map?;
    return [
      InkWell(
        onTap: () => openPerson(p),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, nested ? 12 : 8, nested ? 14 : 4, 8),
          child: Row(children: [
            Avatar('${p['avatar'] ?? ''}', nested ? 16 : 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NameLine(p),
                Row(children: [
                  Flexible(child: Text('${widget.sponsored && !nested ? 'Sponsored · ' : ''}${group.isEmpty ? '' : '$group · '}${ago(p['ago'])} · ', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
                  Icon(p['privacy'] == 'public' ? Icons.public : p['privacy'] == 'friends' ? Icons.group : Icons.lock, size: 13, color: c.onSurfaceVariant),
                ]),
              ]),
            ),
            if (!nested) IconButton(tooltip: 'More', icon: const Icon(Icons.more_horiz), onPressed: _more),
          ]),
        ),
      ),
      if (text.isNotEmpty)
        GestureDetector(
          onTap: () => _full ? _openPost() : setState(() => _full = true),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(text, maxLines: _full ? null : 6, overflow: _full ? null : TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.38)),
          ),
        ),
      if (p['locked'] == true) _cardBox(c, {'title': 'This post has restricted content', 'sub': 'Tap to open', 'image': ''}, () => Native.openWeb('${p['url']}')),
      if (photos.isNotEmpty) PhotoGrid(photos),
      if (video != null)
        VideoThumb(video, onTap: () {
          widget.onOpened?.call();
          final v = Map<String, dynamic>.from(video);
          if ('${v['src']}'.isEmpty) return Native.openWeb('${p['url']}');
          GkApi.videoSeen(v);
          openVideo(context, '${v['src']}');
        }),
      if (card != null) _cardBox(c, card, () {
        widget.onOpened?.call();
        final u = '${card['url']}';
        if (p['product'] != null) { widget.alone ? Native.openWeb(u) : Native.push(PostPage(id: p['id'] as int)); } else if (u == p['url']) { p['type'] == 'article' ? Native.push(SitePage('/blogs/${p['id']}')) : Native.openWeb(u); } else { Native.open(u); }
      }),
      if (origin != null)
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: c.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _content(Map<String, dynamic>.from(origin), c, nested: true)),
        ),
    ];
  }

  Widget _cardBox(ColorScheme c, Map card, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if ('${card['image']}'.startsWith('http')) Pic('${card['image']}', height: 200),
          Container(
            width: double.infinity,
            color: c.surfaceContainerHighest.withValues(alpha: .5),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${card['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              if ('${card['sub']}'.isNotEmpty) Text('${card['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.onSurfaceVariant)),
            ]),
          ),
        ]),
      );
}

class PhotoGrid extends StatelessWidget {
  final List<String> all;
  const PhotoGrid(this.all, {super.key});
  @override
  Widget build(BuildContext context) {
    void view(int at) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList(all, at)));
    Widget tile(int i, double h) => Expanded(
          child: GestureDetector(
            onTap: () => view(i),
            child: Stack(fit: StackFit.passthrough, children: [
              Pic(all[i], height: h, parts: 2),
              if (i == 3 && all.length > 4)
                Positioned.fill(child: Container(color: Colors.black45, alignment: Alignment.center, child: Text('+${all.length - 4}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)))),
            ]),
          ),
        );
    const gap = SizedBox(width: 2, height: 2);
    if (all.length == 1) return GestureDetector(onTap: () => view(0), child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 520), child: Pic(all[0])));
    if (all.length == 2) return Row(children: [tile(0, 240), gap, tile(1, 240)]);
    return Column(children: [
      Row(children: [tile(0, 200), gap, tile(1, 200)]),
      gap,
      Row(children: [tile(2, 160), if (all.length > 3) ...[gap, tile(3, 160)]]),
    ]);
  }
}

/// All photos of a post, scrolling down (not left and right). Tap one to zoom.
class PhotoList extends StatefulWidget {
  final List<String> urls;
  final int at;
  const PhotoList(this.urls, this.at, {super.key});
  @override
  State<PhotoList> createState() => _PhotoListState();
}

class _PhotoListState extends State<PhotoList> {
  late final _keys = [for (final _ in widget.urls) GlobalKey()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.at].currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: SingleChildScrollView(
          child: Column(children: [
            for (var i = 0; i < widget.urls.length; i++)
              Padding(
                key: _keys[i],
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                      body: SizedBox.expand(child: InteractiveViewer(maxScale: 5, child: CachedNetworkImage(imageUrl: widget.urls[i], fit: BoxFit.contain))),
                    ),
                  )),
                  child: Pic(widget.urls[i], fit: BoxFit.fitWidth),
                ),
              ),
          ]),
        ),
      );
}
