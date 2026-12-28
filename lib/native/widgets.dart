import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../config.dart';
import 'ahead.dart';
import 'api.dart';
import 'compose.dart';
import 'courses.dart';
import 'extras.dart';
import 'form.dart';
import 'live.dart';
import 'look.dart';
import 'jobs.dart';
import 'post.dart';
import 'profile.dart';
import 'save.dart';
import 'share_out.dart';
import 'site.dart';
import 'stars.dart';
import 'video.dart';
import '../store_rules.dart';

/// The same list as includes/gk-reactions.php on the website.
const _reactions = {'like': '👍', 'love': '❤️', 'super': '🌟', 'newyear': '🎆', 'haha': '😂', 'yay': '🥳', 'wow': '😮', 'sad': '😢', 'angry': '😡', 'fire': '🔥', 'clap': '👏', 'adore': '😍', 'care': '🤗', 'pray': '🙏', 'hundred': '💯', 'cool': '😎'};
final _after = {for (final e in _reactions.entries) if (e.key != 'newyear') e.key: e.value};
/// The fireworks are among them only until January 2.
Map<String, String> get reactions => partyOn ? _reactions : _after;

/// "Love", "Superlike", "Thank you".
String reactionName(String k) => const {'super': 'Superlike', 'newyear': 'Happy New Year', 'pray': 'Thank you', 'hundred': '100'}[k] ?? (k.isEmpty ? 'React' : '${k[0].toUpperCase()}${k.substring(1)}');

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

Color pageGrey(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF121419) : const Color(0xFFEEF3FB);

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
  final bool clear; // see-through art: nothing behind it
  const Pic(this.url, {super.key, this.fit = BoxFit.cover, this.height, this.parts = 1, this.clear = false});
  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    final grey = clear ? Colors.transparent : Theme.of(context).colorScheme.surfaceContainerHighest;
    if (!url.startsWith('http')) return Container(height: height ?? 160, color: grey, alignment: Alignment.center, child: const Icon(Icons.image_outlined));
    return CachedNetworkImage(
      imageUrl: url,
      width: double.infinity,
      height: height,
      fit: fit,
      memCacheWidth: (m.size.width * m.devicePixelRatio / parts).round().clamp(240, 1440),
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => Container(height: height ?? 260, color: grey),
      errorWidget: (_, __, ___) => Container(height: height ?? 160, color: grey, alignment: Alignment.center, child: clear ? null : const Icon(Icons.broken_image_outlined)),
    );
  }
}

/// A picture only signed-in members may open. Shown with the member's own pass and never kept on the phone.
class PassPic extends StatelessWidget {
  final String url;
  final double? height;
  final int parts;
  const PassPic(this.url, {super.key, this.height, this.parts = 1});
  static bool own(String u) { final x = Uri.tryParse(u); return x != null && x.scheme == 'https' && x.host == Uri.parse(AppConfig.site).host; }
  static ImageProvider? of(String u, int width) => !u.startsWith('http') ? null : ResizeImage(own(u) ? NetworkImage(u, headers: GkApi.pass) : CachedNetworkImageProvider(u) as ImageProvider, width: width);
  @override
  Widget build(BuildContext context) {
    if (!own(url)) return Pic(url, height: height, parts: parts);
    final m = MediaQuery.of(context), c = Theme.of(context).colorScheme;
    return Image(
      image: of(url, (m.size.width * m.devicePixelRatio / parts).round().clamp(240, 1440))!,
      width: double.infinity, height: height, fit: BoxFit.cover, gaplessPlayback: true,
      loadingBuilder: (_, w, p) => p == null ? w : ColoredBox(color: c.surfaceContainerHighest, child: SizedBox(width: double.infinity, height: height)),
      errorBuilder: (_, __, ___) => Container(width: double.infinity, height: height, color: c.surfaceContainerHighest, alignment: Alignment.center, child: const Icon(Icons.broken_image_outlined)),
    );
  }
}

