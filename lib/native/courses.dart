import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'chat.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'place.dart';
import 'post.dart';
import 'widgets.dart';

const _navy = Color(0xFF1E3A8A), _green = Color(0xFF15803D), _grey = Color(0xFF64748B);
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Json _map(dynamic m) => m is Map ? Map<String, dynamic>.from(m) : {};
List<List> _opts(dynamic l) => [for (final x in (l as List? ?? [])) if (x is List) x];
int _n(dynamic v) => v is num ? v.toInt() : 0;

/// Reads a Courses page; a refusal comes with the website's own words.
Future<Json> _get(String t, [Map<String, String> q = const {}]) async {
  final j = await GkApi.get('courses', {'t': t, ...q});
  if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}');
  return j;
}

/// Sends a change to the website's own Courses page. The site then answers with a page to open, a message, or {ok: false}.
Future<Json> _send(String act, Map<String, String> body) async {
  final j = await GkApi.post('/includes/ajax/posts/course.php?do=$act', body);
  if (j['ok'] == false) throw GkError('${j['message'] ?? 'This could not be done. Please try again.'}');
  if ('${j['go'] ?? ''}'.contains('/packages')) throw const GkError('Your account cannot post courses yet.');
  return j;
}

const _stepColors = {'new': Color(0xFF1D4ED8), 'confirmed': _green, 'declined': _grey};

class _Tag extends StatelessWidget {
  final String t;
  final Color color;
  final bool full;
  const _Tag(this.t, this.color, {this.full = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: full ? color : Look.on(context, color).withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w700, color: full ? Colors.white : Look.on(context, color))),
      );
}

Widget _box(BuildContext c, List<Widget> l, {EdgeInsets pad = const EdgeInsets.all(16)}) => Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l))));
Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)));
Widget _info(BuildContext c, IconData i, String t, {VoidCallback? onTap, int lines = 1}) => InkWell(onTap: onTap, child: Padding(padding: EdgeInsets.symmetric(vertical: onTap == null ? 3 : 8), child: Row(children: [Icon(i, size: 17, color: Theme.of(c).colorScheme.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text(t, maxLines: lines, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: onTap == null ? Theme.of(c).colorScheme.onSurfaceVariant : Theme.of(c).colorScheme.primary)))])));
Widget _busyRing(double s) => SizedBox(width: s, height: s, child: const CircularProgressIndicator(strokeWidth: 2.4));
Widget _step(Json a) => _Tag('${a['label']}', _stepColors['${a['status']}'] ?? _navy, full: true);

/// What the member sees of their own enrollment.
class _MyStep extends StatelessWidget {
  final Json a;
  const _MyStep(this.a);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Flexible(child: _step(a)), const SizedBox(width: 8), Text(ago(a['ago']), style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant))]),
        if ('${a['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: SelectableText('${a['note']}', style: const TextStyle(fontSize: 14, height: 1.4))),
      ]);
}

class _CourseCard extends StatelessWidget {
  final Json x;
  final VoidCallback changed;
  final bool manage, enrolled;
  const _CourseCard(this.x, this.changed, {super.key, this.manage = false, this.enrolled = false});

  String get _foot {
    final left = x['left'], days = x['days'];
    if (left is int) return '$left slot${left == 1 ? '' : 's'} left';
    if (days is int && days >= 0 && days <= 14) return days == 0 ? 'Last day to enroll' : '$days day${days == 1 ? '' : 's'} left to enroll';
    return 'Posted ${ago(x['ago'])}';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, state = '${x['state']}', app = x['app'] is Map ? _map(x['app']) : null, img = '${x['image']}';
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      clipBehavior: Clip.antiAlias,
      decoration: Look.card(context),
      child: Material(type: MaterialType.transparency, child: InkWell(onTap: () => Native.push(CoursePage(x['id'] as int)).then((_) => changed()), child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 96, height: 78, clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: Look.on(context, _navy).withValues(alpha: .1)),
              child: img.startsWith('http') ? Pic(img, height: 78, parts: 3) : Icon(Icons.school_outlined, size: 34, color: Look.on(context, _navy)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${x['by']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text('${x['fee']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
            ])),
          ]),
          const SizedBox(height: 7),
          _info(context, Icons.event_outlined, ['${x['date']}', '${x['schedule']}'].where((t) => t.isNotEmpty).join(' · '), lines: 2),
          if ('${x['place']}'.isNotEmpty) _info(context, Icons.place_outlined, '${x['place']}'),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (state.isNotEmpty) _Tag(state, _grey, full: true),
            if (x['sample'] == true) const _Tag('Sample', Color(0xFFB45309)),
            if (x['certificate'] == true) const _Tag('With certificate', _green),
            for (final k in const ['mode', 'level']) if ('${x[k]}'.isNotEmpty) _Tag('${x[k]}', _navy),
          ]),
          if (app != null) ...[
            const Divider(height: 22),
            if (enrolled) _MyStep(app) else Row(children: [Flexible(child: _step(app)), const SizedBox(width: 8), const Text('Your enrollment', style: TextStyle(fontSize: 12.5))]),
          ],
          if (manage) ...[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
              onPressed: _n(x['people']) == 0 ? null : () => Native.push(EnrolleesPage(x['id'] as int)).then((_) => changed()),
              icon: const Icon(Icons.groups_outlined, size: 20),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(_n(x['people']) == 0 ? 'No enrollees yet' : '${count(_n(x['people']))} enrollee${_n(x['people']) == 1 ? '' : 's'}${_n(x['fresh']) > 0 ? ' · ${_n(x['fresh'])} new' : ''}')),
            )),
          ] else if (!enrolled) Padding(padding: const EdgeInsets.only(top: 9), child: Text(_foot, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
        ]),
      ))),
    );
  }
}

