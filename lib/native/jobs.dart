import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'chat.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'place.dart';
import 'post.dart';
import 'widgets.dart';
import 'share_out.dart';

const _navy = Color(0xFF1E3A8A), _job = '/includes/ajax/posts/job.php';
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Json _map(dynamic m) => m is Map ? Map<String, dynamic>.from(m) : {};
List<List> _opts(dynamic l) => [for (final x in (l as List? ?? [])) if (x is List) x];
int _n(dynamic v) => v is num ? v.toInt() : 0;

/// Reads a Jobs page; a refusal comes with the website's own words.
Future<Json> _get(String t, [Map<String, String> q = const {}]) async {
  final j = await GkApi.get('jobs', {'t': t, ...q});
  if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}');
  return j;
}

/// Sends a change to the website's own Jobs page. The site then answers with a page to open, a message, or {ok: false}.
Future<Json> _send(String act, Map<String, String> body) async {
  final j = await GkApi.post('$_job?do=$act', body);
  if (j['ok'] == false) throw GkError('${j['message'] ?? 'This could not be done. Please try again.'}');
  if ('${j['go'] ?? ''}'.contains('/packages')) throw const GkError('Your account cannot post jobs yet.');
  return j;
}

const _stepColors = {'new': Color(0xFF1D4ED8), 'shortlisted': Color(0xFF7C3AED), 'interview': Color(0xFFB45309), 'hired': Color(0xFF15803D), 'rejected': Color(0xFF64748B)};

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

class _Logo extends StatelessWidget {
  final String url;
  final double size;
  final IconData icon;
  const _Logo(this.url, this.size, {this.icon = Icons.work_outline});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(size / 4.5), color: Look.on(context, _navy).withValues(alpha: .1), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
        child: url.startsWith('http') ? Pic(url, height: size, parts: 5) : Icon(icon, size: size * .5, color: Look.on(context, _navy)),
      );
}

Widget _box(BuildContext c, List<Widget> l, {EdgeInsets pad = const EdgeInsets.all(16)}) => Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l))));
Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)));
Widget _info(BuildContext c, IconData i, String t, {VoidCallback? onTap, int lines = 1}) => InkWell(onTap: onTap, child: Padding(padding: EdgeInsets.symmetric(vertical: onTap == null ? 3 : 8), child: Row(children: [Icon(i, size: 17, color: Theme.of(c).colorScheme.onSurfaceVariant), const SizedBox(width: 8), Expanded(child: Text(t, maxLines: lines, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: onTap == null ? Theme.of(c).colorScheme.onSurfaceVariant : Theme.of(c).colorScheme.primary)))])));
Widget _busyRing(double s) => SizedBox(width: s, height: s, child: const CircularProgressIndicator(strokeWidth: 2.4));
String _pay(Json x) => '${x['pay']}'.isEmpty ? 'Salary negotiable' : '${x['pay']}${'${x['per']}'.isEmpty ? '' : ' / ${'${x['per']}'.toLowerCase()}'}';

/// What the applicant sees of their own application.
class _MyStep extends StatelessWidget {
  final Json a;
  const _MyStep(this.a);
  @override
  Widget build(BuildContext context) {
    final place = '${a['place'] ?? ''}', note = '${a['note'] ?? ''}', when = '${a['when'] ?? ''}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Flexible(child: _Tag('${a['label']}', _stepColors['${a['status']}'] ?? _navy, full: true)), const SizedBox(width: 8), Text(ago(a['ago']), style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant))]),
      if (when.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: _info(context, Icons.event_outlined, when, lines: 2)),
      if (place.isNotEmpty) _info(context, a['link'] == true ? Icons.videocam_outlined : Icons.place_outlined, place, lines: 3, onTap: a['link'] == true ? () => Native.open(place) : null),
      if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: const TextStyle(fontSize: 14, height: 1.4))),
    ]);
  }
}

class _JobCard extends StatelessWidget {
  final Json x;
  final VoidCallback changed;
  final bool manage, applied;
  const _JobCard(this.x, this.changed, {super.key, this.manage = false, this.applied = false});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, state = '${x['state']}', days = x['days'], app = x['app'] is Map ? _map(x['app']) : null;
    void open() => Native.push(JobPage(x['id'] as int)).then((_) => changed());
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      clipBehavior: Clip.antiAlias,
      decoration: Look.card(context),
      child: Material(type: MaterialType.transparency, child: InkWell(onTap: open, child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Logo('${x['image']}', 52),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${x['company']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(_pay(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: '${x['pay']}'.isEmpty ? c.onSurfaceVariant : Look.priceOn(context))),
            ])),
          ]),
          const SizedBox(height: 6),
          _info(context, Icons.place_outlined, '${x['place']}'),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (state.isNotEmpty) _Tag(state, const Color(0xFF64748B), full: true),
            if (x['urgent'] == true) const _Tag('Urgent hiring', Color(0xFFDC2626), full: true),
            if (x['sample'] == true) const _Tag('Sample', Color(0xFFB45309)),
            for (final k in const ['type', 'setup', 'exp']) if ('${x[k]}'.isNotEmpty) _Tag('${x[k]}', _navy),
          ]),
          if (app != null) ...[
            const Divider(height: 22),
            if (applied) _MyStep(app) else Row(children: [Flexible(child: _Tag('${app['label']}', _stepColors['${app['status']}'] ?? _navy, full: true)), const SizedBox(width: 8), const Text('Your application', style: TextStyle(fontSize: 12.5))]),
          ],
          if (manage) ...[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
              onPressed: _n(x['people']) == 0 ? null : () => Native.push(ApplicantsPage(x['id'] as int)).then((_) => changed()),
              icon: const Icon(Icons.groups_outlined, size: 20),
              label: Text(_n(x['people']) == 0 ? 'No applicants yet' : '${count(_n(x['people']))} applicant${_n(x['people']) == 1 ? '' : 's'}${_n(x['fresh']) > 0 ? ' · ${_n(x['fresh'])} new' : ''}'),
            )),
          ] else Padding(padding: const EdgeInsets.only(top: 9), child: Text('Posted ${ago(x['ago'])}${days is int && days >= 0 ? ' · ${days == 0 ? 'Last day to apply' : '$days day${days == 1 ? '' : 's'} left'}' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
        ]),
      ))),
    );
  }
}

class _CompanyRow extends StatelessWidget {
  final Json x;
  final VoidCallback? changed;
  const _CompanyRow(this.x, {this.changed});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        clipBehavior: Clip.antiAlias,
        decoration: Look.card(context),
        child: Material(type: MaterialType.transparency, child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          leading: _Logo('${x['logo']}', 50, icon: Icons.apartment),
          title: Text('${x['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w700)),
          subtitle: Text([if (x['sample'] == true) 'Sample', '${x['industry']}', '${x['place']}'].where((t) => t.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
          trailing: _n(x['jobs']) == 0 ? const Icon(Icons.chevron_right) : _Tag('${_n(x['jobs'])} open', const Color(0xFF15803D)),
          onTap: () => Native.push(CompanyPage(x['id'] as int)).then((_) => changed?.call()),
        )),
      );
}