/// The seconds since a time of the server: UTC for GoMatch; other pages use the server's own clock, so [now] is its time now.
int since(dynamic at, {String? now}) {
  final a = DateTime.tryParse('${'$at'.replaceFirst(' ', 'T')}Z'), n = now == null ? DateTime.now().toUtc() : DateTime.tryParse('${now.replaceFirst(' ', 'T')}Z');
  return a == null || n == null ? 0 : n.difference(a).inSeconds.clamp(0, 2000000000);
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
  final stars = p['stars'] as int? ?? 0, party = p['party'] as int? ?? 0;
  p['stars'] = stars + (!off && reaction == 'super' ? 1 : was == 'super' ? -1 : 0);
  p['party'] = party + (!off && reaction == 'newyear' ? 1 : was == 'newyear' ? -1 : 0);
  if (!off) {
    final k = '${comment ? 'c' : 'p'}${p['id']}';
    if (reaction == 'super') StarSeen.put(k, stars + 1);
    if (reaction == 'newyear') StarSeen.put('F$k', party + 1);
    celebrate(context, reaction);
  }
  changed();
  HapticFeedback.selectionClick();
  try {
    await GkApi.react(p['id'] as int, reaction, !off, comment: comment);
  } catch (e) {
    p['likes'] = likes;
    p['mine'] = was;
    p['stars'] = stars;
    p['party'] = party;
    if (context.mounted) Native.say(context, e);
  }
  p.remove('sending');
  changed();
}

/// Held for 2 seconds: a Superlike with its stars. One that is already there only shows them again.
void superlike(BuildContext context, Json p, VoidCallback changed, {bool comment = false}) =>
    p['mine'] == 'super' ? starBurst(context) : doReact(context, p, 'super', changed, comment: comment);