/// Courses: discover, my enrollments and my courses.
class CoursesPage extends StatefulWidget {
  final int at;
  final Map<String, String> filters;
  const CoursesPage({super.key, this.at = 0, this.filters = const {}});
  @override
  State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  static const _quick = [('', 'All'), ('online', 'Online'), ('free', 'Free'), ('soon', 'Starting soon'), ('certificate', 'With certificate'), ('beginner', 'For beginners'), ('nearby', 'Nearby')];
  late final _q = TextEditingController(text: widget.filters['query']);
  late int _tab = widget.at;
  late final Map<String, String> _f = {...widget.filters}..remove('query');
  Json _top = {};
  bool _can = true;
  late Paged _data = _make();

  String get _words => _q.text.trim();
  bool get _find => _f.isNotEmpty || _words.isNotEmpty;
  Paged _make() => Paged('courses',
      query: switch (_tab) { 1 => {'t': 'list', 'view': 'enrolled'}, 2 => {'t': 'list', 'view': 'manage'}, _ => {'t': 'list', ..._f, if (_words.isNotEmpty) 'query': _words} },
      saveAs: _tab == 0 && _find ? null : 'courses_$_tab',
      onFirst: (j) { if (j['can_post'] is bool) _can = j['can_post'] as bool; if (_tab == 0) _top = {..._top, ...j}; })
    ..start();