/// Jobs: discover, companies, my applications and my job posts.
class JobsPage extends StatefulWidget {
  final int at;
  final Map<String, String> filters;
  const JobsPage({super.key, this.at = 0, this.filters = const {}});
  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  static const _quick = [('', 'All'), ('urgent', 'Urgent hiring'), ('remote', 'Work from home'), ('noexp', 'No experience'), ('part', 'Part time'), ('nearby', 'Nearby')];
  late final _q = TextEditingController(text: widget.filters['query']);
  late int _tab = widget.at;
  late final Map<String, String> _f = {...widget.filters}..remove('query');
  Json _top = {};
  bool _can = true;
  late Paged _data = _make();

  String get _words => _q.text.trim();
  bool get _find => _f.isNotEmpty || _words.isNotEmpty;
  Paged _make() => Paged('jobs',
      query: switch (_tab) { 1 => {'t': 'companies'}, 2 => {'t': 'list', 'view': 'applied'}, 3 => {'t': 'list', 'view': 'manage'}, _ => {'t': 'list', ..._f, if (_words.isNotEmpty) 'query': _words} },
      saveAs: _tab == 0 && _find ? null : 'jobs_$_tab',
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
    final v = {..._f}, place = TextEditingController(text: _f['place']), pay = TextEditingController(text: _f['salary']), o = _map(_top['opts']);
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) {
      Widget pick(String title, String k, List<List> l, [String any = 'Any']) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(spacing: 8, children: [for (final x in [['', any], ...l]) ChoiceChip(label: Text('${x[1]}'), selected: (v[k] ?? '') == '${x[0]}', onSelected: (_) => set(() => '${x[0]}'.isEmpty ? v.remove(k) : v[k] = '${x[0]}'))]),
          ]);
      return SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Filter jobs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          TextField(controller: place, maxLength: 80, decoration: const InputDecoration(labelText: 'City or province', counterText: '', prefixIcon: Icon(Icons.place_outlined))),
          const SizedBox(height: 12),
          TextField(controller: pay, keyboardType: TextInputType.number, maxLength: 9, decoration: const InputDecoration(labelText: 'Lowest salary per month', counterText: '', hintText: '15000', prefixIcon: Icon(Icons.payments_outlined))),
          pick('Job type', 'type', _opts(o['type'])),
          pick('Work setup', 'setup', _opts(o['setup'])),
          pick('Experience', 'exp', _opts(o['experience'])),
          pick('Sort by', 'sort', const [['salary-high', 'Highest salary'], ['salary-low', 'Lowest salary']], 'Latest'),
          const SizedBox(height: 16),
          Row(children: [Expanded(child: OutlinedButton(onPressed: () => set(() { v.removeWhere((k, _) => k != 'tab' && k != 'category_id'); place.clear(); pay.clear(); }), child: const Text('Clear'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Show jobs')))]),
        ])),
      ));
    }));
    if (ok != true || !mounted) return;
    final p = place.text.trim(), s = pay.text.replaceAll(RegExp(r'\D'), '');
    p.isEmpty ? v.remove('place') : v['place'] = p;
    s.isEmpty || int.parse(s) == 0 ? v.remove('salary') : v['salary'] = s;
    _f..clear()..addAll(v);
    _again();
  }

  void _alerts() => Native.push(JobAlertsPage(fill: {'query': _words, for (final k in const ['category_id', 'place', 'type', 'setup']) if (_f[k] != null) k: _f[k]!, if (_f['tab'] == 'remote' && _f['setup'] == null) 'setup': 'remote', if (_f['tab'] == 'part' && _f['type'] == null) 'type': 'part_time'})).then((_) { if (mounted) _data.refresh(); });
  Future<void> _new() async { await Native.push(const JobFormPage()); if (mounted) _data.refresh(); }
  Future<void> _newCompany() async { await Native.push(const CompanyFormPage()); if (mounted) _data.refresh(); }

  Widget _hero(BuildContext context) {
    final art = '${_top['art'] ?? ''}', on = _f.keys.where((k) => k != 'tab' && k != 'category_id').length;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF172554), Color(0xFF1D4ED8), Color(0xFF0E9AA7)])),
      child: Column(children: [
        Row(children: [
          const Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Find work or hire people', style: TextStyle(color: Colors.white, fontSize: 23, height: 1.15, fontWeight: FontWeight.w800)), SizedBox(height: 6), Text('Openings near you and work from home.', style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4))])),
          if (art.startsWith('http')) Expanded(flex: 4, child: Pic(art, height: 112, parts: 2, fit: BoxFit.contain, clear: true)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: TextField(controller: _q, textInputAction: TextInputAction.search, onSubmitted: (_) => _again(), style: const TextStyle(color: Look.ink), decoration: InputDecoration(isDense: true, filled: true, fillColor: Colors.white, hintText: 'Job, company or place', hintStyle: const TextStyle(color: Color(0xFF5A6684)), prefixIcon: const Icon(Icons.search, color: Color(0xFF5A6684)), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
          const SizedBox(width: 8),
          Badge(isLabelVisible: on > 0, label: Text('$on'), child: IconButton.filled(tooltip: 'Filters', style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: _navy, minimumSize: const Size(48, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: _filter, icon: const Icon(Icons.tune))),
        ]),
      ]),
    );
  }

  Widget _none() => switch (_tab) {
        1 => const Nothing(icon: Icons.apartment, title: 'No companies yet'),
        2 => Nothing(icon: Icons.assignment_outlined, title: 'You have not applied for a job yet', button: 'See the latest jobs', onTap: () { _tab = 0; _again(); }),
        3 => Nothing(icon: Icons.work_outline, title: 'You have no job post yet', text: 'Post one and receive applications here.', button: _can ? 'Post a job' : null, onTap: _new),
        _ when _data.first['no_place'] == true => Nothing(icon: Icons.near_me_outlined, title: 'Turn on your location to see jobs near you', text: 'Your exact location is never shown to other members.', button: 'Use my location', onTap: _here),
        _ when _find => Nothing(icon: Icons.search_off, title: 'No jobs here yet', text: 'Try another word or fewer filters, or get told when there is one.', button: 'Tell me when there is one', onTap: _alerts),
        _ => const Nothing(icon: Icons.work_outline, title: 'No jobs yet', text: 'Be the first to post one.'),
      };

  List<Widget> _head(BuildContext context) {
    final cats = _maps(_top['cats']), cat = _f['category_id'] ?? '', total = _n(_data.first['total']);
    return switch (_tab) {
      0 => [
        _hero(context),
        Pills([for (final (k, t) in _quick) (t, (_f['tab'] ?? '') == k, () => _put('tab', k))]),
        if (cats.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 2), child: Row(children: [
          Expanded(child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, alignment: Alignment.centerLeft),
            onPressed: () async { final v = await chooseOne(context, 'Category', [['', 'All categories'], for (final x in cats) ['${x['id']}', '${x['name']}${_n(x['count']) > 0 ? ' (${x['count']})' : ''}']], cat); if (v != null && v != cat) _put('category_id', v); },
            icon: const Icon(Icons.grid_view, size: 18),
            label: Text(cat.isEmpty ? 'All categories' : '${cats.where((x) => '${x['id']}' == cat).firstOrNull?['name'] ?? 'Category'}', maxLines: 1, overflow: TextOverflow.ellipsis),
          )),
          const SizedBox(width: 8),
          OutlinedButton.icon(style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface), onPressed: _alerts, icon: Icon(_n(_top['alerts']) > 0 ? Icons.notifications_active : Icons.notifications_none, size: 19), label: const Text('Alerts')),
        ])),
        headline('${_find ? 'Results' : 'Latest jobs'}${_data.loaded && total > 0 ? ' ($total)' : ''}', all: _find ? 'Clear' : null, onAll: _clear),
      ],
      3 => [
        headline('My companies', all: _can ? 'Add' : null, onAll: _newCompany),
        for (final x in _maps(_data.first['companies'])) _CompanyRow(x, changed: _data.refresh),
        if (_data.loaded && _maps(_data.first['companies']).isEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 4), child: Text('Add your company with its logo, and show it on your job posts.', style: TextStyle(fontSize: 13.5, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        headline('My job posts'),
      ],
      _ => [const SizedBox(height: 10)],
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Jobs')),
        floatingActionButton: _tab == 2 ? null : FloatingActionButton.extended(onPressed: _tab == 1 ? _newCompany : _new, icon: const Icon(Icons.add), label: Text(_tab == 1 ? 'Add company' : 'Post a job')),
        body: Column(children: [
          TopTabs(const [('Discover', 0), ('Companies', 0), ('Applied', 0), ('My jobs', 0)], _tab, (i) { if (i == _tab) return; _tab = i; _again(); }),
          Expanded(child: PagedList(
            _data,
            key: ObjectKey(_data),
            empty: '',
            header: ListenableBuilder(listenable: _data, builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._head(context),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) _none(),
            ])),
            item: (_, x, __) => _tab == 1 ? _CompanyRow(x, changed: _data.refresh) : _JobCard(x, () { if (mounted && _tab != 0) _data.refresh(); }, key: ValueKey('j${x['id']}'), manage: _tab == 3, applied: _tab == 2),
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

/// One job: what it is, what it pays, and the button to apply or to see who applied.
class JobPage extends StatefulWidget {
  final int id;
  const JobPage(this.id, {super.key});
  @override
  State<JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> with _Load {
  bool _busy = false;
  @override
  Future<Json> read() => _get('job', {'id': '${widget.id}'});
  Json get _x => _map(j?['job']);

  Future<void> _do(String a, [String? said]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await GkApi.postAction(a, widget.id); await load(); if (mounted && said != null) Native.say(context, said); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _menu(String v) async {
    final x = _x;
    switch (v) {
      case 'edit': await Native.push(JobFormPage(id: widget.id)); if (mounted) load();
      case 'close': if (await sure(context, 'Close this job?', 'Close', text: 'It leaves the Jobs page and nobody can apply. You can open it again.')) _do('closed_post', 'The job is closed.');
      case 'open': _do('unclosed_post', 'The job is open again.');
      case 'web': Native.openWeb('${x['url']}');
      case 'report': Native.push(FormPage(modal: 'data/report.php?do=create&handle=post&id=${widget.id}', title: 'Report this job'));
      case 'delete':
        if (!await sure(context, 'Delete this job?', 'Delete', text: 'Its applications are deleted too. This cannot be undone.')) return;
        try { await GkApi.postAction('delete_post', widget.id); if (mounted) { Native.say(context, 'Deleted'); Navigator.of(context).pop(); } } catch (e) { if (mounted) Native.say(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, x = _x, state = '${x['state'] ?? ''}', who = _map(x['author']), mine = x['mine'] == true, app = x['app'] is Map ? _map(x['app']) : null;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Job'), actions: [
        if (j != null && '${x['url'] ?? ''}'.isNotEmpty) IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => shareLink(context, '${x['url']}', title: '${x['title'] ?? ''}')),
        if (j != null) IconButton(tooltip: x['saved'] == true ? 'Remove from saved' : 'Save job', icon: Icon(x['saved'] == true ? Icons.bookmark : Icons.bookmark_border), onPressed: _busy ? null : () => _do(x['saved'] == true ? 'unsave_post' : 'save_post', x['saved'] == true ? 'Removed from saved' : 'Saved')),
        if (j != null) PopupMenuButton<String>(tooltip: 'More', onSelected: _menu, itemBuilder: (_) => [
          if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit job')),
          if (mine) x['available'] == true ? const PopupMenuItem(value: 'close', child: Text('Close job')) : const PopupMenuItem(value: 'open', child: Text('Open again')),
          if (x['can_delete'] == true) const PopupMenuItem(value: 'delete', child: Text('Delete')),
          if (!mine) const PopupMenuItem(value: 'report', child: Text('Report this job')),
          const PopupMenuItem(value: 'web', child: Text('Open full page')),
        ]),
      ]),
      bottomNavigationBar: j == null || (!mine && x['can_apply'] != true && x['message'] != true) ? null : SafeArea(child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.outlineVariant))),
        child: Row(children: [
          if (x['message'] == true) Expanded(child: OutlinedButton.icon(onPressed: () => Native.push(ChatPage(to: _n(who['uid']), name: '${who['name']}', avatar: '${who['avatar']}')), icon: const Icon(Icons.chat_bubble_outline, size: 19), label: const Text('Message'))),
          if (x['message'] == true && (x['can_apply'] == true || mine)) const SizedBox(width: 10),
          if (x['can_apply'] == true) Expanded(child: FilledButton(onPressed: () async { if (await Native.push<bool>(ApplyPage(widget.id)) == true && mounted) load(); }, child: const Text('Apply now')))
          else if (mine) Expanded(child: FilledButton.icon(onPressed: _n(x['people']) == 0 ? null : () => Native.push(ApplicantsPage(widget.id)).then((_) { if (mounted) load(); }), icon: const Icon(Icons.groups_outlined, size: 20), label: FittedBox(fit: BoxFit.scaleDown, child: Text(_n(x['people']) == 0 ? 'No applicants yet' : 'Applicants (${x['people']})${_n(x['fresh']) > 0 ? ' · ${x['fresh']} new' : ''}')))),
        ]),
      )),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        if ('${x['cover']}'.startsWith('http')) Pic('${x['cover']}', height: 190),
        _box(context, [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Logo('${x['image']}', 58),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x['title']}', style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              InkWell(onTap: _n(x['company_id']) == 0 ? () => openPerson(who) : () => Native.push(CompanyPage(_n(x['company_id']))), child: Text('${x['company']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.primary))),
            ])),
          ]),
          const SizedBox(height: 12),
          Text(_pay(x), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: '${x['pay']}'.isEmpty ? c.onSurface : Look.priceOn(context))),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            state.isEmpty ? const _Tag('Open', Color(0xFF15803D), full: true) : _Tag(state, const Color(0xFF64748B), full: true),
            if (x['urgent'] == true) const _Tag('Urgent hiring', Color(0xFFDC2626), full: true),
            _Tag('Posted ${ago(x['ago'])}', _navy),
          ]),
        ]),
        if (x['sample'] == true) _box(context, [Text('This is a sample job that shows how a job post looks. It is not a real opening, so you cannot apply.', style: TextStyle(fontSize: 13.5, height: 1.4, color: Look.on(context, const Color(0xFF92400E))))], pad: const EdgeInsets.all(13)),
        if (app != null) _box(context, [_title('Your application'), _MyStep(app)]),
        _box(context, [
          _title('Details'),
          for (final f in _opts(x['facts'])) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: Text('${f[0]}', style: TextStyle(color: c.onSurfaceVariant))), Expanded(flex: 6, child: Text('${f[1]}', style: const TextStyle(fontWeight: FontWeight.w600)))])),
        ]),
        if ('${x['text']}'.isNotEmpty) _box(context, [_title('Job description'), SelectableText('${x['text']}', style: const TextStyle(fontSize: 15, height: 1.5))]),
        if ('${x['needs']}'.isNotEmpty) _box(context, [_title('Requirements'), SelectableText('${x['needs']}', style: const TextStyle(fontSize: 15, height: 1.5))]),
        if ((x['benefits'] as List? ?? []).isNotEmpty) _box(context, [_title('Benefits'), Wrap(spacing: 6, runSpacing: 6, children: [for (final b in x['benefits'] as List) _Tag('$b', const Color(0xFF15803D))])]),
        _box(context, [
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14), leading: Avatar('${who['avatar']}', 20), title: NameLine(who), subtitle: const Text('Posted this job'), trailing: const Icon(Icons.chevron_right), onTap: () => openPerson(who)),
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14), leading: const Icon(Icons.mode_comment_outlined), title: Text(_n(x['comments']) == 0 ? 'Ask in the comments' : 'Comments (${x['comments']})'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(PostPage(id: widget.id))),
        ], pad: const EdgeInsets.symmetric(vertical: 4)),
        if (!mine) _box(context, [_title('Stay safe'), const Text('Do not pay to get a job, and never share your passwords or one-time codes. If a post asks for money, report it from the menu above.', style: TextStyle(fontSize: 13.5, height: 1.45))]),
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
  bool bad(String n, String? why) { final f = asks[n]!; why == null ? f.remove('bad') : f['bad'] = why; return why != null; }
  Future<void> submit(Future<void> Function() f) async {
    if (sending) return;
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    try { await f(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => sending = false);
  }
  /// Marks what is missing; true when everything needed is there.
  bool check(Map<String, String?> why) {
    var ok = true;
    why.forEach((n, w) { if (bad(n, w)) ok = false; });
    if (!ok) { setState(() => round++); Native.say(context, why.values.firstWhere((w) => w != null)!); }
    return ok;
  }
  Widget save(String label, VoidCallback f) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: sending ? null : f, child: sending ? _busyRing(20) : Text(label)))));
}