void pickReaction(BuildContext context, ValueChanged<String> onPick) => showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            for (final e in reactions.entries)
              IconButton(
                tooltip: reactionName(e.key),
                style: IconButton.styleFrom(minimumSize: const Size(52, 52), padding: EdgeInsets.zero),
                icon: Text(e.value, style: const TextStyle(fontSize: 30)),
                onPressed: () { Navigator.pop(ctx); onPick(e.key); },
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
                  SliverList.builder(itemCount: l.length, itemBuilder: (c, i) { Ahead.after(l, i); return widget.item(c, l[i], i); })
                else
                  SliverPadding(
                    padding: const EdgeInsets.all(8),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 262),
                      itemCount: l.length,
                      itemBuilder: (c, i) { Ahead.after(l, i, next: 8); return widget.item(c, l[i], i); },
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
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
      ])),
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
    if (widget.post['locked'] == true) { Native.push(SitePage('/posts/${widget.post['id']}', title: 'Post')); return; }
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
            if (own && p['type'] == 'video') row(Icons.title, 'Video title and category', 'video'),
            if (own && '${p['group']}'.isEmpty) row(Icons.lock_outline, 'Who can see this', 'privacy'),
            if (own) row(Icons.comments_disabled_outlined, p['comments_off'] == true ? 'Turn comments on' : 'Turn comments off', 'comments'),
            if (own && '${p['group']}'.isEmpty) row(Icons.push_pin_outlined, p['pinned'] == true ? 'Unpin from my profile' : 'Pin to the top of my profile', 'pin'),
            if (own && plain && p['boost'] == true) row(Icons.rocket_launch_outlined, p['boosted'] == true ? 'Stop the boost' : 'Boost this post', 'boost'),
            if (own && p['privacy'] == 'public' && !StoreRules.isBlocked(Uri(path: '/ads/new'))) row(Icons.campaign_outlined, 'Promote with an ad', 'ad'),
            if (own) row(Icons.delete_outline, 'Delete post', 'delete'),
            if (widget.onHidden != null && !own) row(Icons.visibility_off_outlined, 'Hide this post', 'hide'),
            if (!own) row(Icons.flag_outlined, 'Report', 'report'),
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
        case 'privacy':
          final v = await chooseOne(context, 'Who can see this?', const [['public', 'Everyone'], ['friends', 'Friends'], ['me', 'Only me']], '${p['privacy']}');
          if (v == null) return;
          await GkApi.post('/includes/ajax/posts/edit.php', {'handle': 'privacy', 'id': '$id', 'privacy': v});
          p['privacy'] = v;
          _changed();
        case 'comments':
          final off = p['comments_off'] == true;
          await GkApi.postAction(off ? 'enable_comments' : 'disable_comments', id);
          p['comments_off'] = !off;
          _changed();
        case 'edit':
          final t = await _ask('Edit post', '${p['text']}', 'Save');
          if (t == null) return;
          await GkApi.post('/includes/ajax/posts/edit.php', {'handle': 'post', 'id': '$id', 'message': t});
          p['text'] = t;
          _changed();
        case 'video':
          final cats = [for (final x in ((await Setup.load())['video_cats'] as List? ?? [])) if (x is Map) ['${x['id']}', '${x['name']}']], v = {...(p['video'] as Map? ?? {})};
          if (!mounted) return;
          final t = await askText(context, 'Title of the video', text: '${v['title'] ?? ''}', lines: 1, max: 120, button: cats.isEmpty ? 'Save' : 'Next');
          if (t == null || !mounted) return;
          final k = cats.isEmpty ? '${v['cat_id'] ?? 1}' : await chooseOne(context, 'Category', cats, '${v['cat_id'] ?? ''}');
          if (k == null) return;
          await GkApi.post('/includes/ajax/gk-watch.php', {'id': '$id', 'title': t.trim(), 'category': k});
          p['video'] = {...v, 'title': t.trim(), 'cat_id': int.tryParse(k) ?? 0, 'cat': cats.where((x) => x[0] == k).firstOrNull?[1] ?? ''};
          _changed();
          if (mounted) Native.say(context, 'Saved');
        case 'delete':
          final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Delete this post?'), content: const Text('This cannot be undone.'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete'))]));
          if (yes != true) return;
          await GkApi.postAction('delete_post', id);
          if (!mounted) return;
          Native.say(context, 'Deleted');
          widget.alone ? Navigator.of(context).maybePop() : widget.onHidden?.call();
        case 'pin':
          final on = p['pinned'] == true;
          await GkApi.postAction(on ? 'unpin_post' : 'pin_post', id);
          p['pinned'] = !on;
          if (mounted) Native.say(context, on ? 'Unpinned' : 'Pinned to the top of your profile');
        case 'boost':
          final on = p['boosted'] == true;
          await GkApi.postAction(on ? 'unboost_post' : 'boost_post', id);
          p['boosted'] = !on;
          if (mounted) Native.say(context, on ? 'The boost is stopped' : 'Your post is boosted');
        case 'ad':
          Native.open('${AppConfig.site}/ads/new?post=$id');
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<String?> _ask(String title, String text, String button) {
    final t = TextEditingController(text: text);
    return showDialog<String>(context: context, builder: (d) => AlertDialog(title: Text(title), content: TextField(controller: t, autofocus: true, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: Text(button))]));
  }

  Future<void> _share() => sharePost(context, widget.post, _changed);

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final c = Theme.of(context).colorScheme;
    final likes = p['likes'] as int? ?? 0, comments = p['comments'] as int? ?? 0, shares = p['shares'] as int? ?? 0;
    final mine = '${p['mine'] ?? ''}';
    final small = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return Container(
      decoration: Look.card(context),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ..._content(p, c),
        if (likes + comments + shares > 0)
          InkWell(
            onTap: _openPost,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: Row(children: [
                if (likes > 0) InkWell(onTap: () => Native.push(WhoPage('post', p['id'] as int)), child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: StarPop('p${p['id']}', p['stars'] as int? ?? 0, party: p['party'] as int? ?? 0, child: Text('${(p['top'] as List? ?? []).map((k) => reactions[k] ?? '').join()} ${count(likes)}', style: small)))),
                const SizedBox(width: 12),
                Expanded(child: Text([if (comments > 0) '${count(comments)} comment${comments == 1 ? '' : 's'}', if (shares > 0) '${count(shares)} share${shares == 1 ? '' : 's'}'].join(' · '), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
              ]),
            ),
          ),
        Divider(height: 1, color: c.outlineVariant),
        Row(children: [
          _action(
            mine.isEmpty ? const Icon(Icons.emoji_emotions_outlined, size: 20) : Text(reactions[mine] ?? '👍', style: const TextStyle(fontSize: 18)),
            reactionName(mine),
            mine.isEmpty ? null : c.primary,
            () => doReact(context, p, mine.isEmpty ? 'like' : mine, _changed),
            onLong: _faces,
            onSuper: () => superlike(context, p, _changed),
          ),
          if (p['comments_off'] != true && !widget.alone) _action(const Icon(Icons.mode_comment_outlined, size: 20), 'Comment', null, _openPost),
          _action(const Icon(Icons.ios_share, size: 19), 'Share', null, _share),
        ]),
      ])),
    );
  }

  void _changed() {
    if (mounted) setState(() {});
    widget.changed();
  }

  void _faces() { final p = widget.post; pickReaction(context, (r) { if (p['mine'] != r) doReact(context, p, r, _changed); }); }

  /// Its owner can delete a picture of the post; the only picture of a post with no words takes the post along.
  List<PicAct> _picActs(String url) {
    final p = widget.post, photos = p['photos'] as List? ?? [], ids = p['pics'] as List? ?? [], i = photos.indexOf(url);
    if (p['own'] != true || i < 0 || i >= ids.length) return const [];
    return [
      PicAct(Icons.delete_outline, 'Delete', (c) async {
        final at = photos.indexOf(url), last = photos.length == 1 && '${p['text'] ?? ''}'.trim().isEmpty;
        if (at < 0) return true;
        if (!await sure(c, last ? 'Delete this post?' : 'Delete this picture?', 'Delete', text: last ? 'This is its only picture, so the post is deleted too. This cannot be undone.' : 'This cannot be undone.')) return false;
        last ? await GkApi.postAction('delete_post', p['id'] as int) : await GkApi.deletePhoto(ids[at] as int);
        p['photos'] = [...photos]..removeAt(at);
        p['pics'] = [...ids]..removeAt(at);
        if (last && mounted && widget.onHidden != null) { widget.onHidden!(); } else { _changed(); }
        return true;
      }),
    ];
  }

  Widget _action(Widget icon, String label, Color? color, VoidCallback onTap, {VoidCallback? onLong, VoidCallback? onSuper}) => Expanded(
        child: HoldSuper(less: onLong, more: onSuper, child: TextButton.icon(
          onPressed: onTap,
          style: TextButton.styleFrom(foregroundColor: color ?? Theme.of(context).colorScheme.onSurfaceVariant, minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 4), textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
          icon: icon,
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        )),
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
                if (p['product'] != null) Text('added a product for sale', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                if ('${p['feel'] ?? ''}'.isNotEmpty) Text('${p['feel']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                if ('${p['place'] ?? ''}'.isNotEmpty) Text('📍 ${p['place']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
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
      if (text.isNotEmpty && p['color'] is Map && text.length < 300)
        GestureDetector(onTap: _openPost, child: ColorCard(p['color'] as Map, text))
      else if (text.isNotEmpty)
        GestureDetector(
          onTap: () => _full ? _openPost() : setState(() => _full = true),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(text, maxLines: _full ? null : 6, overflow: _full ? null : TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.38)),
          ),
        ),
      if (p['locked'] == true) _cardBox(c, {'title': 'This post has restricted content', 'sub': 'Tap to open', 'image': ''}, () => Native.push(SitePage('/posts/${p['id']}', title: 'Post'))),
      if (p['poll'] is List) PollBox(p, onChanged: _changed),
      if ('${p['audio'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: FilledButton.tonalIcon(onPressed: () => openVideo(context, '${p['audio']}'), icon: const Icon(Icons.play_arrow), label: const Text('Play audio'))),
      if (photos.isNotEmpty) nested || p['type'] == 'ad' || (p['id'] as int? ?? 0) <= 0 ? PhotoGrid(photos) : PhotoGrid(photos, less: _faces, more: () => superlike(context, p, _changed), acts: _picActs),
      if (video != null)
        VideoThumb(video, onTap: () {
          widget.onOpened?.call();
          final v = Map<String, dynamic>.from(video);
          if ('${v['src']}'.isEmpty) return Native.say(context, 'This video is still being prepared. Please try again in a few minutes.');
          GkApi.videoSeen(v);
          openVideo(context, '${v['src']}');
        }),
      if (p['product'] is Map && !nested) _product(p, c)
      else if (p['funding'] is Map && widget.alone && !nested) const SizedBox() // its own box stands above the post
      else if (card != null) _cardBox(c, p['funding'] is Map ? {...card, 'sub': 'Funding · ${(p['funding'] as Map)['raised']} of ${(p['funding'] as Map)['goal']}'} : card, () {
        widget.onOpened?.call();
        if (p['funding'] is Map) { Native.push(PostPage(id: p['id'] as int)); return; }
        if (p['type'] == 'course') { Native.push(CoursePage(p['id'] as int)); return; }
        final u = '${card['url']}';
        if (p['live'] is Map) { Native.push(LivePage(p['id'] as int)); return; }
        if (p['product'] != null) { if (!widget.alone) Native.push(PostPage(id: p['id'] as int)); } else if (u == p['url']) { p['type'] == 'article' ? Native.push(SitePage('/blogs/${p['id']}')) : p['type'] == 'job' ? Native.push(JobPage(p['id'] as int)) : Native.push(widget.alone ? SitePage('/posts/${p['id']}', title: 'Post') : PostPage(id: p['id'] as int)); } else { Native.open(u); }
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

  /// A Marketplace item inside a post, the way the website shows it.
  Widget _product(Json p, ColorScheme c) {
    final x = p['product'] as Map, no = (p['photos'] as List? ?? []).isEmpty, image = '${(p['card'] as Map?)?['image'] ?? ''}';
    Widget line(IconData i, String t, {Color? color}) => Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [Icon(i, size: 19, color: c.primary), const SizedBox(width: 8), Expanded(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: color == null ? null : FontWeight.w600)))]));
    void open() { widget.onOpened?.call(); if (!widget.alone) Native.push(PostPage(id: p['id'] as int, post: p)); }
    return InkWell(
      onTap: widget.alone ? null : open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (no && image.startsWith('http')) Pic(image, height: 220),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('${x['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700))),
              if ('${x['status']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: Badge2('${x['status']}' == 'new' ? 'New' : 'Used', const Color(0xFF0E7490))),
            ]),
            const SizedBox(height: 4),
            Text('${x['price']}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Look.priceOn(context))),
            line(Icons.storefront_outlined, x['sold'] == true ? 'Sold' : 'In stock', color: x['sold'] == true ? c.error : Look.priceOn(context)),
            if ('${x['place']}'.isNotEmpty) line(Icons.place_outlined, '${x['place']}'),
            if ('${x['category']}'.isNotEmpty) line(Icons.sell_outlined, '${x['category']}'),
          ]),
        ),
      ]),
    );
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