  void _again() {
    final old = _data;
    setState(() => _data = _make());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _put(String k, String v) { v.isEmpty || _f[k] == v ? _f.remove(k) : _f[k] = v; _again(); }
  void _clear() { _f.clear(); _q.clear(); _again(); }

  @override
  void dispose() { _data.dispose(); _q.dispose(); super.dispose(); }

  Future<void> _here() async {
    final p = await whereAmI();
    if (!mounted) return;
    if (p == null) return Native.say(context, 'Allow location for GoKonek in your phone settings, then try again.');
    try { await GkApi.post('/includes/ajax/users/location.php', {'latitude': '${p.$1}', 'longitude': '${p.$2}'}); if (mounted) _again(); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _filter() async {
    final v = {..._f}, place = TextEditingController(text: _f['place']), fee = TextEditingController(text: _f['fee']), o = _map(_top['opts']);
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget pick(String title, String k, List<List> l, [String any = 'Any']) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(spacing: 8, children: [for (final x in [['', any], ...l]) ChoiceChip(label: Text('${x[1]}'), selected: (v[k] ?? '') == '${x[0]}', onSelected: (_) => set(() => '${x[0]}'.isEmpty ? v.remove(k) : v[k] = '${x[0]}'))]),
          ]);
      return SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filter courses', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          TextField(controller: place, maxLength: 80, decoration: const InputDecoration(labelText: 'City or province', counterText: '', prefixIcon: Icon(Icons.place_outlined))),
          const SizedBox(height: 12),
          TextField(controller: fee, keyboardType: TextInputType.number, maxLength: 7, decoration: const InputDecoration(labelText: 'Highest fee', counterText: '', hintText: '5000', prefixIcon: Icon(Icons.payments_outlined))),
          pick('How it is held', 'mode', _opts(o['mode'])),
          pick('Level', 'level', _opts(o['level'])),
          pick('Sort by', 'sort', const [['soon', 'Starting soon'], ['price-low', 'Lowest fee'], ['price-high', 'Highest fee']], 'Latest'),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: OutlinedButton(onPressed: () => set(() { v.removeWhere((k, _) => k != 'tab' && k != 'category_id'); place.clear(); fee.clear(); }), child: const Text('Clear'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Show courses')))]),
        ])),
      ));
    }));
    if (ok != true || !mounted) return;
    final p = place.text.trim(), s = fee.text.replaceAll(RegExp(r'\D'), '');
    p.isEmpty ? v.remove('place') : v['place'] = p;
    s.isEmpty || int.parse(s) == 0 ? v.remove('fee') : v['fee'] = s;
    _f..clear()..addAll(v);
    _again();
  }

  Future<void> _new() async { await Native.push(const CourseFormPage()); if (mounted) _data.refresh(); }

  Widget _hero(BuildContext context) {
    final art = '${_top['art'] ?? ''}', on = _f.keys.where((k) => k != 'tab' && k != 'category_id').length;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B4A94), Color(0xFF0A78CF), Color(0xFF1B8FE0)])),
      child: Column(children: [
        Row(children: [
          const Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Learn a skill or teach a class', style: TextStyle(color: Colors.white, fontSize: 23, height: 1.15, fontWeight: FontWeight.w800)), SizedBox(height: 6), Text('Classes near you and online.', style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4))])),
          if (art.startsWith('http')) Expanded(flex: 4, child: Pic(art, height: 116, parts: 2, fit: BoxFit.contain, clear: true)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: TextField(controller: _q, textInputAction: TextInputAction.search, onSubmitted: (_) => _again(), style: const TextStyle(color: Look.ink), decoration: InputDecoration(isDense: true, filled: true, fillColor: Colors.white, hintText: 'Course, teacher or place', hintStyle: const TextStyle(color: Color(0xFF5A6684)), prefixIcon: const Icon(Icons.search, color: Color(0xFF5A6684)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
          const SizedBox(width: 8),
          Badge(isLabelVisible: on > 0, label: Text('$on'), child: IconButton.filled(tooltip: 'Filters', style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _navy, minimumSize: const Size(48, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: _filter, icon: const Icon(Icons.tune))),
        ]),
      ]),
    );
  }

  Widget _none() => switch (_tab) {
        1 => Nothing(icon: Icons.school_outlined, title: 'You have not enrolled in a course yet', button: 'See the latest courses', onTap: () { _tab = 0; _again(); }),
        2 => Nothing(icon: Icons.menu_book_outlined, title: 'You have no course yet', text: 'Post one and receive enrollments here.', button: _can ? 'Post a course' : null, onTap: _new),
        _ when _data.first['no_place'] == true => Nothing(icon: Icons.near_me_outlined, title: 'Turn on your location to see courses near you', text: 'Your exact location is never shown to other members.', button: 'Use my location', onTap: _here),
        _ when _find => Nothing(icon: Icons.search_off, title: 'No courses here yet', text: 'Try another word or fewer filters.', button: 'See all courses', onTap: _clear),
        _ => const Nothing(icon: Icons.school_outlined, title: 'No courses yet', text: 'Be the first to post one.'),
      };

  List<Widget> _head(BuildContext context) {
    if (_tab != 0) return [const SizedBox(height: 10)];
    final cats = _maps(_top['cats']), cat = _f['category_id'] ?? '', total = _n(_data.first['total']);
    return [
      _hero(context),
      Pills([for (final (k, t) in _quick) (t, (_f['tab'] ?? '') == k, () => _put('tab', k))]),
      if (cats.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 2), child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, alignment: Alignment.centerLeft),
        onPressed: () async { final v = await chooseOne(context, 'Category', [['', 'All categories'], for (final x in cats) ['${x['id']}', '${x['name']}${_n(x['count']) > 0 ? ' (${x['count']})' : ''}']], cat); if (v != null && v != cat) _put('category_id', v); },
        icon: const Icon(Icons.grid_view, size: 18),
        label: Text(cat.isEmpty ? 'All categories' : '${cats.where((x) => '${x['id']}' == cat).firstOrNull?['name'] ?? 'Category'}', maxLines: 1, overflow: TextOverflow.ellipsis),
      ))),
      headline('${_find ? 'Results' : 'Latest courses'}${_data.loaded && total > 0 ? ' ($total)' : ''}', all: _find ? 'Clear' : null, onAll: _clear),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Courses')),
        floatingActionButton: _tab == 1 ? null : FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: const Text('Post a course')),
        body: Column(children: [
          TopTabs(const [('Discover', 0), ('Enrolled', 0), ('My courses', 0)], _tab, (i) { if (i == _tab) return; _tab = i; _again(); }),
          Expanded(child: PagedList(
            _data,
            key: ObjectKey(_data),
            empty: '',
            header: ListenableBuilder(listenable: _data, builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._head(context),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) _none(),
            ])),
            item: (_, x, __) => _CourseCard(x, () { if (mounted && _tab != 0) _data.refresh(); }, key: ValueKey('c${x['id']}'), manage: _tab == 2, enrolled: _tab == 1),
          )),
        ]),
      );
}