/// The application: who you are, the employer's questions, your experience and your resume.
class ApplyPage extends StatefulWidget {
  final int id;
  const ApplyPage(this.id, {super.key});
  @override
  State<ApplyPage> createState() => _ApplyPageState();
}

class _ApplyPageState extends State<ApplyPage> with _Asks, _Load {
  String _cv = '', _file = '';
  double? _sent;
  @override
  Future<Json> read() => _get('apply', {'id': '${widget.id}'});

  @override
  void got() {
    final x = j!, year = DateTime.now().year, years = [for (var y = year; y >= 1970; y--) ['$y', '$y']];
    ask('name', 'text', 'Your name', v: '${x['name']}', req: true, max: 100);
    ask('location', 'text', 'Where you live', req: true, max: 100, hint: 'City, province');
    ask('phone', 'tel', 'Phone', v: '${x['phone']}', req: true, max: 40);
    ask('email', 'email', 'Email', v: '${x['email']}', req: true, max: 100);
    for (final k in _maps(x['questions'])) {
      ask('question_${k['n']}_answer', k['kind'] == 'free_text' ? 'long' : 'pick', 'Your answer', req: true, more: {'title': '${k['title']}'}, opts: k['kind'] == 'yes_no_question' ? const [['yes', 'Yes'], ['no', 'No']] : _opts(k['opts']));
    }
    ask('work_position', 'text', 'Position', max: 100);
    ask('work_place', 'text', 'Where did you work?', max: 100);
    ask('work_from', 'pick', 'From', v: '$year', opts: years);
    ask('work_now', 'yes', 'I currently work here', v: false);
    ask('work_to', 'pick', 'To', v: '$year', opts: years);
    ask('work_description', 'long', 'What did you do there?', max: 2000);
  }