Color? _hex(dynamic v) {
  final s = '$v'.replaceAll('#', '');
  final n = s.length == 6 ? int.tryParse(s, radix: 16) : null;
  return n == null ? null : Color(0xFF000000 | n);
}

/// Short words on a coloured background, like on the website.
class ColorCard extends StatelessWidget {
  final Map c;
  final String text;
  const ColorCard(this.c, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 250),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(26),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [_hex(c['a']) ?? const Color(0xFF3B3F46), _hex(c['b']) ?? _hex(c['a']) ?? const Color(0xFF6B7078)]),
          image: '${c['image']}'.startsWith('http') ? DecorationImage(image: CachedNetworkImageProvider('${c['image']}'), fit: BoxFit.cover, onError: (_, __) {}) : null,
        ),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: text.length < 90 ? 25 : 20, height: 1.3, fontWeight: FontWeight.w700, color: _hex(c['ink']) ?? Colors.white)),
      );
}

class ColorDot extends StatelessWidget {
  final Map c;
  const ColorDot(this.c, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [_hex(c['a']) ?? const Color(0xFF3B3F46), _hex(c['b']) ?? _hex(c['a']) ?? const Color(0xFF6B7078)]),
          image: '${c['image']}'.startsWith('http') ? DecorationImage(image: ResizeImage(CachedNetworkImageProvider('${c['image']}'), width: 108), fit: BoxFit.cover, onError: (_, __) {}) : null,
        ),
      );
}