/// Loads one page and shows it, or says why not with one tap to try again.
mixin _Load<T extends StatefulWidget> on State<T> {
  Json? j;
  String? error;
  Future<Json> read();
  void got() {}
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    if (error != null) setState(() => error = null);
    try { final x = await read(); if (mounted) setState(() { j = x; got(); }); } catch (e) { if (mounted) setState(() => error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }
  Widget wait() => Center(child: error == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: load, child: Text(error!, textAlign: TextAlign.center))));
}

/// One course: what it is, what it costs, and the button to enroll or to see who enrolled.
class CoursePage extends StatefulWidget {
  final int id;
  const CoursePage(this.id, {super.key});
  @override
  State<CoursePage> createState() => _CoursePageState();
}

class _CoursePageState extends State<CoursePage> with _Load {
  bool _busy = false;
  @override
  Future<Json> read() => _get('course', {'id': '${widget.id}'});
  Json get _x => _map(j?['course']);

  Future<void> _do(String a, [String? said]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await GkApi.postAction(a, widget.id); await load(); if (mounted && said != null) Native.say(context, said); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _menu(String v) async {
    final x = _x;
    switch (v) {
      case 'edit': await Native.push(CourseFormPage(id: widget.id)); if (mounted) load();
      case 'close': if (await sure(context, 'Close this course?', 'Close', text: 'It leaves the Courses page and nobody can enroll. You can open it again.')) _do('closed_post', 'The course is closed.');
      case 'open': _do('unclosed_post', 'The course is open again.');
      case 'web': Native.openWeb('${x['url']}');
      case 'report': Native.push(FormPage(modal: 'data/report.php?do=create&handle=post&id=${widget.id}', title: 'Report this course'));
      case 'delete':
        if (!await sure(context, 'Delete this course?', 'Delete', text: 'This cannot be undone.')) return;
        try { await GkApi.postAction('delete_post', widget.id); if (mounted) { Native.say(context, 'Deleted'); Navigator.of(context).pop(); } } catch (e) { if (mounted) Native.say(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, x = _x, state = '${x['state'] ?? ''}', who = _map(x['author']), mine = x['mine'] == true, app = x['app'] is Map ? _map(x['app']) : null;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Course'), actions: [
        if (j != null) IconButton(tooltip: x['saved'] == true ? 'Remove from saved' : 'Save course', icon: Icon(x['saved'] == true ? Icons.bookmark : Icons.bookmark_border), onPressed: _busy ? null : () => _do(x['saved'] == true ? 'unsave_post' : 'save_post', x['saved'] == true ? 'Removed from saved' : 'Saved')),
        if (j != null) PopupMenuButton<String>(tooltip: 'More', onSelected: _menu, itemBuilder: (_) => [
          if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit course')),
          if (mine) x['available'] == true ? const PopupMenuItem(value: 'close', child: Text('Close course')) : const PopupMenuItem(value: 'open', child: Text('Open again')),
          if (x['can_delete'] == true) const PopupMenuItem(value: 'delete', child: Text('Delete')),
          if (!mine) const PopupMenuItem(value: 'report', child: Text('Report this course')),
          const PopupMenuItem(value: 'web', child: Text('Open full page')),
        ]),
      ]),
      bottomNavigationBar: j == null || (!mine && x['can_enroll'] != true && x['message'] != true) ? null : SafeArea(child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.outlineVariant))),
        child: Row(children: [
          if (x['message'] == true) Expanded(child: OutlinedButton.icon(onPressed: () => Native.push(ChatPage(to: _n(who['uid']), name: '${who['name']}', avatar: '${who['avatar']}')), icon: const Icon(Icons.chat_bubble_outline, size: 19), label: const Text('Message'))),
          if (x['message'] == true && (x['can_enroll'] == true || mine)) const SizedBox(width: 10),
          if (x['can_enroll'] == true) Expanded(child: FilledButton(onPressed: () async { if (await Native.push<bool>(EnrollPage(widget.id)) == true && mounted) load(); }, child: const Text('Enroll')))
          else if (mine) Expanded(child: FilledButton.icon(onPressed: _n(x['people']) == 0 ? null : () => Native.push(EnrolleesPage(widget.id)).then((_) { if (mounted) load(); }), icon: const Icon(Icons.groups_outlined, size: 20), label: FittedBox(fit: BoxFit.scaleDown, child: Text(_n(x['people']) == 0 ? 'No enrollees yet' : 'Enrollees (${x['people']})${_n(x['fresh']) > 0 ? ' · ${x['fresh']} new' : ''}')))),
        ]),
      )),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        if ('${x['image']}'.startsWith('http')) Pic('${x['image']}', height: 210),
        _box(context, [
          Text('${x['title']}', style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text('${x['by']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.onSurfaceVariant)),
          const SizedBox(height: 10),
          Text('${x['fee']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            state.isEmpty ? const _Tag('Open for enrollment', _green, full: true) : _Tag(state, _grey, full: true),
            if (x['certificate'] == true) const _Tag('With certificate', _green),
            _Tag('Posted ${ago(x['ago'])}', _navy),
          ]),
        ]),
        if (x['sample'] == true) _box(context, [Text('This is a sample that shows how a course looks. It is not a real class, so you cannot enroll.', style: TextStyle(fontSize: 13.5, height: 1.4, color: Look.on(context, const Color(0xFF92400E))))], pad: const EdgeInsets.all(13)),
        if (app != null) _box(context, [_title('Your enrollment'), _MyStep(app)]),
        _box(context, [
          _title('Details'),
          for (final f in _opts(x['facts'])) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: Text('${f[0]}', style: TextStyle(color: c.onSurfaceVariant))), Expanded(flex: 6, child: Text('${f[1]}', style: const TextStyle(fontWeight: FontWeight.w600)))])),
        ]),
        for (final (k, t) in const [('text', 'About the course'), ('learn', 'What you will learn'), ('needs', 'What to bring or know first')])
          if ('${x[k]}'.isNotEmpty) _box(context, [_title(t), SelectableText('${x[k]}', style: const TextStyle(fontSize: 15, height: 1.5))]),
        _box(context, [
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14), leading: Avatar('${who['avatar']}', 20), title: NameLine(who), subtitle: const Text('Posted this course'), trailing: const Icon(Icons.chevron_right), onTap: () => openPerson(who)),
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14), leading: const Icon(Icons.mode_comment_outlined), title: Text(_n(x['comments']) == 0 ? 'Ask in the comments' : 'Comments (${x['comments']})'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(PostPage(id: widget.id))),
        ], pad: const EdgeInsets.symmetric(vertical: 4)),
        if (!mine) _box(context, [_title('Stay safe'), const Text('Check the training center or teacher before you pay, and ask for a receipt. GoKonek does not hold the payment. If a course looks fake, report it from the menu above.', style: TextStyle(fontSize: 13.5, height: 1.45))]),
      ])),
    );
  }
}