  Future<void> _pick() async {
    final ext = [for (final e in (j!['files'] as List? ?? [])) '$e'];
    const mime = {'pdf': 'application/pdf', 'doc': 'application/msword', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'txt': 'text/plain'}, uti = {'pdf': 'com.adobe.pdf', 'doc': 'com.microsoft.word.doc', 'docx': 'org.openxmlformats.wordprocessingml.document', 'txt': 'public.plain-text'};
    try {
      final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: 'Resume', extensions: ext, mimeTypes: [for (final e in ext) if (mime[e] != null) mime[e]!], uniformTypeIdentifiers: [for (final e in ext) if (uti[e] != null) uti[e]!])]);
      if (f == null || !mounted) return;
      if (!ext.contains(f.name.split('.').last.toLowerCase())) throw GkError('Choose a file of these kinds: ${ext.join(', ')}');
      final max = _n(j!['max']);
      if (!kIsWeb && max > 0 && await File(f.path).length() > max * 1024) throw GkError('The file is too big. The limit is ${(max / 1024).toStringAsFixed(max % 1024 == 0 ? 0 : 1)} MB.');
      if (mounted) setState(() => _sent = 0);
      final s = await GkApi.upload(f.path, f.name, type: 'file', handle: 'x-file', onProgress: (p) { if (mounted) setState(() => _sent = p); });
      if (mounted) setState(() { _cv = s; _file = f.name; });
    } catch (e) {
      if (mounted) Native.say(context, e is GkError ? e : 'The file could not be sent.');
    }
    if (mounted) setState(() => _sent = null);
  }

  void _go() {
    if (!check({
      for (final (n, w) in const [('name', 'Enter your name'), ('location', 'Enter where you live'), ('phone', 'Enter your phone number')]) n: val(n).isEmpty ? w : null,
      'email': RegExp(r'^\S+@\S+\.\S+$').hasMatch(val('email')) ? null : 'Enter a valid email address',
      for (final n in asks.keys.where((k) => k.startsWith('question_'))) n: val(n).isEmpty ? 'Please answer this question' : null,
    })) return;
    submit(() async {
      await _send('apply&post_id=${widget.id}', {for (final n in asks.keys) if (n != 'work_now') n: val(n), for (final i in const [1, 2, 3]) if (!asks.containsKey('question_${i}_answer')) 'question_${i}_answer': '', if (asks['work_now']!['v'] == true) 'work_now': 'on', 'cv': _cv});
      if (!mounted) return;
      Native.say(context, 'Your application was sent.');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Apply')),
        bottomNavigationBar: j == null ? null : save('Send application', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          _box(context, [Text('${j!['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)), if ('${j!['company']}'.isNotEmpty) Text('${j!['company']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))]),
          _box(context, [_title('Your information'), const SizedBox(height: 6), for (final n in const ['name', 'location', 'phone', 'email']) q(n)]),
          if (asks.keys.any((k) => k.startsWith('question_'))) _box(context, [_title('Questions from the employer'), const SizedBox(height: 6), for (final n in asks.keys.where((k) => k.startsWith('question_'))) ...[Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${asks[n]!['title']}', style: const TextStyle(fontWeight: FontWeight.w600))), q(n)]]),
          if ((j!['files'] as List? ?? []).isNotEmpty) _box(context, [
            _title('Resume (optional)'),
            if (_cv.isNotEmpty) _info(context, Icons.description_outlined, _file),
            Row(children: [
              FilledButton.tonalIcon(onPressed: _sent != null ? null : _pick, icon: _sent != null ? _busyRing(18) : const Icon(Icons.attach_file, size: 19), label: Text(_sent != null ? 'Sending ${(_sent! * 100).round()}%' : _cv.isEmpty ? 'Choose a file' : 'Change')),
              if (_cv.isNotEmpty) TextButton(onPressed: () => setState(() { _cv = ''; _file = ''; }), child: const Text('Remove')),
            ]),
            Text('${(j!['files'] as List).map((e) => '$e'.toUpperCase()).join(', ')}, up to ${(_n(j!['max']) / 1024).toStringAsFixed(0)} MB', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
          _box(context, [_title('Your last work (optional)'), const SizedBox(height: 6), for (final n in const ['work_position', 'work_place', 'work_from', 'work_now']) q(n), if (asks['work_now']!['v'] != true) q('work_to'), q('work_description')]),
        ]),
      );
}

/// A new job, or a change to one. Only the parts with * are needed.
class JobFormPage extends StatefulWidget {
  final int? id;
  const JobFormPage({super.key, this.id});
  @override
  State<JobFormPage> createState() => _JobFormPageState();
}

class _JobFormPageState extends State<JobFormPage> with _Asks, _Load {
  int _qs = 0;
  @override
  Future<Json> read() => _get('form', {if (widget.id != null) 'id': '${widget.id}'});

  @override
  void got() {
    if (j!['web'] == true) { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) { Navigator.of(context).pop(); Native.openWeb('${AppConfig.site}/jobs'); } }); return; }
    final now = _map(j!['now']), o = _map(j!['opts']);
    String v(String k) => '${now[k] ?? ''}';
    ask('title', 'text', 'Job title', v: v('title'), req: true, max: 100, hint: 'Cashier, welder, web developer');
    ask('category', 'pick', 'Category', v: v('category'), req: true, opts: _opts(j!['cats']));
    ask('type', 'pick', 'Job type', v: v('type'), req: true, opts: _opts(o['type']));
    ask('work_setup', 'pick', 'Work setup', v: v('work_setup'), opts: _opts(o['setup']));
    ask('location', 'text', 'Location', v: v('location'), req: true, max: 100, hint: 'City, province');
    ask('company_id', 'pick', 'Company', v: v('company_id'), opts: [..._opts(j!['companies']), ['', 'Another name']]);
    ask('company', 'text', 'Company or store name', v: v('company'), max: 100);
    ask('salary_hidden', 'yes', 'Negotiable, do not show an amount', v: v('salary_hidden') == '1');
    ask('salary_minimum', 'number', 'Salary', v: v('salary_minimum'), req: true, hint: '15000');
    ask('salary_maximum', 'number', 'Up to', v: v('salary_maximum'), hint: '20000');
    ask('pay_salary_per', 'pick', 'Paid', v: v('pay_salary_per'), opts: _opts(o['per']));
    ask('salary_minimum_currency', 'pick', 'Currency', v: v('salary_minimum_currency'), opts: _opts(j!['currencies']));
    ask('description', 'long', 'Job description', v: v('description'), req: true, max: 3000, hint: 'What will they do, and what are the working days and hours?');
    ask('requirements', 'long', 'Requirements', v: v('requirements'), max: 3000, hint: 'Skills, licenses, NBI clearance, resume');
    ask('experience', 'pick', 'Experience', v: v('experience'), opts: [['', 'Any'], ..._opts(o['experience'])]);
    ask('education', 'pick', 'Education', v: v('education'), opts: [['', 'Any'], ..._opts(o['education'])]);
    ask('vacancies', 'number', 'How many people do you need?', v: v('vacancies'), help: 'The job closes by itself when this many are marked Hired.');
    ask('deadline', 'date', 'Last day to apply', v: v('deadline'), help: 'The post leaves the Jobs page after this day.');
    ask('benefits', 'many', 'Benefits', v: [for (final b in (j!['benefits'] as List? ?? [])) '$b'], opts: _opts(o['benefits']));
    ask('urgent', 'yes', 'Urgent hiring', v: v('urgent') == '1');
    ask('cover_image', 'upload', 'Photo (optional)', v: v('cover_image'), more: const {'handle': 'x-image'});
    for (final i in const [1, 2, 3]) {
      ask('question_${i}_title', 'text', 'Question $i', v: v('question_${i}_title'), max: 250, hint: 'Can you start this month?');
      ask('question_${i}_type', 'pick', 'Kind of answer', v: v('question_${i}_type').isEmpty ? 'free_text' : v('question_${i}_type'), opts: const [['free_text', 'They type an answer'], ['yes_no_question', 'Yes or No'], ['multiple_choice', 'They pick from choices']]);
      ask('question_${i}_choices', 'long', 'Choices', v: v('question_${i}_choices'), hint: 'One choice per line');
      if (v('question_${i}_title').isNotEmpty) _qs = i;
    }
  }

  void _guide() {
    const t = 'What you will do:\n\n\nWorking days and hours:\n\n\nHow to apply:\n';
    final f = asks['description']!, now = '${f['v']}'.trim();
    if (now.contains('What you will do:')) return;
    setState(() { f['v'] = now.isEmpty ? t : '$now\n\n$t'; round++; });
  }

  void _go() {
    final off = asks['salary_hidden']!['v'] == true, remote = val('work_setup') == 'remote';
    num? money(String n) => num.tryParse(val(n).replaceAll(RegExp(r'[, ]'), ''));
    final min = money('salary_minimum'), max = money('salary_maximum');
    if (!check({
      'title': val('title').length < 3 ? 'Enter the job title' : null,
      'category': val('category').isEmpty ? 'Choose a category' : null,
      'location': val('location').isEmpty && !remote ? 'Enter the location' : null,
      'salary_minimum': !off && (min == null || min <= 0) ? 'Enter the salary, or choose Negotiable' : null,
      'salary_maximum': !off && val('salary_maximum').isNotEmpty && (max == null || (min != null && max < min)) ? 'This must not be lower than the starting salary' : null,
      'description': val('description').length < 32 ? 'Describe the job in at least 32 characters' : null,
      for (var i = 1; i <= _qs; i++) if (val('question_${i}_title').isNotEmpty && val('question_${i}_type') == 'multiple_choice') 'question_${i}_choices': val('question_${i}_choices').isEmpty ? 'Enter the choices of question $i' : null,
    })) return;
    submit(() async {
      final cost = '${j!['cost'] ?? ''}';
      if (cost.isNotEmpty && !await sure(context, 'This job post costs $cost', 'Publish', text: 'It is taken from your wallet balance.')) return;
      final own = val('company_id').isNotEmpty;
      final body = {
        for (final n in asks.keys) if (n != 'benefits' && n != 'salary_hidden' && n != 'urgent' && !n.startsWith('question_')) n: val(n),
        'gk_job': '1', 'company': own ? '' : val('company'),
        if (off) 'salary_hidden': '1', if (asks['urgent']!['v'] == true) 'urgent': '1',
        for (final (i, b) in (asks['benefits']!['v'] as List).indexed) 'benefits[$i]': '$b',
        for (final i in const [1, 2, 3]) ...{'question_${i}_title': i > _qs ? '' : val('question_${i}_title'), 'question_${i}_type': i > _qs || val('question_${i}_title').isEmpty ? 'free_text' : val('question_${i}_type'), 'question_${i}_choices': i > _qs ? '' : val('question_${i}_choices')},
      };
      if (widget.id != null) {
        await GkApi.post('/includes/ajax/posts/edit.php', {...body, 'handle': 'job', 'id': '${widget.id}'});
        if (!mounted) return;
        Native.say(context, 'Saved');
        return Navigator.of(context).pop(true);
      }
      final a = await _send('publish', body), id = int.tryParse(RegExp(r'/posts/(\d+)').firstMatch('${a['go'] ?? ''}')?.group(1) ?? '');
      if (!mounted) return;
      Native.say(context, 'Your job is posted.');
      Navigator.of(context).pop(true);
      if (id != null) Native.push(JobPage(id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ready = j != null && asks.isNotEmpty, off = asks['salary_hidden']?['v'] == true;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(widget.id == null ? 'Post a job' : 'Edit job')),
      bottomNavigationBar: ready ? save(widget.id == null ? 'Publish' : 'Save', _go) : null,
      body: !ready ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Only the parts with * are needed.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        _box(context, [_title('The job'), const SizedBox(height: 6), for (final n in const ['title', 'category', 'type', 'work_setup', 'location']) q(n), if ((asks['company_id']!['opts'] as List).length > 1) q('company_id'), if (val('company_id').isEmpty) q('company')]),
        _box(context, [_title('Salary'), const SizedBox(height: 6), if (!off) ...[Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: q('salary_minimum')), const SizedBox(width: 10), Expanded(child: q('salary_maximum'))]), Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: q('pay_salary_per')), const SizedBox(width: 10), Expanded(child: q('salary_minimum_currency'))])], q('salary_hidden')]),
        _box(context, [Row(children: [Expanded(child: _title('Description')), TextButton(onPressed: _guide, child: const Text('Add a guide'))]), q('description'), q('requirements')]),
        _box(context, [Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
          maintainState: true,
          initiallyExpanded: widget.id != null,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          title: const Text('More details', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          subtitle: const Text('Openings, experience, benefits, questions, photo', style: TextStyle(fontSize: 12.5)),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in const ['vacancies', 'deadline', 'experience', 'education', 'benefits', 'urgent', 'cover_image']) q(n),
            const Text('Questions for applicants', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            for (var i = 1; i <= _qs; i++) ...[q('question_${i}_title'), q('question_${i}_type'), if (val('question_${i}_type') == 'multiple_choice') q('question_${i}_choices')],
            Wrap(children: [if (_qs < 3) TextButton.icon(onPressed: () => setState(() => _qs++), icon: const Icon(Icons.add), label: const Text('Add a question')), if (_qs > 0) TextButton(onPressed: () => setState(() => _qs--), child: const Text('Remove last'))]),
          ],
        ))], pad: EdgeInsets.zero),
      ]),
    );
  }
}

