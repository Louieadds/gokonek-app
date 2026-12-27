import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../store_rules.dart';
import 'account.dart';
import 'api.dart';
import 'extras.dart';
import 'form.dart';
import 'join.dart';
import 'keep.dart';
import 'look.dart';
import 'save.dart';
import 'share_out.dart';
import 'video.dart';
import 'widgets.dart';

/// Any page of gokonek.com, drawn by the app: listings, settings, wallet, blogs, forums, dashboards...
/// The last copy is kept on the phone, so a page opened before shows at once and is then refreshed.
class SitePage extends StatefulWidget {
  final String path, title;
  const SitePage(this.path, {super.key, this.title = ''});
  @override
  State<SitePage> createState() => _SitePageState();
}

class _SitePageState extends State<SitePage> {
  Json? _page;
  bool _busy = false, _answer = false;
  String? _error;
  // a part of the page opened in place (a tab of Creator Studio, a kind of ticket)
  late String _at = widget.path;
  String get _url => '${AppConfig.site}$_at';
  // what someone typed or a private answer is never kept: only pages without a question in the address
  // and never a form for something new: its keys are good once
  bool get _keep => !widget.path.contains('?') && !RegExp(r'/(post|create|edit|offer|post-request|new)(/|$)').hasMatch(widget.path);

  @override
  void initState() {
    super.initState();
    if (RegExp(r'^/(wallet|settings/storage)').hasMatch(widget.path)) Native.money.addListener(_load);
    _start();
  }

  @override
  void dispose() {
    Native.money.removeListener(_load);
    super.dispose();
  }

  Future<void> _start() async {
    if (_keep) {
      final j = await Saved.read('p_${widget.path}');
      if (mounted && _page == null && j != null) setState(() => _page = j);
    }
    await _load();
  }

  Future<void> _load() async {
    if (_busy || !mounted) return;
    setState(() { _busy = true; _error = null; });
    try {
      final j = await GkApi.page(path: _at);
      if (!mounted) return;
      if (j['web'] == true) { _leave(() => Native.openWeb(_url)); return; }
      if (j['go'] is String) { final to = '${j['go']}'; _leave(() => to == _url ? Native.openWeb(to) : Native.open(to)); return; }
      if (j['blocks'] is List) {
        setState(() { _page = j; _answer = false; });
        if (_keep && _at == widget.path) Saved.page('p_${widget.path}', j);
      } else {
        setState(() => _error = '${j['error'] ?? 'This page is not available.'}');
        if (j['ok'] == false && '${j['error']}' == 'This page is not available.' && widget.path.contains('/listing/')) Kept.gone(widget.path);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Tap to try again');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _leave(VoidCallback next) {
    Navigator.of(context).pop();
    next();
  }

  @override
  Widget build(BuildContext context) {
    final head = settingsHead(_at), blocks = tidyAccount(_at, '${_page?['title'] ?? ''}', _page?['blocks'] as List? ?? []);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(
        title: Text(head?.title ?? '${_page?['title'] ?? widget.title}'.split(' › ').last, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [if (_page != null && canShare(_url)) IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => shareLink(context, _url, title: '${_page?['title'] ?? widget.title}'.split(' › ').last)), IconButton(tooltip: 'Open on the website', icon: const Icon(Icons.open_in_new), onPressed: () => Native.openWeb(_url))],
        bottom: _busy && _page != null ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      ),
      body: _page == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                key: ValueKey(_answer),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 40),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (head != null && !blocks.any((b) => b is Map && b['t'] == 'plan')) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [SoftIcon(head.icon, head.color), const SizedBox(width: 12), Expanded(child: Text(head.sub, style: TextStyle(fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant)))])),
                  ...Blocks(blocks, reload: _load, web: () => Native.openWeb(_url), onPage: (j) => setState(() { if (j['at'] is String) _at = '${j['at']}'; _page = j; _answer = !_answer; })).build(context),
                ],
              ),
            ),
    );
  }
}