/// A form of its own: questions kept in a list, sent as one.
mixin _Asks<T extends StatefulWidget> on State<T> {
  final Map<String, Json> asks = {};
  bool sending = false;
  int round = 0;
  Json ask(String n, String type, String label, {dynamic v = '', bool req = false, List<List>? opts, int? max, String? hint, String? help, Json more = const {}}) =>
      asks.putIfAbsent(n, () => {'n': n, 'type': type, 'label': label, 'v': v, 'req': req, if (opts != null) 'opts': opts, if (max != null) 'max': max, if (hint != null) 'hint': hint, if (help != null) 'help': help, ...more});
  String val(String n) { final v = asks[n]?['v']; return v is bool ? (v ? '1' : '') : v is List ? '' : '${v ?? ''}'.trim(); }
  Widget q(String n) => Question(asks[n]!, key: ValueKey('$n$round'), changed: () => setState(() {}));
  Future<void> submit(Future<void> Function() f) async {
    if (sending) return;
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    try { await f(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => sending = false);
  }
  /// Marks what is missing; true when everything needed is there.
  bool check(Map<String, String?> why) {
    why.forEach((n, w) => w == null ? asks[n]!.remove('bad') : asks[n]!['bad'] = w);
    final bad = why.values.where((w) => w != null).firstOrNull;
    if (bad != null) { setState(() => round++); Native.say(context, bad); }
    return bad == null;
  }
  Widget save(String label, VoidCallback f) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: sending ? null : f, child: sending ? _busyRing(20) : Text(label)))));
}

/// The enrollment: how the teacher can reach you.
class EnrollPage extends StatefulWidget {
  final int id;
  const EnrollPage(this.id, {super.key});
  @override
  State<EnrollPage> createState() => _EnrollPageState();
}