/// A poll to answer inside the feed. Tap again to take the vote back.
class PollBox extends StatefulWidget {
  final Json post;
  final VoidCallback onChanged;
  const PollBox(this.post, {super.key, required this.onChanged});
  @override
  State<PollBox> createState() => _PollBoxState();
}

class _PollBoxState extends State<PollBox> {
  bool _busy = false;
  Future<void> _vote(Map o) async {
    if (_busy) return;
    final l = (widget.post['poll'] as List).cast<Map>(), was = l.where((x) => x['mine'] == true).firstOrNull;
    void put(bool back) {
      final d = back ? -1 : 1;
      if (was != null) { was['mine'] = back; was['votes'] = (was['votes'] as int) - d; }
      if (!identical(was, o)) { o['mine'] = !back; o['votes'] = (o['votes'] as int) + d; }
      if (mounted) setState(() {});
    }
    _busy = true;
    put(false);
    try {
      await GkApi.post('/includes/ajax/posts/reaction.php', {'do': was == null ? 'add_vote' : identical(was, o) ? 'delete_vote' : 'change_vote', 'id': '${o['id']}', if (was != null && !identical(was, o)) 'checked_id': '${was['id']}'});
    } catch (e) {
      put(true);
      if (mounted) Native.say(context, e);
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, l = (widget.post['poll'] as List).cast<Map>(), all = l.fold<int>(0, (n, x) => n + (x['votes'] as int? ?? 0));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final o in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: c.surfaceContainerHighest.withValues(alpha: .5),
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: o['mine'] == true ? c.primary : c.outlineVariant)),
              child: InkWell(
                onTap: () => _vote(o),
                child: Stack(children: [
                  Positioned.fill(child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: all == 0 ? 0 : (o['votes'] as int? ?? 0) / all, child: ColoredBox(color: c.primary.withValues(alpha: .18)))),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Row(children: [
                    Icon(o['mine'] == true ? Icons.check_circle : Icons.circle_outlined, size: 20, color: o['mine'] == true ? c.primary : c.onSurfaceVariant),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${o['text']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${all == 0 ? 0 : ((o['votes'] as int? ?? 0) * 100 / all).round()}%'),
                  ])),
                ]),
              ),
            ),
          ),
        Text('$all vote${all == 1 ? '' : 's'}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
      ]),
    );
  }
}