/// Who applied to a job, step by step.
class ApplicantsPage extends StatefulWidget {
  final int id;
  const ApplicantsPage(this.id, {super.key});
  @override
  State<ApplicantsPage> createState() => _ApplicantsPageState();
}

class _ApplicantsPageState extends State<ApplicantsPage> {
  String _step = '';
  late Paged _data = _make();
  Paged _make() => Paged('jobs', query: {'t': 'people', 'id': '${widget.id}', if (_step.isNotEmpty) 'step': _step})..start();
  @override
  void dispose() { _data.dispose(); super.dispose(); }
  void _to(String s) {
    final old = _data;
    setState(() { _step = s; _data = _make()..first = old.first; });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _set(Json x) async {
    final r = await showModalBottomSheet<Json>(context: context, isScrollControlled: true, useRootNavigator: true, showDragHandle: true, builder: (_) => _StepForm(x, _opts(_data.first['steps'])));
    if (r == null || !mounted) return;
    Native.say(context, '${r['sent'] == true ? 'Saved. The applicant was notified.' : 'Saved.'}${r['open'] == 'closed' ? ' All openings are filled, so the job is now closed.' : r['open'] == 'opened' ? ' The job is open again.' : ''}');
    _data.refresh();
  }

  Widget _one(BuildContext context, Json x) {
    final c = Theme.of(context).colorScheme, a = _map(x['app']), grey = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    final answers = _opts(x['answers']), did = '${x['did']}', more = answers.isNotEmpty || did.isNotEmpty;
    return _box(context, [
      Row(children: [
        InkWell(onTap: () => Native.open('${x['profile']}'), child: Avatar('${x['avatar']}', 24)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: () => Native.open('${x['profile']}'), child: NameLine(x)),
          Text('${'${x['place']}'.isEmpty ? '' : '${x['place']} · '}${ago(x['ago'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: grey),
        ])),
        const SizedBox(width: 8),
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: _Tag('${a['label']}', _stepColors['${a['status']}'] ?? _navy, full: true)),
      ]),
      const SizedBox(height: 8),
      if ('${x['work']}'.isNotEmpty) _info(context, Icons.badge_outlined, '${x['work']} (${x['years']})', lines: 2),
      if ('${x['phone']}'.isNotEmpty) _info(context, Icons.phone_outlined, '${x['phone']}', onTap: () => Native.open('tel:${'${x['phone']}'.replaceAll(RegExp(r'[^0-9+]'), '')}')),
      if ('${x['email']}'.isNotEmpty) _info(context, Icons.mail_outline, '${x['email']}', onTap: () => Native.open('mailto:${Uri.encodeComponent('${x['email']}').replaceAll('%40', '@')}')),
      if ('${a['when']}'.isNotEmpty) _info(context, Icons.event_outlined, '${a['when']}${'${a['place']}'.isEmpty ? '' : ' · ${a['place']}'}', lines: 3),
      if ('${a['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Your message: ${a['note']}', style: grey)),
      if (more) Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
        tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 8), expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: Text(answers.isEmpty ? 'Work experience' : 'Answers', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        children: [for (final q in answers) Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${q[0]}', style: grey), Text('${q[1]}'.isEmpty ? '-' : '${q[1]}')])), if (did.isNotEmpty) Text(did)],
      )),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: FilledButton(onPressed: () => _set(x), child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Change status')))),
        if (_data.first['chat'] == true) ...[const SizedBox(width: 8), IconButton.outlined(tooltip: 'Message', onPressed: () => Native.push(ChatPage(to: _n(x['uid']), name: '${x['name']}', avatar: '${x['avatar']}')), icon: const Icon(Icons.chat_bubble_outline))],
        if ('${x['cv']}'.isNotEmpty) ...[const SizedBox(width: 8), OutlinedButton.icon(onPressed: () => Native.openWeb('${x['cv']}'), icon: const Icon(Icons.description_outlined, size: 19), label: const Text('Resume'))],
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Applicants')),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (context, _) {
            final f = _data.first, steps = _opts(f['steps']);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if ('${f['title'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 2), child: Text('${f['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800))),
              if (steps.isNotEmpty) Pills([('All (${_n(f['total'])})', _step.isEmpty, () => _to('')), for (final s in steps) ('${s[1]} (${_n(s[2])})', _step == '${s[0]}', () => _to('${s[0]}'))]),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: Icons.groups_outlined, title: _step.isEmpty ? 'No applicants yet' : 'No applicants in this step'),
            ]);
          }),
          item: (c, x, _) => _one(c, x),
        ),
      );
}