class _EnrollPageState extends State<EnrollPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('enroll', {'id': '${widget.id}'});

  @override
  void got() {
    ask('name', 'text', 'Your name', v: '${j!['name']}', req: true, max: 100);
    ask('location', 'text', 'Where you live', req: true, max: 100, hint: 'City, province');
    ask('phone', 'tel', 'Phone', v: '${j!['phone']}', req: true, max: 40);
    ask('email', 'email', 'Email', v: '${j!['email']}', req: true, max: 100);
  }

  void _go() {
    if (!check({
      for (final (n, w) in const [('name', 'Enter your name'), ('location', 'Enter where you live'), ('phone', 'Enter your phone number')]) n: val(n).isEmpty ? w : null,
      'email': RegExp(r'^\S+@\S+\.\S+$').hasMatch(val('email')) ? null : 'Enter a valid email address',
    })) return;
    submit(() async {
      await _send('apply&post_id=${widget.id}', {for (final n in asks.keys) n: val(n)});
      if (!mounted) return;
      Native.say(context, 'You are enrolled. You will get a notification when your slot is confirmed.');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Enroll')),
        bottomNavigationBar: j == null ? null : save('Enroll', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          _box(context, [
            Text('${j!['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
            Text('${j!['by']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 6),
            Text('${j!['fee']}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
            if (j!['free'] != true) const Padding(padding: EdgeInsets.only(top: 4), child: Text('You do not pay here. The teacher will tell you how to pay.', style: TextStyle(fontSize: 13, height: 1.4))),
          ]),
          _box(context, [_title('Your information'), const SizedBox(height: 6), for (final n in const ['name', 'location', 'phone', 'email']) q(n)]),
        ]),
      );
}

/// A new course, or a change to one. Only the parts with * are needed.
class CourseFormPage extends StatefulWidget {
  final int? id;
  const CourseFormPage({super.key, this.id});
  @override
  State<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends State<CourseFormPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('form', {if (widget.id != null) 'id': '${widget.id}'});

  bool get _iphone => !kIsWeb && StoreRules.active;
  String get _cost => '${j?['cost'] ?? ''}';

  @override
  void got() {
    if (j!['web'] == true) { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) { Navigator.of(context).pop(); Native.openWeb('${AppConfig.site}/courses'); } }); return; }
    final now = _map(j!['now']), o = _map(j!['opts']);
    String v(String k) => '${now[k] ?? ''}';
    ask('title', 'text', 'Course title', v: v('title'), req: true, max: 100, hint: 'Basic baking, computer repair');
    ask('category', 'pick', 'Category', v: v('category'), req: true, opts: _opts(j!['cats']));
    ask('mode', 'pick', 'How it is held', v: v('mode'), req: true, opts: _opts(o['mode']));
    ask('location', 'text', 'Location', v: v('location'), req: true, max: 100, hint: 'City, province');
    ask('provider', 'text', 'Training center or teacher', v: v('provider'), max: 100);
    ask('is_free', 'yes', 'This course is free', v: v('is_free') == '1');
    ask('fees', 'number', 'Course fee', v: v('fees'), req: true, hint: '1500');
    ask('fees_currency', 'pick', 'Currency', v: v('fees_currency'), opts: _opts(j!['currencies']));
    ask('start_date', 'date', 'Start date', v: v('start_date'), help: 'Leave empty if they can start anytime.');
    ask('end_date', 'date', 'End date', v: v('end_date'));
    ask('schedule', 'text', 'Schedule', v: v('schedule'), max: 120, hint: 'Saturdays, 9am to 12nn');
    ask('description', 'long', 'About the course', v: v('description'), req: true, max: 3000, hint: 'What is the course about, and who is it for?');
    ask('level', 'pick', 'Level', v: v('level'), opts: [['', 'Any'], ..._opts(o['level'])]);
    ask('slots', 'number', 'Slots', v: v('slots'), help: 'The course closes by itself when this many are confirmed.');
    ask('enroll_until', 'date', 'Last day to enroll', v: v('enroll_until'), help: 'If empty, enrollment ends on the start date.');
    ask('certificate', 'yes', 'They get a certificate', v: v('certificate') == '1');
    ask('outcomes', 'long', 'What they will learn', v: v('outcomes'), max: 3000, hint: 'One per line');
    ask('requirements', 'long', 'What to bring or know first', v: v('requirements'), max: 3000, hint: 'Laptop, notebook, valid ID');
    ask('cover_image', 'upload', 'Cover photo (optional)', v: v('cover_image'), more: const {'handle': 'x-image'});
  }

  void _go() {
    final free = asks['is_free']!['v'] == true, online = val('mode') == 'online', fee = num.tryParse(val('fees').replaceAll(RegExp(r'[, ]'), ''));
    final a = val('start_date'), b = val('end_date');
    if (!check({
      'title': val('title').length < 3 ? 'Enter the course title' : null,
      'category': val('category').isEmpty ? 'Choose a category' : null,
      'location': val('location').isEmpty && !online ? 'Enter where the class is held' : null,
      'fees': !free && (fee == null || fee < 0) ? 'Enter the course fee, or choose free' : null,
      'end_date': a.isNotEmpty && b.isNotEmpty && b.compareTo(a) < 0 ? 'The end date must not be earlier than the start date' : null,
      'description': val('description').length < 32 ? 'Describe the course in at least 32 characters' : null,
    })) return;
    submit(() async {
      if (_cost.isNotEmpty) {
        if (j!['short'] == true) {
          if (_iphone) throw GkError('Posting a course costs $_cost and your wallet has ${j!['balance']}.');
          if (await sure(context, 'Your wallet needs $_cost', 'Add funds', text: 'You have ${j!['balance']}. Add funds first, then come back to publish. What you typed stays here.')) Native.open('${AppConfig.site}/wallet');
          // the balance may have changed when they come back
          final x = await read();
          if (mounted) setState(() => j = x);
          return;
        }
        if (!await sure(context, 'This course post costs $_cost', 'Publish', text: 'It is taken from your wallet. You have ${j!['balance']}.')) return;
      }
      final body = {for (final n in asks.keys) if (n != 'is_free' && n != 'certificate') n: val(n), if (online) 'location': '', if (free) 'is_free': '1', if (asks['certificate']!['v'] == true) 'certificate': '1'};
      if (widget.id != null) {
        await GkApi.post('/includes/ajax/posts/edit.php', {...body, 'handle': 'course', 'id': '${widget.id}'});
        if (!mounted) return;
        Native.say(context, 'Saved');
        return Navigator.of(context).pop(true);
      }
      final r = await _send('publish', body), id = int.tryParse(RegExp(r'/posts/(\d+)').firstMatch('${r['go'] ?? ''}')?.group(1) ?? '');
      if (!mounted) return;
      Native.say(context, 'Your course is posted.');
      Navigator.of(context).pop(true);
      if (id != null) Native.push(CoursePage(id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = j != null && asks.isNotEmpty, free = asks['is_free']?['v'] == true;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(widget.id == null ? 'Post a course' : 'Edit course')),
      bottomNavigationBar: ready ? save(widget.id == null ? 'Publish' : 'Save', _go) : null,
      body: !ready ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        if (_cost.isNotEmpty) _box(context, [_info(context, Icons.account_balance_wallet_outlined, 'Posting a course costs $_cost, taken from your wallet. You have ${j!['balance']}.', lines: 4)], pad: const EdgeInsets.all(13)),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Only the parts with * are needed.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        _box(context, [_title('The course'), const SizedBox(height: 6), for (final n in const ['title', 'category', 'mode']) q(n), if (val('mode') != 'online') q('location'), q('provider')]),
        _box(context, [_title('Fee'), const SizedBox(height: 6), if (!free) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: q('fees')), const SizedBox(width: 10), Expanded(child: q('fees_currency'))]), q('is_free')]),
        _box(context, [_title('Schedule'), const SizedBox(height: 6), for (final n in const ['start_date', 'end_date', 'schedule']) q(n)]),
        _box(context, [_title('Description'), const SizedBox(height: 6), q('description')]),
        _box(context, [Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
          maintainState: true,
          initiallyExpanded: widget.id != null,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          title: const Text('More details', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          subtitle: const Text('Level, slots, certificate, lessons, photo', style: TextStyle(fontSize: 12.5)),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final n in const ['level', 'slots', 'enroll_until', 'certificate', 'outcomes', 'requirements', 'cover_image']) q(n)],
        ))], pad: EdgeInsets.zero),
      ]),
    );
  }
}