class PhotoGrid extends StatelessWidget {
  final List<String> all;

  /// A picture that can be given a Superlike: hold it for 2 seconds. A shorter hold is [less], the faces to choose from.
  final VoidCallback? more, less;

  /// What else its small menu has once it is opened, for one picture.
  final List<PicAct> Function(String url)? acts;
  const PhotoGrid(this.all, {super.key, this.more, this.less, this.acts});
  @override
  Widget build(BuildContext context) {
    void view(int at) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList(all, at, more: more, acts: acts)));
    Widget tile(int i, double h) => Expanded(
          child: GestureDetector(
            onTap: () => view(i),
            child: Stack(fit: StackFit.passthrough, children: [
              HoldSuper(less: less, more: more, child: Pic(all[i], height: h, parts: 2)),
              if (i == 3 && all.length > 4)
                Positioned.fill(child: IgnorePointer(child: Container(color: Colors.black45, alignment: Alignment.center, child: Text('+${all.length - 4}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700))))),
            ]),
          ),
        );
    const gap = SizedBox(width: 2, height: 2);
    if (all.length == 1) return GestureDetector(onTap: () => view(0), child: HoldSuper(less: less, more: more, child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 520), child: Pic(all[0]))));
    if (all.length == 2) return Row(children: [tile(0, 240), gap, tile(1, 240)]);
    return Column(children: [
      Row(children: [tile(0, 200), gap, tile(1, 200)]),
      gap,
      Row(children: [tile(2, 160), if (all.length > 3) ...[gap, tile(3, 160)]]),
    ]);
  }
}