/// Pages anyone may open: a blog, a listing, a page, a group... not somebody's own dashboard or form.
bool canShare(String url) {
  final p = Uri.tryParse(url)?.path ?? '';
  return RegExp(r'^/(blogs|goproperty|goauto|gobusiness|agarwoodhub|agarwood-hub|goservices|goevents|gostay|hotels|pages|groups|courses|jobs|market|forums)/.+').hasMatch(p) && !RegExp(r'/(dashboard|my[a-z-]*|mine|new|add|create|edit[a-z_]*|post|sell|import|settings|messages|saved|admin)(/|$)').hasMatch(p);
}

/// Draws the blocks of a page.
class Blocks {
  final List l;
  final VoidCallback reload, web;
  final ValueChanged<Json> onPage;
  final bool inside; // inside a card
  Blocks(this.l, {required this.reload, required this.web, required this.onPage, this.inside = false});

  static final _price = RegExp(r'^(From |Starting at )?₱\s?\d');

  static Json _m(dynamic x) => Map<String, dynamic>.from(x as Map);

  Future<void> _copy(BuildContext c, String t) async { await Clipboard.setData(ClipboardData(text: t)); if (c.mounted) Native.say(c, 'Copied'); }

  Future<void> _tap(BuildContext c, Json b) async {
    if (b['web'] == true) return web();
    if (b['form'] is Map) { final ok = await Native.push(FormPage(form: _m(b['form']), title: '${b['v']}')); if (ok == true) reload(); return; }
    if (b['modal'] is String) { final ok = await Native.push(FormPage(modal: '${b['modal']}', title: '${b['v']}')); if (ok == true) reload(); return; }
    if (b['copy'] is String) return '${b['copy']}'.startsWith('http') ? shareLink(c, '${b['copy']}') : _copy(c, '${b['copy']}');
    if (b['post'] is String) {
      String? word;
      if (b['pass'] is String) {
        word = await _password(c, '${b['ask']}', '${b['v']}');
        if (word == null) return;
      } else if (b['ask'] is String && !await sure(c, '${b['ask']}', '${b['v']}')) {
        return;
      }
      try {
        final d = b['body'] is Map ? _m(b['body']) : const <String, dynamic>{};
        if (d['do'] == 'group-join') {
          if (await joinGroup(c, int.tryParse('${d['id']}') ?? 0) != null) reload();
          return;
        }
        final a = await GkApi.submit({'kind': b['kind'] ?? ('${b['post']}'.contains('/includes/ajax/') ? 'site' : 'api'), 'url': b['post']}, {for (final e in d.entries) e.key: ['${e.value}'], if (word != null) '${b['pass']}': [word]}, {});
        if (c.mounted) Native.say(c, a['saved'] == true ? 'Saved' : a['saved'] == false ? 'Removed from Saved' : 'Done');
        if (b['to'] is String) { Native.nav.currentState?.popUntil((r) => r.isFirst); Native.open('${b['to']}'); return; }
        reload();
      } catch (e) {
        if (c.mounted) Native.say(c, e);
      }
      return;
    }
    if ('${b['url'] ?? ''}'.isNotEmpty) Native.open('${b['url']}');
  }