/// Who enrolled in a course; the owner confirms or declines.
class EnrolleesPage extends StatefulWidget {
  final int id;
  const EnrolleesPage(this.id, {super.key});
  @override
  State<EnrolleesPage> createState() => _EnrolleesPageState();
}

class _EnrolleesPageState extends State<EnrolleesPage> {
  String _s = '';
  late Paged _data = _make();
  Paged _make() => Paged('courses', query: {'t': 'people', 'id': '${widget.id}', if (_s.isNotEmpty) 'step': _s})..start();
  @override
  void dispose() { _data.dispose(); super.dispose(); }
  void _to(String s) {
    final old = _data;
    setState(() { _s = s; _data = _make()..first = old.first; });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _set(Json x) async {
    final r = await showModalBottomSheet<Json>(context: context, isScrollControlled: true, useRootNavigator: true, showDragHandle: true, builder: (_) => _StepForm(x, _opts(_data.first['steps'])));
    if (r == null || !mounted) return;
    Native.say(context, '${r['sent'] == true ? 'Saved. The enrollee was notified.' : 'Saved.'}${r['open'] == 'closed' ? ' All slots are taken, so the course is now closed.' : r['open'] == 'opened' ? ' The course is open again.' : ''}');
    _data.refresh();
  }

  Widget _one(BuildContext context, Json x) {
    final a = _map(x['app']), grey = TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return _box(context, [
      Row(children: [
        InkWell(onTap: () => Native.open('${x['profile']}'), child: Avatar('${x['avatar']}', 24)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: () => Native.open('${x['profile']}'), child: NameLine(x)),
          Text('${'${x['place']}'.isEmpty ? '' : '${x['place']} · '}${ago(x['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: grey),
        ])),
        const SizedBox(width: 8),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: _step(a)),
      ]),
      const SizedBox(height: 8),
      if ('${x['phone']}'.isNotEmpty) _info(context, Icons.phone_outlined, '${x['phone']}', onTap: () => Native.open('tel:${'${x['phone']}'.replaceAll(RegExp(r'[^0-9+]'), '')}')),
      if ('${x['email']}'.isNotEmpty) _info(context, Icons.mail_outline, '${x['email']}', onTap: () => Native.open('mailto:${Uri.encodeComponent('${x['email']}').replaceAll('%40', '@')}')),
      if ('${a['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Your message: ${a['note']}', style: grey)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: FilledButton(onPressed: () => _set(x), child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Confirm or decline')))),
        if (_data.first['chat'] == true) ...[const SizedBox(width: 8), IconButton.outlined(tooltip: 'Message', onPressed: () => Native.push(ChatPage(to: _n(x['uid']), name: '${x['name']}', avatar: '${x['avatar']}')), icon: const Icon(Icons.chat_bubble_outline))],
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Enrollees')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (context, _) {
            final f = _data.first, steps = _opts(f['steps']);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ('${f['title'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 2), child: Text('${f['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800))),
              if (steps.isNotEmpty) Pills([('All (${_n(f['total'])})', _s.isEmpty, () => _to('')), for (final s in steps) ('${s[1]} (${_n(s[2])})', _s == '${s[0]}', () => _to('${s[0]}'))]),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: Icons.groups_outlined, title: _s.isEmpty ? 'No enrollees yet' : 'No enrollees in this step'),
            ]);
          }),
          item: (c, x, _) => _one(c, x),
        ),
      );
}