/// Moves one applicant to another step, with a message and the interview schedule.
class _StepForm extends StatefulWidget {
  final Json x;
  final List<List> steps;
  const _StepForm(this.x, this.steps);
  @override
  State<_StepForm> createState() => _StepFormState();
}

class _StepFormState extends State<_StepForm> {
  late final Json _a = _map(widget.x['app']);
  late String _s = '${_a['status']}';
  late final Json _at = {'n': 'at', 'type': 'datetime-local', 'label': 'Date and time (Philippine time)', 'v': '${_a['at'] ?? ''}', 'req': true}, _where = {'n': 'place', 'type': 'text', 'label': 'Place or video call link', 'v': '${_a['place'] ?? ''}', 'max': 200}, _note = {'n': 'note', 'type': 'long', 'label': 'Message (optional)', 'v': '${_a['note'] ?? ''}', 'max': 500};
  bool _busy = false;
  String? _why;

  Future<void> _go() async {
    if (_s == 'interview' && '${_at['v']}'.isEmpty) return setState(() => _why = 'Choose the date and time of the interview');
    setState(() { _busy = true; _why = null; });
    try {
      final j = await _send('status', {'id': '${widget.x['id']}', 'status': _s, 'note': '${_note['v']}', 'at': _s == 'interview' ? '${_at['v']}' : '', 'place': _s == 'interview' ? '${_where['v']}' : ''});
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
          if (_s == 'interview') ...[Question(_at, key: const ValueKey('at')), Question(_where, key: const ValueKey('where'))],
          if (_s != 'new') Question(_note, key: const ValueKey('note')),
          if (_why != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_why!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          FilledButton(onPressed: _busy ? null : _go, child: Padding(padding: const EdgeInsets.all(11), child: _busy ? _busyRing(20) : Text(_s == 'new' ? 'Save' : 'Save and notify'))),
        ])),
      ));
}