/// All photos of a post, scrolling down (not left and right). Tap one to zoom. Each has a small menu: Download, and Delete for its owner.
class PhotoList extends StatefulWidget {
  final List<String> urls;
  final int at;
  final VoidCallback? more;
  final List<PicAct> Function(String url)? acts;
  const PhotoList(this.urls, this.at, {super.key, this.more, this.acts});
  @override
  State<PhotoList> createState() => _PhotoListState();
}

class _PhotoListState extends State<PhotoList> {
  late final _all = [...widget.urls];
  late final _keys = [for (final _ in widget.urls) GlobalKey()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.at].currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx);
    });
  }

  void _gone(String url) {
    if (!mounted) return;
    final i = _all.indexOf(url);
    if (i < 0) return;
    if (_all.length == 1) { Navigator.of(context).pop(); return; }
    setState(() { _all.removeAt(i); _keys.removeAt(i); });
  }

  Widget _menu(String url, [VoidCallback? then]) => PicMenu(url, acts: widget.acts?.call(url) ?? const [], onGone: () { then?.call(); _gone(url); });

  void _zoom(String url) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (c) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, actions: [_menu(url, () { if (c.mounted) Navigator.of(c).pop(); }), const SizedBox(width: 8)]),
          body: SizedBox.expand(child: HoldSuper(more: widget.more, child: InteractiveViewer(maxScale: 5, child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain)))),
        ),
      ));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: SingleChildScrollView(
          child: Column(children: [
            for (final (i, url) in _all.indexed)
              Padding(
                key: _keys[i],
                padding: const EdgeInsets.only(bottom: 10),
                child: Stack(children: [
                  GestureDetector(
                    onTap: () => _zoom(url),
                    child: HoldSuper(more: widget.more, child: SizedBox(width: double.infinity, child: Pic(url, fit: BoxFit.fitWidth))),
                  ),
                  Positioned(top: 8, right: 8, child: _menu(url)),
                ]),
              ),
          ]),
        ),
      );
}

String _shareTitle(Json p) {
  final t = '${(p['product'] as Map?)?['name'] ?? (p['card'] as Map?)?['title'] ?? p['text'] ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > 90 ? '${t.characters.take(88)}…' : t;
}

/// Shares a post: on my timeline, as a link, or to a page, group or event (the website's own form).
Future<void> sharePost(BuildContext context, Json p, VoidCallback changed) async {
  final open = p['privacy'] == 'public' || '${p['group']}'.isNotEmpty;
  final pick = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (ctx) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
    if (open) ListTile(leading: const Icon(Icons.reply, textDirection: TextDirection.rtl), title: const Text('Share on my timeline'), onTap: () => Navigator.pop(ctx, 'time')),
    if (open) ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('To a page, group or event'), onTap: () => Navigator.pop(ctx, 'to')),
    // other apps only show what everyone may see
    if (open) ...[
      const Divider(),
      const Padding(padding: EdgeInsets.fromLTRB(18, 4, 18, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Share to other apps', style: TextStyle(fontWeight: FontWeight.w800)))),
      ShareTiles('${p['url']}', title: _shareTitle(p), done: () => Navigator.pop(ctx)),
      const SizedBox(height: 12),
    ] else
      ListTile(leading: const Icon(Icons.link), title: const Text('Copy link'), subtitle: const Text('Only those who can see this post can open it'), onTap: () => Navigator.pop(ctx, 'link')),
  ]))));
  if (!context.mounted || pick == null) return;
  if (pick == 'link') { await Clipboard.setData(ClipboardData(text: '${p['url']}')); if (context.mounted) Native.say(context, 'Link copied'); return; }
  if (pick == 'to') { final ok = await Native.push(FormPage(modal: 'posts/share.php?do=create&post_id=${p['id']}', title: 'Share')); if (ok == true) { p['shares'] = (p['shares'] as int? ?? 0) + 1; changed(); } return; }
  final t = await askText(context, 'Say something (optional)', button: 'Share');
  if (t == null) return;
  try {
    await GkApi.post('/includes/ajax/posts/share.php?do=publish&post_id=${p['id']}', {'share_to': 'timeline', 'message': t});
    p['shares'] = (p['shares'] as int? ?? 0) + 1;
    if (context.mounted) { Native.say(context, 'Shared on your timeline'); changed(); }
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}