/// Confirms or declines one enrollee, with a message.
class _StepForm extends StatefulWidget {
  final Json x;
  final List<List> steps;
  const _StepForm(this.x, this.steps);
  @override
  State<_StepForm> createState() => _StepFormState();
}

class _StepFormState extends State<_StepForm> {
  late final Json _a = _map(widget.x['app']);
  late String _s = '${_a['status']}' == 'new' ? 'confirmed' : '${_a['status']}';
  late final Json _note = {'n': 'note', 'type': 'long', 'label': 'Message (optional)', 'v': '${_a['note'] ?? ''}', 'max': 500, 'hint': 'How to pay, where to go, class link'};
  bool _busy = false;
  String? _why;

  Future<void> _go() async {
    setState(() { _busy = true; _why = null; });
    try {
      final j = await _send('status', {'id': '${widget.x['id']}', 'status': _s, 'note': '${_note['v']}'});
      if (mounted) Navigator.of(context).pop(j);
    } catch (e) { if (mounted) setState(() { _busy = false; _why = e is GkError ? e.message : 'It did not save. Check your connection and try again.'; }); }
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 14 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${widget.x['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [for (final s in widget.steps) ChoiceChip(label: Text('${s[1]}'), selected: _s == '${s[0]}', onSelected: (_) => setState(() => _s = '${s[0]}'))]),
          const SizedBox(height: 12),
          if (_s != 'new') Question(_note, key: const ValueKey('note')),
          if (_why != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_why!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          FilledButton(onPressed: _busy ? null : _go, child: Padding(padding: const EdgeInsets.all(11), child: _busy ? _busyRing(20) : Text(_s == 'new' ? 'Save' : 'Save and notify'))),
        ])),
      ));
}