/// A company with its open jobs.
class CompanyPage extends StatefulWidget {
  final int id;
  const CompanyPage(this.id, {super.key});
  @override
  State<CompanyPage> createState() => _CompanyPageState();
}

class _CompanyPageState extends State<CompanyPage> with _Load {
  late final _data = Paged('jobs', query: {'t': 'list', 'company': '${widget.id}'})..start();
  @override
  Future<Json> read() => _get('company', {'id': '${widget.id}'});
  @override
  void dispose() { _data.dispose(); super.dispose(); }

  Future<void> _edit() async {
    final r = await Native.push<String>(CompanyFormPage(id: widget.id));
    if (!mounted || r == null) return;
    if (r == 'gone') return Navigator.of(context).pop();
    load();
    _data.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, x = _map(j?['company']);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Company'), actions: [if (x['mine'] == true) TextButton.icon(onPressed: _edit, icon: const Icon(Icons.edit_outlined, size: 19), label: const Text('Edit'))]),
      body: j == null ? wait() : PagedList(
        _data,
        empty: '',
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            clipBehavior: Clip.antiAlias,
            decoration: Look.card(context),
            child: Stack(children: [
              Container(height: 74, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF172554), Color(0xFF1D4ED8), Color(0xFF0E9AA7)]))),
              Padding(padding: const EdgeInsets.fromLTRB(16, 36, 16, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.surface, width: 3)), child: _Logo('${x['logo']}', 72, icon: Icons.apartment)),
                const SizedBox(height: 10),
                Text('${x['name']}', style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                for (final (i, k) in const [(Icons.sell_outlined, 'industry'), (Icons.place_outlined, 'place'), (Icons.groups_outlined, 'size')]) if ('${x[k]}'.isNotEmpty) _info(context, i, '${x[k]}'),
                if ('${x['site']}'.isNotEmpty) _info(context, Icons.language, '${x['site_text']}', onTap: () => Native.open('${x['site']}')),
                if (x['message'] == true) Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => Native.push(ChatPage(to: _n(x['uid']), name: '${x['by']}')), icon: const Icon(Icons.chat_bubble_outline, size: 19), label: const Text('Message')))),
              ])),
            ]),
          ),
          if (x['sample'] == true) _box(context, [Text('This company is a sample that shows how a profile looks. It is not a real business.', style: TextStyle(fontSize: 13.5, height: 1.4, color: Look.on(context, const Color(0xFF92400E))))], pad: const EdgeInsets.all(13)),
          _box(context, [
            if ('${x['about']}'.isNotEmpty) ...[_title('About'), SelectableText('${x['about']}', style: const TextStyle(fontSize: 15, height: 1.5)), const SizedBox(height: 8)],
            InkWell(onTap: '${x['by_url']}'.isEmpty ? null : () => Native.open('${x['by_url']}'), child: Text.rich(TextSpan(text: 'Managed by ', style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant), children: [TextSpan(text: '${x['by']}', style: TextStyle(fontWeight: FontWeight.w600, color: c.primary))]))),
          ]),
          ListenableBuilder(listenable: _data, builder: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [headline('Open jobs${_data.loaded && _n(_data.first['total']) > 0 ? ' (${_data.first['total']})' : ''}'), if (_data.loaded && _data.items.isEmpty && !_data.busy) const Nothing(icon: Icons.work_outline, title: 'No open jobs right now')])),
        ]),
        item: (_, x, __) => _JobCard(x, () { if (mounted) _data.refresh(); }, key: ValueKey('j${x['id']}')),
      ),
    );
  }
}