  /// Something that cannot be undone and that the site asks the password for.
  static Future<String?> _password(BuildContext c, String title, String yes) {
    final t = TextEditingController();
    var hide = true;
    return showDialog<String>(context: c, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('This cannot be undone. Your profile, posts, photos, messages and wallet go with it.'),
        const SizedBox(height: 14),
        TextField(controller: t, obscureText: hide, autocorrect: false, enableSuggestions: false, decoration: InputDecoration(labelText: 'Your password', border: const OutlineInputBorder(), suffixIcon: IconButton(tooltip: hide ? 'Show password' : 'Hide password', icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => set(() => hide = !hide)))),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Theme.of(d).colorScheme.error, foregroundColor: Theme.of(d).colorScheme.onError), onPressed: () { if (t.text.isNotEmpty) Navigator.pop(d, t.text); }, child: Text(yes)),
      ],
    )));
  }

  List<Widget> build(BuildContext context) {
    final out = <Widget>[], l = StoreRules.clean(this.l);
    for (var i = 0; i < l.length; i++) {
      if (l[i] is! Map) continue;
      final b = _m(l[i]);
      if (b['t'] == 'btn') {
        // buttons that follow each other share a line
        final g = <Json>[b];
        while (i + 1 < l.length && l[i + 1] is Map && (l[i + 1] as Map)['t'] == 'btn') { g.add(_m(l[++i])); }
        out.add(_buttons(context, g));
        continue;
      }
      final w = _one(context, b);
      if (w != null) out.add(w);
    }
    return out;
  }

  Widget _gap(Widget w, [double bottom = 12]) => Padding(padding: EdgeInsets.only(bottom: bottom), child: w);

  Widget _buttons(BuildContext context, List<Json> g) {
    if (g.length == 1 && g.first['red'] == true) {
      final c = Theme.of(context).colorScheme;
      return Padding(padding: const EdgeInsets.only(top: 8, bottom: 12), child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: c.error, side: BorderSide(color: c.error.withValues(alpha: .5)), padding: const EdgeInsets.symmetric(vertical: 13)), onPressed: () => _tap(context, g.first), child: Text('${g.first['v']}')));
    }
    if (g.length > 5) {
      return _gap(SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [for (final b in g) Padding(padding: const EdgeInsets.only(right: 8), child: ActionChip(label: Text('${b['v']}'), onPressed: () => _tap(context, b)))])));
    }
    if (inside && g.length > 1 && g.first['main'] == true && !g.any((b) => b['link'] == true || '${b['v']}'.length > 20)) {
      const pad = EdgeInsets.symmetric(vertical: 13, horizontal: 8);
      Widget text(Json b) => Text('${b['v']}', maxLines: 1, overflow: TextOverflow.ellipsis);
      final more = g.skip(1).toList();
      return _gap(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton(style: FilledButton.styleFrom(padding: pad), onPressed: () => _tap(context, g.first), child: text(g.first)),
        for (var i = 0; i < more.length; i += 2)
          Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [
            for (final (n, b) in more.skip(i).take(2).indexed) ...[
              if (n > 0) const SizedBox(width: 8),
              Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(padding: pad), onPressed: () => _tap(context, b), child: text(b))),
            ],
          ])),
      ]));
    }
    return _gap(Wrap(spacing: 8, runSpacing: 6, children: [
      for (final b in g)
        b['main'] == true
            ? FilledButton(onPressed: () => _tap(context, b), child: Text('${b['v']}'))
            : b['link'] == true
                ? TextButton(onPressed: () => _tap(context, b), child: Text('${b['v']}'))
                : OutlinedButton(onPressed: () => _tap(context, b), child: Text('${b['v']}')),
    ]));
  }

  Widget? _one(BuildContext context, Json b) {
    final c = Theme.of(context).colorScheme, v = b['v'], url = '${b['url'] ?? ''}';
    Widget link(Widget w) => url.isEmpty ? w : InkWell(onTap: () => Native.open(url), child: w);
    List<Widget> kids(dynamic x) => Blocks(x as List, reload: reload, web: web, onPage: onPage, inside: true).build(context);
    switch (b['t']) {
      case 'h':
        final n = b['l'] as int? ?? 2;
        return link(Padding(padding: EdgeInsets.only(top: inside ? 0 : 6, bottom: 8), child: Text('$v', style: TextStyle(fontSize: n == 1 ? 22 : n == 2 ? 18 : 16, fontWeight: FontWeight.w800, height: 1.25, color: n == 1 && _price.hasMatch('$v') ? Look.priceOn(context) : null))));
      case 'p':
        return link(_gap(url.isEmpty ? SelectableText('$v', style: TextStyle(fontSize: b['soft'] == true ? 13.5 : 15, height: 1.45, color: b['soft'] == true ? c.onSurfaceVariant : null)) : Text('$v', style: TextStyle(fontSize: 15, height: 1.45, color: c.primary, fontWeight: FontWeight.w600)), 10));
      case 'tags':
        return _gap(Wrap(spacing: 6, runSpacing: 6, children: [for (final t in v as List) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: c.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)), child: Text('$t', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.onSurface)))]));
      case 'photos':
        return _gap(_Photos([for (final x in v as List) '$x']));
      case 'cover': // a slim picture on top of a profile
        final h = (b['h'] as num? ?? 130).toDouble().clamp(80, 260).toDouble();
        return '$v'.startsWith('http') ? _gap(GestureDetector(onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList(['$v'], 0))), child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(height: h, width: double.infinity, child: Pic('$v', height: h))))) : null;
      case 'video':
        return _gap(ClipRRect(borderRadius: BorderRadius.circular(14), child: VideoThumb({'thumb': b['thumb']}, onTap: () => openVideo(context, '$v'))));
      case 'kv':
        return _gap(_box(c, Column(children: [
          for (final r in (v as List).whereType<List>())
            Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 2, child: Text('${r[0]}', style: TextStyle(color: c.onSurfaceVariant))), const SizedBox(width: 12), Expanded(flex: 3, child: Text('${r[1]}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)))])),
        ])));
      case 'ul':
        return _gap(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final x in (v as List).whereType<Map>())
            InkWell(onTap: '${x['url']}'.isEmpty ? null : () => Native.open('${x['url']}'), child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text('${x['v']}', style: TextStyle(fontSize: 15, height: 1.4, color: '${x['url']}'.isEmpty ? null : c.primary)))]))),
        ]));
      case 'links':
        final x = (v as List).whereType<Map>().toList();
        if (x.length <= 8 && !x.every((e) => '${e['url']}'.contains('/settings/')) && x.every((e) => '${e['v']}'.length < 28)) return _buttons(context, [for (final e in x) {'v': e['v'], 'url': e['url']}]);
        return _gap(_card(c, Column(children: [for (final e in x) ListTile(title: Text('${e['v']}'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.open('${e['url']}'))])));
      case 'cal':
        final days = (v as List).whereType<Map>().toList();
        return _gap(_box(c, Column(children: [
          Row(children: [for (final d in const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) Expanded(child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)))]),
          for (var i = 0; i < days.length; i += 7) Row(children: [for (final d in days.skip(i).take(7)) Expanded(child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final u = Uri.parse('${d['url']}');
              try { final j = await GkApi.page(path: '${u.path}?${u.query}'); if (j['blocks'] is List) { onPage(j); } } catch (e) { if (context.mounted) Native.say(context, e); }
            },
            child: Container(
              height: 48, margin: const EdgeInsets.all(2), alignment: Alignment.center,
              decoration: BoxDecoration(color: d['on'] == true ? c.primary : d['off'] == true ? c.surfaceContainerHighest : null, borderRadius: BorderRadius.circular(10), border: d['today'] == true ? Border.all(color: c.primary, width: 1.5) : null),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${d['n']}', style: TextStyle(fontWeight: FontWeight.w600, decoration: d['off'] == true ? TextDecoration.lineThrough : null, color: d['on'] == true ? c.onPrimary : d['out'] == true ? c.outline : null)),
                Text((d['c'] as int? ?? 0) > 0 ? '● ${d['c']}' : '', style: TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w700, color: d['on'] == true ? c.onPrimary : d['bad'] == true ? c.error : Look.on(context, const Color(0xFFC2410C)))),
              ]),
            ),
          ))]),
        ])));
      case 'table':
        return _table(context, (v as List).whereType<Map>().toList(), c);
      case 'list':
        return _list(context, [for (final x in v as List) if (x is Map) _m(x)], c);
      case 'more':
        return _gap(_card(c, ExpansionTile(shape: const Border(), title: Text('${b['title']}', style: const TextStyle(fontWeight: FontWeight.w700)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8), expandedCrossAxisAlignment: CrossAxisAlignment.stretch, children: kids(v))));
      case 'note':
        return _gap(Container(padding: const EdgeInsets.fromLTRB(14, 12, 14, 4), decoration: BoxDecoration(color: c.tertiaryContainer.withValues(alpha: .45), borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids(v))));
      case 'card':
        final k = kids(v);
        return k.isEmpty ? null : _gap(_box(c, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: k)));
      case 'form':
        final f = SiteForm(_m(v), key: ValueKey('${(v as Map)['url']}${identityHashCode(v)}'), onPage: onPage, onDone: reload);
        return _gap(inside ? f : _box(c, f));
    }
    final own = accountBlock(context, b, tap: _tap, onPage: onPage, web: web, inside: inside);
    return own == null ? null : _gap(own);
  }

  Widget _card(ColorScheme c, Widget w) => Material(color: c.surface, borderRadius: BorderRadius.circular(14), clipBehavior: Clip.antiAlias, child: w);
  Widget _box(ColorScheme c, Widget w) => inside ? w : _card(c, Padding(padding: const EdgeInsets.all(14), child: w));

  Widget _table(BuildContext context, List<Map> rows, ColorScheme c) {
    final head = rows.isNotEmpty && rows.first['head'] == true ? [for (final x in rows.first['c'] as List) '$x'] : <String>[];
    final body = head.isEmpty ? rows : rows.skip(1).toList();
    // a table is too wide for a phone: every row becomes a small card with its own labels
    return _gap(_card(c, Column(children: [
      for (final r in body)
        InkWell(
          onTap: '${r['url'] ?? ''}'.isEmpty ? null : () => Native.open('${r['url']}'),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.outlineVariant, width: .5))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, x) in (r['c'] as List).indexed)
                if ('$x'.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 1.5), child: Text.rich(TextSpan(children: [if (i < head.length && head[i].isNotEmpty) TextSpan(text: '${head[i]}: ', style: TextStyle(color: c.onSurfaceVariant, fontSize: 13)), TextSpan(text: '$x', style: TextStyle(fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500))]))),
            ]),
          ),
        ),
    ])));
  }

  Widget _list(BuildContext context, List<Json> x, ColorScheme c) {
    Widget? action(Json e) => e['btn'] is Map ? FilledButton.tonal(onPressed: () => _tap(context, _m(e['btn'])), child: Text('${(e['btn'] as Map)['v']}')) : null;
    final pictures = x.where((e) => '${e['image']}'.isNotEmpty).length;
    if (pictures * 2 < x.length || x.length == 1) {
      return _gap(_card(c, Column(children: [
        for (final e in x)
          ListTile(
            leading: '${e['image']}'.isEmpty ? null : ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 56, height: 56, child: Pic('${e['image']}', height: 56, parts: 4))),
            title: Text('${e['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: '${e['sub']}'.isEmpty ? null : Text('${e['sub']}', maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: action(e) ?? const Icon(Icons.chevron_right),
            onTap: () => Native.open('${e['url']}'),
          ),
      ])));
    }
    return _gap(LayoutBuilder(builder: (_, s) {
      final w = (s.maxWidth - 8) / 2;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in x)
          SizedBox(
            width: w,
            child: Material(
              color: inside ? c.surfaceContainerHighest.withValues(alpha: .35) : c.surface,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Native.open('${e['url']}'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Stack(children: [
                    Pic('${e['image']}', height: 118, parts: 2),
                    if ('${e['badge']}'.isNotEmpty) Positioned(left: 6, top: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: AppConfig.brand, borderRadius: BorderRadius.circular(20)), child: Text('${e['badge']}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)))),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('${e['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.25)),
                      if ('${e['sub']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${e['sub']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.3, color: c.onSurfaceVariant))),
                      if (e['btn'] is Map) Padding(padding: const EdgeInsets.only(top: 6), child: action(e)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
      ]);
    }));
  }
}

/// The pictures of a listing: one big, swipe for the next, tap to see all of them.
class _Photos extends StatefulWidget {
  final List<String> all;
  const _Photos(this.all);
  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  int _at = 0;
  final _pages = PageController();

  @override
  void dispose() { _pages.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 260,
          child: Stack(children: [
            PageView.builder(
              controller: _pages,
              itemCount: widget.all.length,
              onPageChanged: (i) => setState(() => _at = i),
              itemBuilder: (_, i) => GestureDetector(onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => PhotoList(widget.all, i))), child: HoldSave(widget.all[i], child: Pic(widget.all[i], height: 260))),
            ),
            if (widget.all.length > 1) Positioned(right: 10, bottom: 10, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)), child: Text('${_at + 1} / ${widget.all.length}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)))),
          ]),
        ),
      ),
      if (widget.all.length > 1)
        Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(height: 58, child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: widget.all.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => _pages.animateToPage(i, duration: const Duration(milliseconds: 220), curve: Curves.easeOut),
            child: Container(
              width: 74,
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(width: 2, color: i == _at ? Theme.of(context).colorScheme.primary : Colors.transparent)),
              child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Pic(widget.all[i], height: 58, parts: 4)),
            ),
          ),
        ))),
    ]);
}