/// A new company, or a change to one. Answers 'saved' or 'gone'.
class CompanyFormPage extends StatefulWidget {
  final int? id;
  const CompanyFormPage({super.key, this.id});
  @override
  State<CompanyFormPage> createState() => _CompanyFormPageState();
}

class _CompanyFormPageState extends State<CompanyFormPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('company_form', {if (widget.id != null) 'id': '${widget.id}'});
  @override
  void got() {
    final now = _map(j!['now']);
    String v(String k) => '${now[k] ?? ''}';
    ask('name', 'text', 'Company or store name', v: v('name'), req: true, max: 100);
    ask('logo', 'upload', 'Logo', v: v('logo'), more: const {'handle': 'x-image'});
    ask('about', 'long', 'About the company', v: v('about'), max: 3000, hint: 'What do you do, and what is it like to work with you?');
    ask('category_id', 'pick', 'Industry', v: v('category_id'), opts: [['', 'None'], ..._opts(j!['cats'])]);
    ask('size', 'pick', 'Company size', v: v('size'), opts: [['', 'None'], ..._opts(j!['sizes'])]);
    ask('location', 'text', 'Location', v: v('location'), max: 100, hint: 'City, province');
    ask('website', 'url', 'Website', v: v('website'), max: 200, hint: 'www.example.com');
  }

  void _go() {
    if (!check({'name': val('name').length < 2 ? 'Enter the company name' : null})) return;
    submit(() async {
      final a = await _send('company_save', {'id': '${widget.id ?? ''}', for (final n in asks.keys) n: val(n)}), id = int.tryParse(RegExp(r'company=(\d+)').firstMatch('${a['go'] ?? ''}')?.group(1) ?? '');
      if (!mounted) return;
      Native.say(context, 'Saved');
      Navigator.of(context).pop('saved');
      if (widget.id == null && id != null) Native.push(CompanyPage(id));
    });
  }

  Future<void> _delete() async {
    if (!await sure(context, 'Delete this company?', 'Delete', text: 'Your job posts will stay.')) return;
    submit(() async { await _send('company_delete', {'id': '${widget.id}'}); if (mounted) { Native.say(context, 'Deleted'); Navigator.of(context).pop('gone'); } });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text(widget.id == null ? 'Add a company' : 'Edit company'), actions: [if (widget.id != null && j != null) IconButton(tooltip: 'Delete company', onPressed: sending ? null : _delete, icon: const Icon(Icons.delete_outline))]),
        bottomNavigationBar: j == null ? null : save('Save', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [_box(context, [const SizedBox(height: 4), for (final n in asks.keys) q(n)])]),
      );
}

/// The member's job alerts: told when a new job fits.
class JobAlertsPage extends StatefulWidget {
  final Map<String, String> fill;
  const JobAlertsPage({super.key, this.fill = const {}});
  @override
  State<JobAlertsPage> createState() => _JobAlertsPageState();
}

class _JobAlertsPageState extends State<JobAlertsPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('alerts');
  @override
  void got() {
    final o = _map(j!['opts']);
    String v(String k) => widget.fill[k] ?? '';
    ask('query', 'text', 'Job or word (optional)', v: v('query'), max: 80, hint: 'Cashier');
    ask('category_id', 'pick', 'Category', v: v('category_id'), opts: [['', 'All categories'], ..._opts(j!['cats'])]);
    ask('place', 'text', 'City or province (optional)', v: v('place'), max: 80);
    ask('type', 'pick', 'Job type', v: v('type'), opts: [['', 'Any'], ..._opts(o['type'])]);
    ask('setup', 'pick', 'Work setup', v: v('setup'), opts: [['', 'Any'], ..._opts(o['setup'])]);
  }

  Future<void> _change(String act, Map<String, String> body, String said) => submit(() async {
        final a = await _send(act, body);
        // a refusal comes as words alone, a change comes with the new list
        if (a['template'] == null && '${a['message'] ?? ''}'.isNotEmpty) throw GkError('${a['message']}');
        await load();
        if (mounted) Native.say(context, said);
      });

  @override
  Widget build(BuildContext context) {
    final l = _maps(j?['items']);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Job alerts')),
      body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Get a notification when a new job fits.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        if (l.isNotEmpty) _box(context, [Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _title('My alerts')), for (final x in l) ListTile(leading: const Icon(Icons.notifications_active_outlined), title: Text('${x['text']}'), trailing: IconButton(tooltip: 'Remove ${x['text']}', icon: const Icon(Icons.close), onPressed: sending ? null : () => _change('alert_delete', {'id': '${x['id']}'}, 'The alert was removed.')))], pad: const EdgeInsets.symmetric(vertical: 6)),
        _box(context, [_title('New alert'), const SizedBox(height: 6), for (final n in asks.keys) q(n), SizedBox(width: double.infinity, height: 46, child: FilledButton(onPressed: sending ? null : () => _change('alert_save', {for (final n in asks.keys) n: val(n)}, 'The alert is on.'), child: sending ? _busyRing(20) : const Text('Turn on this alert')))]),
      ]),
    );
  }
}
