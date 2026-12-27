import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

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
import 'video.dart';
import 'widgets.dart';
import 'share_out.dart';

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

const _stepColors = {'new': Color(0xFF1D4ED8), 'confirmed': _green, 'finished': Color(0xFF7C3AED), 'declined': _grey};
const _gold = Color(0xFFB45309);

/// Five stars with the average and how many reviews.
class _Stars extends StatelessWidget {
  final num avg;
  final int? n;
  final double size;
  const _Stars(this.avg, {this.n, this.size = 16});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$avg of 5 stars${n == null ? '' : ', $n reviews'}',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 5; i++) Icon(i <= avg.round() ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: Look.on(context, _gold)),
          if (n != null) Flexible(child: Text(' ${avg.toStringAsFixed(1)} ($n)', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: size * .8, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        ]),
      );
}

class _Logo extends StatelessWidget {
  final String url;
  final double size;
  const _Logo(this.url, this.size);
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(size / 4.5), color: Look.on(context, _navy).withValues(alpha: .1), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
        child: url.startsWith('http') ? Pic(url, height: size, parts: 5) : Icon(Icons.apartment, size: size * .5, color: Look.on(context, _navy)),
      );
}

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

const _payColors = {'due': _gold, 'part': _gold, 'sent': Color(0xFF1D4ED8), 'paid': _green, 'returned': _grey, 'wait': _grey, 'off': _grey};

/// What is left to pay of one enrollment, and the button to its payments.
class _PayLine extends StatelessWidget {
  final Json a;
  final bool teacher;
  final VoidCallback changed;
  const _PayLine(this.a, this.changed, {this.teacher = false});
  @override
  Widget build(BuildContext context) {
    final p = _map(a['pay']);
    if (p.isEmpty) return const SizedBox.shrink();
    final go = teacher ? p['key'] == 'sent' : p['can'] == true;
    void open() => Native.push(CoursePayPage(_n(a['id']))).then((_) => changed());
    final t = Text(teacher ? (go ? 'Check payment' : 'Payment') : (go ? 'Pay' : 'Payment'));
    return Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [
      Icon(Icons.receipt_long_outlined, size: 18, color: Look.on(context, _payColors[p['key']] ?? _navy)),
      const SizedBox(width: 7),
      Expanded(child: Text('${p['label']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w700, color: Look.on(context, _payColors[p['key']] ?? _navy)))),
      const SizedBox(width: 8),
      go ? FilledButton(onPressed: open, child: t) : OutlinedButton(onPressed: open, child: t),
    ]));
  }
}

/// The certificate of one enrollment: open it, or what it waits for. The teacher gives it from here.
class _CertLine extends StatelessWidget {
  final Json a;
  final bool teacher;
  final VoidCallback changed;
  const _CertLine(this.a, this.changed, {this.teacher = false});
  @override
  Widget build(BuildContext context) {
    final x = _map(a['cert']), given = x['key'] == 'given';
    if (x.isEmpty) return const SizedBox.shrink();
    final color = Look.on(context, given ? _green : _gold);
    void open() => Native.push(teacher ? CertFormPage(_n(a['id'])) : CertificatePage('${x['code']}')).then((_) => changed());
    final t = Text(given || !teacher ? 'Certificate' : 'Give');
    return Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [
      Icon(Icons.workspace_premium_outlined, size: 18, color: color),
      const SizedBox(width: 7),
      Expanded(child: Text('${x['label']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w700, color: color))),
      if (teacher || given) ...[const SizedBox(width: 8), teacher ? OutlinedButton(onPressed: open, child: t) : FilledButton(onPressed: open, child: t)],
    ]));
  }
}

/// The newest message of the teacher, and the way to all of them.
class _NoticeLine extends StatelessWidget {
  final Json x, a;
  final VoidCallback changed;
  const _NoticeLine(this.x, this.a, this.changed);
  @override
  Widget build(BuildContext context) => _n(a['notices']) == 0 ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 10), child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Native.push(NoticesPage(x['id'] as int)).then((_) => changed()),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.campaign_outlined, size: 21, color: Look.on(context, _navy)),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${a['notice']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.4)),
            Text('Messages from the teacher (${a['notices']})', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Look.on(context, _navy))),
          ])),
          const Icon(Icons.chevron_right, size: 20),
        ])),
      ));
}

String _lessonsText(int n) => '$n online lesson${n == 1 ? '' : 's'}';

/// How many lessons the member finished, and the button to go on.
class _LessonLine extends StatelessWidget {
  final Json x, a;
  final VoidCallback changed;
  const _LessonLine(this.x, this.a, this.changed);
  @override
  Widget build(BuildContext context) {
    final n = _n(x['lessons']), done = _n(a['done']);
    if (n == 0 || (a['status'] != 'confirmed' && a['status'] != 'finished')) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [
      Expanded(child: _Bar(done, n)),
      const SizedBox(width: 12),
      FilledButton(onPressed: () => Native.push(LessonsPage(x['id'] as int)).then((_) => changed()), child: Text(done == 0 ? 'Start' : done < n ? 'Continue' : 'Lessons')),
    ]));
  }
}

class _Bar extends StatelessWidget {
  final int done, of;
  const _Bar(this.done, this.of);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: of == 0 ? 0 : (done / of).clamp(0, 1).toDouble(), minHeight: 8, color: Look.on(context, _green), backgroundColor: Theme.of(context).colorScheme.outlineVariant)),
        const SizedBox(height: 5),
        Text('$done of $of lessons finished', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]);
}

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
              if (_n(x['reviews']) > 0) Padding(padding: const EdgeInsets.only(bottom: 4), child: _Stars(x['stars'] as num, n: _n(x['reviews']))),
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
            if (_n(x['lessons']) > 0) _Tag(_lessonsText(_n(x['lessons'])), _navy),
            for (final k in const ['mode', 'level']) if ('${x[k]}'.isNotEmpty) _Tag('${x[k]}', _navy),
          ]),
          if (app != null) ...[
            const Divider(height: 22),
            if (enrolled) ...[
              _MyStep(app),
              _NoticeLine(x, app, changed),
              _LessonLine(x, app, changed),
              _PayLine(app, changed),
              _CertLine(app, changed),
              if (x['can_review'] == true) Padding(padding: const EdgeInsets.only(top: 10), child: SizedBox(width: double.infinity, child: FilledButton.tonalIcon(onPressed: () => Native.push(ReviewsPage(x['id'] as int)).then((_) => changed()), icon: const Icon(Icons.star_outline, size: 20), label: Text(x['reviewed'] == true ? 'My review' : 'Leave a review')))),
            ] else Row(children: [Flexible(child: _step(app)), const SizedBox(width: 8), const Text('Your enrollment', style: TextStyle(fontSize: 12.5))]),
          ],
          if (manage) ...[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
              onPressed: _n(x['people']) == 0 ? null : () => Native.push(EnrolleesPage(x['id'] as int)).then((_) => changed()),
              icon: const Icon(Icons.groups_outlined, size: 20),
              label: FittedBox(fit: BoxFit.scaleDown, child: Text(_n(x['people']) == 0 ? 'No enrollees yet' : '${count(_n(x['people']))} enrollee${_n(x['people']) == 1 ? '' : 's'}${_n(x['fresh']) > 0 ? ' · ${_n(x['fresh'])} new' : ''}')),
            )),
            if (_n(x['people']) > 0) SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => Native.push(NoticesPage(x['id'] as int)).then((_) => changed()), icon: const Icon(Icons.campaign_outlined, size: 20), label: const Text('Message all enrollees'))),
            SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => Native.push(CourseFormPage(copy: x['id'] as int)).then((_) => changed()), icon: const Icon(Icons.copy_outlined, size: 18), label: const Text('Copy this course'))),
            SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => Native.push(LessonsPage(x['id'] as int)).then((_) => changed()), icon: const Icon(Icons.play_circle_outline, size: 19), label: Text(_n(x['lessons']) == 0 ? 'Add online lessons' : 'Lessons (${x['lessons']})'))),
            if (x['pays'] == true) SizedBox(width: double.infinity, child: TextButton.icon(onPressed: () => Native.push(CoursePaymentsPage(x['id'] as int)).then((_) => changed()), icon: const Icon(Icons.receipt_long_outlined, size: 19), label: Text(_n(x['pay_new']) > 0 ? 'Payments (${x['pay_new']} to check)' : 'Payments'))),
          ] else if (!enrolled) Padding(padding: const EdgeInsets.only(top: 9), child: Text(_foot, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
        ]),
      ))),
    );
  }
}

class _CenterRow extends StatelessWidget {
  final Json x;
  final VoidCallback? changed;
  const _CenterRow(this.x, {this.changed});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        clipBehavior: Clip.antiAlias,
        decoration: Look.card(context),
        child: Material(type: MaterialType.transparency, child: InkWell(onTap: () => Native.push(CenterPage(x['id'] as int)).then((_) => changed?.call()), child: Padding(padding: const EdgeInsets.all(13), child: Row(children: [
          _Logo('${x['logo']}', 54),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w700)),
            if (_n(x['reviews']) > 0) Padding(padding: const EdgeInsets.only(top: 3), child: _Stars(x['stars'] as num, n: _n(x['reviews']))),
            Text(['${x['field']}', '${x['place']}'].where((t) => t.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
          const SizedBox(width: 8),
          _n(x['courses']) == 0 ? const Icon(Icons.chevron_right) : _Tag('${_n(x['courses'])} open', _green),
        ])))),
      );
}

/// Courses: discover, training centers, my enrollments and my courses.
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
      query: switch (_tab) { 1 => {'t': 'centers'}, 2 => {'t': 'list', 'view': 'enrolled'}, 3 => {'t': 'list', 'view': 'manage'}, _ => {'t': 'list', ..._f, if (_words.isNotEmpty) 'query': _words} },
      saveAs: _tab == 0 && _find ? null : 'courses2_$_tab',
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

  void _alerts() => Native.push(CourseAlertsPage(fill: {'query': _words, for (final k in const ['category_id', 'place', 'mode', 'level']) if (_f[k] != null) k: _f[k]!, if (_f['tab'] == 'online' && _f['mode'] == null) 'mode': 'online', if (_f['tab'] == 'beginner' && _f['level'] == null) 'level': 'beginner', if (_f['tab'] == 'free') 'free': '1'})).then((_) { if (mounted) _data.refresh(); });
  Future<void> _newCenter() async { await Native.push(const CenterFormPage()); if (mounted) _data.refresh(); }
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
        1 => Nothing(icon: Icons.apartment, title: 'No training centers yet', text: 'Add yours with its logo, and show it on your courses.', button: _can ? 'Add a training center' : null, onTap: _newCenter),
        2 => Nothing(icon: Icons.school_outlined, title: 'You have not enrolled in a course yet', button: 'See the latest courses', onTap: () { _tab = 0; _again(); }),
        3 => Nothing(icon: Icons.menu_book_outlined, title: 'You have no course yet', text: 'Post one and receive enrollments here.', button: _can ? 'Post a course' : null, onTap: _new),
        _ when _data.first['no_place'] == true => Nothing(icon: Icons.near_me_outlined, title: 'Turn on your location to see courses near you', text: 'Your exact location is never shown to other members.', button: 'Use my location', onTap: _here),
        _ when _find => Nothing(icon: Icons.search_off, title: 'No courses here yet', text: 'Try another word or fewer filters, or get told when there is one.', button: 'Tell me when there is one', onTap: _alerts),
        _ => const Nothing(icon: Icons.school_outlined, title: 'No courses yet', text: 'Be the first to post one.'),
      };

  List<Widget> _head(BuildContext context) {
    if (_tab == 3) {
      final l = _maps(_data.first['centers']);
      return [
        headline('My training centers', all: _can ? 'Add' : null, onAll: _newCenter),
        for (final x in l) _CenterRow(x, changed: _data.refresh),
        if (_data.loaded && l.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 4), child: Text('Add your training center with its logo, and show it on your courses.', style: TextStyle(fontSize: 13.5, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        headline('My courses'),
      ];
    }
    if (_tab != 0) return [const SizedBox(height: 10)];
    final cats = _maps(_top['cats']), cat = _f['category_id'] ?? '', total = _n(_data.first['total']);
    return [
      _hero(context),
      Pills([for (final (k, t) in _quick) (t, (_f['tab'] ?? '') == k, () => _put('tab', k))]),
      if (cats.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 2), child: Row(children: [Expanded(child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, alignment: Alignment.centerLeft),
        onPressed: () async { final v = await chooseOne(context, 'Category', [['', 'All categories'], for (final x in cats) ['${x['id']}', '${x['name']}${_n(x['count']) > 0 ? ' (${x['count']})' : ''}']], cat); if (v != null && v != cat) _put('category_id', v); },
        icon: const Icon(Icons.grid_view, size: 18),
        label: Text(cat.isEmpty ? 'All categories' : '${cats.where((x) => '${x['id']}' == cat).firstOrNull?['name'] ?? 'Category'}', maxLines: 1, overflow: TextOverflow.ellipsis),
      )), const SizedBox(width: 8), OutlinedButton.icon(style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface), onPressed: _alerts, icon: Icon(_n(_top['alerts']) > 0 ? Icons.notifications_active : Icons.notifications_none, size: 19), label: const Text('Alerts'))])),
      headline('${_find ? 'Results' : 'Latest courses'}${_data.loaded && total > 0 ? ' ($total)' : ''}', all: _find ? 'Clear' : null, onAll: _clear),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Courses')),
        floatingActionButton: _tab == 2 || (_tab == 1 && !_can) ? null : FloatingActionButton.extended(onPressed: _tab == 1 ? _newCenter : _new, icon: const Icon(Icons.add), label: Text(_tab == 1 ? 'Add a center' : 'Post a course')),
        body: Column(children: [
          TopTabs(const [('Discover', 0), ('Centers', 0), ('Enrolled', 0), ('Mine', 0)], _tab, (i) { if (i == _tab) return; _tab = i; _again(); }),
          Expanded(child: PagedList(
            _data,
            key: ObjectKey(_data),
            empty: '',
            header: ListenableBuilder(listenable: _data, builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._head(context),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) _none(),
            ])),
            item: (_, x, __) => _tab == 1 ? _CenterRow(x, changed: _data.refresh) : _CourseCard(x, () { if (mounted && _tab != 0) _data.refresh(); }, key: ValueKey('c${x['id']}'), manage: _tab == 3, enrolled: _tab == 2),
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
  void _reviews() => Native.push(ReviewsPage(widget.id)).then((_) { if (mounted) load(); });
  void _lessons() => Native.push(LessonsPage(widget.id)).then((_) { if (mounted) load(); });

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
      case 'copy': await Native.push(CourseFormPage(copy: widget.id)); if (mounted) load();
      case 'pays': await Native.push(CoursePaymentsPage(widget.id)); if (mounted) load();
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
        if (j != null && '${x['url'] ?? ''}'.isNotEmpty) IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => shareLink(context, '${x['url']}', title: '${x['title'] ?? ''}')),
        if (j != null) IconButton(tooltip: x['saved'] == true ? 'Remove from saved' : 'Save course', icon: Icon(x['saved'] == true ? Icons.bookmark : Icons.bookmark_border), onPressed: _busy ? null : () => _do(x['saved'] == true ? 'unsave_post' : 'save_post', x['saved'] == true ? 'Removed from saved' : 'Saved')),
        if (j != null) PopupMenuButton<String>(tooltip: 'More', onSelected: _menu, itemBuilder: (_) => [
          if (mine) const PopupMenuItem(value: 'edit', child: Text('Edit course')),
          if (mine) const PopupMenuItem(value: 'copy', child: Text('Copy this course')),
          if (x['pays'] == true) const PopupMenuItem(value: 'pays', child: Text('Payments')),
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
          InkWell(onTap: _n(x['center_id']) == 0 ? null : () => Native.push(CenterPage(_n(x['center_id']))), child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
            if ('${x['logo']}'.startsWith('http')) ...[_Logo('${x['logo']}', 30), const SizedBox(width: 9)],
            Expanded(child: Text('${x['by']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _n(x['center_id']) == 0 ? c.onSurfaceVariant : c.primary))),
          ]))),
          const SizedBox(height: 10),
          Text('${x['fee']}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            state.isEmpty ? const _Tag('Open for enrollment', _green, full: true) : _Tag(state, _grey, full: true),
            if (x['certificate'] == true) const _Tag('With certificate', _green),
            if (_n(x['lessons']) > 0) _Tag(_lessonsText(_n(x['lessons'])), _navy),
            _Tag('Posted ${ago(x['ago'])}', _navy),
          ]),
        ]),
        if (x['sample'] == true) _box(context, [Text('This is a sample that shows how a course looks. It is not a real class, so you cannot enroll.', style: TextStyle(fontSize: 13.5, height: 1.4, color: Look.on(context, const Color(0xFF92400E))))], pad: const EdgeInsets.all(13)),
        if (app != null) _box(context, [_title('Your enrollment'), _MyStep(app), _NoticeLine(x, app, () { if (mounted) load(); }), _LessonLine(x, app, () { if (mounted) load(); }), _PayLine(app, () { if (mounted) load(); }), _CertLine(app, () { if (mounted) load(); }), if (x['can_review'] == true) Padding(padding: const EdgeInsets.only(top: 12), child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _reviews, icon: const Icon(Icons.star_outline, size: 20), label: Text(x['reviewed'] == true ? 'My review' : 'Leave a review'))))]),
        _box(context, [
          _title('Details'),
          for (final f in _opts(x['facts'])) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: Text('${f[0]}', style: TextStyle(color: c.onSurfaceVariant))), Expanded(flex: 6, child: Text('${f[1]}', style: const TextStyle(fontWeight: FontWeight.w600)))])),
        ]),
        for (final (k, t) in const [('text', 'About the course'), ('learn', 'What you will learn'), ('needs', 'What to bring or know first')])
          if ('${x[k]}'.isNotEmpty) _box(context, [_title(t), SelectableText('${x[k]}', style: const TextStyle(fontSize: 15, height: 1.5))]),
        if (_n(x['lessons']) > 0 || mine) _box(context, [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _title(_n(x['lessons']) == 0 ? 'Online lessons' : 'Online lessons (${x['lessons']})')),
          if (_n(x['lessons']) == 0) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text('Add videos, files or text. Enrollees open them at their own time.', style: TextStyle(fontSize: 13.5, height: 1.4))),
          for (final l in _maps(x['titles'])) ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16), leading: Icon(l['free'] == true || mine || app != null ? (l['video'] == true ? Icons.play_circle_outline : Icons.menu_book_outlined) : Icons.lock_outline, size: 21), title: Text('${l['title']}', style: const TextStyle(fontSize: 14.5)), subtitle: l['free'] == true && app == null && !mine ? const Text('Free to open') : null, onTap: l['free'] == true ? () => Native.push(LessonPage(_n(l['id']))) : _lessons),
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 6), child: SizedBox(width: double.infinity, child: OutlinedButton(onPressed: _lessons, child: Text(mine ? (_n(x['lessons']) == 0 ? 'Add online lessons' : 'Manage lessons') : 'See the lessons')))),
        ], pad: const EdgeInsets.symmetric(vertical: 6)),
        _box(context, [
          ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14), leading: const Icon(Icons.star_outline), title: Text(_n(x['reviews']) == 0 ? 'No reviews yet' : 'Reviews (${x['reviews']})'), subtitle: _n(x['reviews']) == 0 ? const Text('Members who finish the course can leave one.') : Align(alignment: Alignment.centerLeft, child: _Stars(x['stars'] as num, n: _n(x['reviews']))), trailing: const Icon(Icons.chevron_right), onTap: _reviews),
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
            if (j!['free'] != true) const Padding(padding: EdgeInsets.only(top: 4), child: Text('You do not pay yet. After your slot is confirmed, you will see how to pay the teacher and can send your receipt.', style: TextStyle(fontSize: 13, height: 1.4))),
          ]),
          _box(context, [_title('Your information'), const SizedBox(height: 6), for (final n in const ['name', 'location', 'phone', 'email']) q(n)]),
        ]),
      );
}

/// A new course, or a change to one. Only the parts with * are needed.
class CourseFormPage extends StatefulWidget {
  /// [copy] = an earlier course: the form opens with all of it but the dates, and its lessons come along.
  final int? id, copy;
  const CourseFormPage({super.key, this.id, this.copy});
  @override
  State<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends State<CourseFormPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('form', {if (widget.id != null) 'id': '${widget.id}', if (widget.copy != null) 'copy': '${widget.copy}'});

  bool get _iphone => StoreRules.iphone;
  String get _cost => '${j?['cost'] ?? ''}';
  List get _at => widget.copy == null ? const [] : j?['place'] as List? ?? const [];

  @override
  void got() {
    if (j!['web'] == true) { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) { Navigator.of(context).pop(); Native.openWeb('${AppConfig.site}/courses'); } }); return; }
    final now = _map(j!['now']), o = _map(j!['opts']);
    String v(String k) => '${now[k] ?? ''}';
    ask('title', 'text', 'Course title', v: v('title'), req: true, max: 100, hint: 'Basic baking, computer repair');
    ask('category', 'pick', 'Category', v: v('category'), req: true, opts: _opts(j!['cats']));
    ask('mode', 'pick', 'How it is held', v: v('mode'), req: true, opts: _opts(o['mode']));
    ask('location', 'text', 'Location', v: v('location'), req: true, max: 100, hint: 'City, province');
    ask('center_id', 'pick', 'Training center', v: v('center_id'), opts: [..._opts(j!['centers']), ['', 'Another name']]);
    ask('provider', 'text', 'Training center or teacher', v: v('provider'), max: 100);
    ask('is_free', 'yes', 'This course is free', v: v('is_free') == '1');
    ask('fees', 'number', 'Course fee', v: v('fees'), req: true, hint: '1500');
    ask('fees_currency', 'pick', 'Currency', v: v('fees_currency'), opts: _opts(j!['currencies']));
    ask('pay_info', 'long', 'How to pay you', v: v('pay_info'), max: 500, hint: 'GCash 0900 000 0000, name on the account', help: 'Only confirmed enrollees see this. They pay you directly and send the receipt here.');
    ask('pay_qr', 'upload', 'QR code (optional)', v: v('pay_qr'), more: const {'handle': 'x-image'});
    ask('start_date', 'date', 'Start date', v: v('start_date'), help: 'Leave empty if they can start anytime.');
    ask('end_date', 'date', 'End date', v: v('end_date'));
    ask('schedule', 'text', 'Schedule', v: v('schedule'), max: 120, hint: 'Saturdays, 9am to 12nn');
    ask('description', 'long', 'About the course', v: v('description'), req: true, max: 3000, hint: 'What is the course about, and who is it for?');
    ask('level', 'pick', 'Level', v: v('level'), opts: [['', 'Any'], ..._opts(o['level'])]);
    ask('slots', 'number', 'Slots', v: v('slots'), help: 'The course closes by itself when this many are confirmed.');
    ask('enroll_until', 'date', 'Last day to enroll', v: v('enroll_until'), help: 'If empty, enrollment ends on the start date.');
    ask('certificate', 'yes', 'They get a certificate', v: v('certificate') == '1');
    ask('cert_hours', 'number', 'Hours of training (optional)', v: v('cert_hours'));
    ask('cert_signer', 'text', 'Teacher who signs', v: v('cert_signer'), max: 100, help: 'If empty, your name is used.');
    ask('cert_sign', 'upload', 'Signature on white paper (optional)', v: v('cert_sign'), more: const {'handle': 'x-image'});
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
      'cert_hours': val('cert_hours').isNotEmpty && (int.tryParse(val('cert_hours')) ?? 0) < 1 ? 'Enter the hours as a whole number' : null,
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
      final body = {for (final n in asks.keys) if (n != 'is_free' && n != 'certificate') n: val(n), if (online) 'location': '', if (free) 'is_free': '1', if (asks['certificate']!['v'] == true) 'certificate': '1', if (widget.copy != null) 'copy_from': '${widget.copy}', if (_at.length == 2 && '${_at[0]}'.isNotEmpty) ...{'handle': '${_at[0]}', 'id': '${_at[1]}'}};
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

  Widget _dates(BuildContext context) => _box(context, [_title('Schedule'), const SizedBox(height: 6), for (final n in const ['start_date', 'end_date', 'schedule']) q(n)]);

  @override
  Widget build(BuildContext context) {
    final ready = j != null && asks.isNotEmpty, free = asks['is_free']?['v'] == true;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(widget.copy != null ? 'Copy this course' : widget.id == null ? 'Post a course' : 'Edit course')),
      bottomNavigationBar: ready ? save(widget.id == null ? 'Publish' : 'Save', _go) : null,
      body: !ready ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        if (widget.copy != null) _box(context, [
          const Text('Set the new dates, then publish.', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Everything else is already filled in.${_n(j!['lessons']) == 0 ? '' : ' ${j!['lessons']} lesson${_n(j!['lessons']) == 1 ? ' comes' : 's come'} along with the quizzes.'} The enrollees and payments of the old course stay there.', style: const TextStyle(fontSize: 13.5, height: 1.45))),
        ], pad: const EdgeInsets.all(13)),
        if (widget.copy != null) _dates(context),
        if (_cost.isNotEmpty) _box(context, [_info(context, Icons.account_balance_wallet_outlined, 'Posting a course costs $_cost, taken from your wallet. You have ${j!['balance']}.', lines: 4)], pad: const EdgeInsets.all(13)),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Only the parts with * are needed.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        _box(context, [_title('The course'), const SizedBox(height: 6), for (final n in const ['title', 'category', 'mode']) q(n), if (val('mode') != 'online') q('location'), if ((asks['center_id']!['opts'] as List).length > 1) q('center_id'), if (val('center_id').isEmpty) q('provider')]),
        _box(context, [_title('Fee'), const SizedBox(height: 6), if (!free) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: q('fees')), const SizedBox(width: 10), Expanded(child: q('fees_currency'))]), q('is_free'), if (!free) ...[q('pay_info'), q('pay_qr')]]),
        if (widget.copy == null) _dates(context),
        _box(context, [_title('Description'), const SizedBox(height: 6), q('description')]),
        _box(context, [Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
          maintainState: true,
          initiallyExpanded: widget.id != null || widget.copy != null,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          title: const Text('More details', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
          subtitle: const Text('Level, slots, certificate, lessons, photo', style: TextStyle(fontSize: 12.5)),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in const ['level', 'slots', 'enroll_until', 'certificate']) q(n),
            if (asks['certificate']!['v'] == true) ...[
              const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('A PDF with a QR code that anyone can check on GoKonek. You give it to those who finish.', style: TextStyle(fontSize: 13, height: 1.4))),
              for (final n in const ['cert_hours', 'cert_signer', 'cert_sign']) q(n),
            ],
            for (final n in const ['outcomes', 'requirements', 'cover_image']) q(n),
          ],
        ))], pad: EdgeInsets.zero),
      ]),
    );
  }
}

/// Who enrolled in a course; the owner confirms, declines or marks as finished.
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

  bool _busy = false;
  Future<void> _all() async {
    final n = _n(_data.first['certs']);
    if (!await sure(context, 'Give a certificate to $n enrollee${n == 1 ? '' : 's'}?', 'Give', text: 'Each one is notified and can download the PDF.') || !mounted) return;
    setState(() => _busy = true);
    try { final r = await _send('cert_all', {'post_id': '${widget.id}'}); if (mounted) Native.say(context, '${_n(r['n'])} certificate${_n(r['n']) == 1 ? '' : 's'} given.'); await _data.refresh(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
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
      if ('${a['lessons'] ?? ''}'.isNotEmpty) _info(context, Icons.play_circle_outline, '${a['lessons']}'),
      if ('${a['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Your message: ${a['note']}', style: grey)),
      _PayLine(a, () { if (mounted) _data.refresh(); }, teacher: true),
      _CertLine(a, () { if (mounted) _data.refresh(); }, teacher: true),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: FilledButton(onPressed: () => _set(x), child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Change status')))),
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
              if (_n(f['total']) > 0) Padding(padding: const EdgeInsets.fromLTRB(10, 2, 10, 10), child: OutlinedButton.icon(onPressed: () => Native.push(NoticesPage(widget.id)), icon: const Icon(Icons.campaign_outlined, size: 20), label: const Text('Message all enrollees'))),
              if (_n(f['certs']) > 0) _box(context, [
                Text('${f['certs']} finished without a certificate yet', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Padding(padding: EdgeInsets.only(top: 3, bottom: 10), child: Text('Give it only to those who completed the class.', style: TextStyle(fontSize: 13.5, height: 1.4))),
                SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _busy ? null : _all, icon: const Icon(Icons.workspace_premium_outlined, size: 20), label: Text('Give to all (${f['certs']})'))),
              ]),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: Icons.groups_outlined, title: _s.isEmpty ? 'No enrollees yet' : 'No enrollees in this step'),
            ]);
          }),
          item: (c, x, _) => _one(c, x),
        ),
      );
}

/// Moves one enrollee to another step, with a message.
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
  bool get _over => _a['status'] == 'finished';
  late final Json _note = {'n': 'note', 'type': 'long', 'label': 'Message (optional)', 'v': '${_a['note'] ?? ''}', 'max': 500, 'hint': 'Where to go, what to bring, class link'};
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
          Wrap(spacing: 8, children: [for (final s in widget.steps) ChoiceChip(label: Text('${s[1]}'), selected: _s == '${s[0]}', onSelected: _over ? null : (_) => setState(() => _s = '${s[0]}'))]),
          const SizedBox(height: 12),
          if (_s != 'new') Question(_note, key: const ValueKey('note')),
          if (_why != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_why!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          FilledButton(onPressed: _busy ? null : _go, child: Padding(padding: const EdgeInsets.all(11), child: _busy ? _busyRing(20) : Text(_s == 'new' ? 'Save' : 'Save and notify'))),
        ])),
      ));
}

/// The reviews of a course. Only members who finished it can leave one; the teacher can answer.
class ReviewsPage extends StatefulWidget {
  final int id;
  const ReviewsPage(this.id, {super.key});
  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  late final _data = Paged('courses', query: {'t': 'reviews', 'id': '${widget.id}'}, onFirst: _first)..start();
  final _text = TextEditingController();
  int _stars = 0;
  bool _filled = false, _busy = false;

  void _first(Json j) {
    final m = _map(j['my']);
    if (_filled || m.isEmpty) return;
    _filled = true;
    _stars = _n(m['stars']);
    _text.text = '${m['text']}';
  }

  @override
  void dispose() { _data.dispose(); _text.dispose(); super.dispose(); }

  Future<void> _do(String act, Map<String, String> body, String said) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _send(act, body);
      if (!mounted) return;
      Native.say(context, said);
      await _data.refresh();
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  void _save() {
    FocusScope.of(context).unfocus();
    if (_stars == 0) return Native.say(context, 'Choose from 1 to 5 stars');
    _do('review_save', {'post_id': '${widget.id}', 'rating': '$_stars', 'text': _text.text.trim()}, 'Saved. Thank you for your review.');
  }

  Future<void> _reply(Json x) async {
    final t = await askText(context, 'Reply', text: '${x['reply']}', max: 1000);
    if (t != null && mounted) _do('review_reply', {'id': '${x['id']}', 'text': t.trim()}, 'Saved');
  }

  Future<void> _delete(Json x) async {
    if (!await sure(context, 'Delete this review?', 'Delete')) return;
    if (x['mine'] == true) { _stars = 0; _text.clear(); _filled = false; }
    _do('review_delete', {'id': '${x['id']}'}, 'The review was deleted.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Reviews')),
        body: PagedList(
          _data,
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (context, _) {
            final f = _data.first, can = f['can'] == true, total = _n(f['total']);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (f.isNotEmpty) _box(context, [
                Text('${f['title'] ?? ''}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
                if (total > 0) Padding(padding: const EdgeInsets.only(top: 8), child: _Stars(f['stars'] as num, n: total, size: 22)),
              ]),
              if (can) _box(context, [
                _title(_map(f['my']).isEmpty ? 'How was the course?' : 'My review'),
                Row(children: [for (var i = 1; i <= 5; i++) IconButton(tooltip: '$i star${i == 1 ? '' : 's'}', isSelected: i <= _stars, padding: const EdgeInsets.all(4), onPressed: () => setState(() => _stars = i), icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 34, color: Look.on(context, _gold)))]),
                const SizedBox(height: 8),
                TextField(controller: _text, minLines: 2, maxLines: 6, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'What did you learn, and how was the teacher? (optional)', counterText: '')),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, height: 46, child: FilledButton(onPressed: _busy ? null : _save, child: _busy ? _busyRing(20) : Text(_map(f['my']).isEmpty ? 'Post review' : 'Save'))),
              ]),
              if (_data.loaded && _data.items.isEmpty && !_data.busy && !can) const Nothing(icon: Icons.star_outline, title: 'No reviews yet', text: 'Members who finish the course can leave one.'),
            ]);
          }),
          item: (_, x, __) => _ReviewCard(x, reply: x['can_reply'] == true ? () => _reply(x) : null, delete: x['can_delete'] == true ? () => _delete(x) : null),
        ),
      );
}

class _ReviewCard extends StatelessWidget {
  final Json x;
  final bool course;
  final VoidCallback? reply, delete;
  const _ReviewCard(this.x, {this.course = false, this.reply, this.delete});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return _box(context, [
      Row(children: [
        InkWell(onTap: () => Native.open('${x['profile']}'), child: Avatar('${x['avatar']}', 19)),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(onTap: () => Native.open('${x['profile']}'), child: NameLine(x)),
          Row(children: [_Stars(x['stars'] as num), const SizedBox(width: 7), Flexible(child: Text(ago(x['ago']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)))]),
        ])),
      ]),
      if (course) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${x['course']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.onSurfaceVariant))),
      if ('${x['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${x['text']}', style: const TextStyle(fontSize: 14.5, height: 1.45))),
      if ('${x['reply']}'.isNotEmpty) Container(width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)), child: Text.rich(TextSpan(text: 'Reply of the teacher\n', style: const TextStyle(fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w700), children: [TextSpan(text: '${x['reply']}', style: const TextStyle(fontWeight: FontWeight.w400))]))),
      if (reply != null || delete != null) Wrap(children: [
        if (reply != null) TextButton(onPressed: reply, child: Text('${x['reply']}'.isEmpty ? 'Reply' : 'Edit reply')),
        if (delete != null) TextButton(onPressed: delete, child: const Text('Delete')),
      ]),
    ]);
  }
}

/// A training center with its open courses and latest reviews.
class CenterPage extends StatefulWidget {
  final int id;
  const CenterPage(this.id, {super.key});
  @override
  State<CenterPage> createState() => _CenterPageState();
}

class _CenterPageState extends State<CenterPage> with _Load {
  late final _data = Paged('courses', query: {'t': 'list', 'center': '${widget.id}'})..start();
  @override
  Future<Json> read() => _get('center', {'id': '${widget.id}'});
  @override
  void dispose() { _data.dispose(); super.dispose(); }

  Future<void> _edit() async {
    final r = await Native.push<String>(CenterFormPage(id: widget.id));
    if (!mounted || r == null) return;
    if (r == 'gone') return Navigator.of(context).pop();
    load();
    _data.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, x = _map(j?['center']), latest = _maps(x['latest']);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Training center'), actions: [if (x['mine'] == true) TextButton.icon(onPressed: _edit, icon: const Icon(Icons.edit_outlined, size: 19), label: const Text('Edit'))]),
      body: j == null ? wait() : PagedList(
        _data,
        empty: '',
        header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            clipBehavior: Clip.antiAlias,
            decoration: Look.card(context),
            child: Stack(children: [
              Container(height: 74, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0B4A94), Color(0xFF0A78CF), Color(0xFF1B8FE0)]))),
              Padding(padding: const EdgeInsets.fromLTRB(16, 36, 16, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.surface, width: 3)), child: _Logo('${x['logo']}', 72)),
                const SizedBox(height: 10),
                Text('${x['name']}', style: const TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w800)),
                if (_n(x['reviews']) > 0) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: _Stars(x['stars'] as num, n: _n(x['reviews']), size: 19)),
                for (final (i, k) in const [(Icons.sell_outlined, 'field'), (Icons.place_outlined, 'place')]) if ('${x[k]}'.isNotEmpty) _info(context, i, '${x[k]}'),
                if ('${x['site']}'.isNotEmpty) _info(context, Icons.language, '${x['site_text']}', onTap: () => Native.open('${x['site']}')),
                if (x['message'] == true) Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => Native.push(ChatPage(to: _n(x['uid']), name: '${x['by']}')), icon: const Icon(Icons.chat_bubble_outline, size: 19), label: const Text('Message')))),
              ])),
            ]),
          ),
          _box(context, [
            if ('${x['about']}'.isNotEmpty) ...[_title('About'), SelectableText('${x['about']}', style: const TextStyle(fontSize: 15, height: 1.5)), const SizedBox(height: 8)],
            InkWell(onTap: '${x['by_url']}'.isEmpty ? null : () => Native.open('${x['by_url']}'), child: Text.rich(TextSpan(text: 'Managed by ', style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant), children: [TextSpan(text: '${x['by']}', style: TextStyle(fontWeight: FontWeight.w600, color: c.primary))]))),
          ]),
          if (latest.isNotEmpty) ...[headline('Latest reviews'), for (final r in latest) _ReviewCard(r, course: true)],
          ListenableBuilder(listenable: _data, builder: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [headline('Open courses${_data.loaded && _n(_data.first['total']) > 0 ? ' (${_data.first['total']})' : ''}'), if (_data.loaded && _data.items.isEmpty && !_data.busy) const Nothing(icon: Icons.school_outlined, title: 'No open courses right now')])),
        ]),
        item: (_, x, __) => _CourseCard(x, () { if (mounted) _data.refresh(); }, key: ValueKey('c${x['id']}')),
      ),
    );
  }
}

/// A new training center, or a change to one. Answers 'saved' or 'gone'.
class CenterFormPage extends StatefulWidget {
  final int? id;
  const CenterFormPage({super.key, this.id});
  @override
  State<CenterFormPage> createState() => _CenterFormPageState();
}

class _CenterFormPageState extends State<CenterFormPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('center_form', {if (widget.id != null) 'id': '${widget.id}'});
  @override
  void got() {
    final now = _map(j!['now']);
    String v(String k) => '${now[k] ?? ''}';
    ask('name', 'text', 'Name', v: v('name'), req: true, max: 100);
    ask('logo', 'upload', 'Logo', v: v('logo'), more: const {'handle': 'x-image'});
    ask('about', 'long', 'About', v: v('about'), max: 3000, hint: 'What do you teach, and since when?');
    ask('category_id', 'pick', 'Main field', v: v('category_id'), opts: [['', 'None'], ..._opts(j!['cats'])]);
    ask('location', 'text', 'Location', v: v('location'), max: 100, hint: 'City, province');
    ask('website', 'url', 'Website', v: v('website'), max: 200, hint: 'www.example.com');
  }

  void _go() {
    if (!check({'name': val('name').length < 2 ? 'Enter the name of the training center' : null})) return;
    submit(() async {
      final a = await _send('center_save', {'id': '${widget.id ?? ''}', for (final n in asks.keys) n: val(n)}), id = int.tryParse(RegExp(r'center=(\d+)').firstMatch('${a['go'] ?? ''}')?.group(1) ?? '');
      if (!mounted) return;
      Native.say(context, 'Saved');
      Navigator.of(context).pop('saved');
      if (widget.id == null && id != null) Native.push(CenterPage(id));
    });
  }

  Future<void> _delete() async {
    if (!await sure(context, 'Delete this training center?', 'Delete', text: 'Your courses will stay.')) return;
    submit(() async { await _send('center_delete', {'id': '${widget.id}'}); if (mounted) { Native.say(context, 'Deleted'); Navigator.of(context).pop('gone'); } });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text(widget.id == null ? 'Add a training center' : 'Edit training center'), actions: [if (widget.id != null && j != null) IconButton(tooltip: 'Delete training center', onPressed: sending ? null : _delete, icon: const Icon(Icons.delete_outline))]),
        bottomNavigationBar: j == null ? null : save('Save', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [_box(context, [const SizedBox(height: 4), for (final n in asks.keys) q(n)])]),
      );
}

/// The member's course alerts: told when a new course fits.
class CourseAlertsPage extends StatefulWidget {
  final Map<String, String> fill;
  const CourseAlertsPage({super.key, this.fill = const {}});
  @override
  State<CourseAlertsPage> createState() => _CourseAlertsPageState();
}

class _CourseAlertsPageState extends State<CourseAlertsPage> with _Asks, _Load {
  @override
  Future<Json> read() => _get('alerts');
  @override
  void got() {
    final o = _map(j!['opts']);
    String v(String k) => widget.fill[k] ?? '';
    ask('query', 'text', 'Course or word (optional)', v: v('query'), max: 80, hint: 'Baking');
    ask('category_id', 'pick', 'Category', v: v('category_id'), opts: [['', 'All categories'], ..._opts(j!['cats'])]);
    ask('place', 'text', 'City or province (optional)', v: v('place'), max: 80);
    ask('mode', 'pick', 'How it is held', v: v('mode'), opts: [['', 'Any'], ..._opts(o['mode'])]);
    ask('level', 'pick', 'Level', v: v('level'), opts: [['', 'Any'], ..._opts(o['level'])]);
    ask('free', 'yes', 'Free courses only', v: v('free') == '1');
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
      appBar: AppBar(title: const Text('Course alerts')),
      body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Get a notification when a new course fits.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        if (l.isNotEmpty) _box(context, [Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _title('My alerts')), for (final x in l) ListTile(leading: const Icon(Icons.notifications_active_outlined), title: Text('${x['text']}'), trailing: IconButton(tooltip: 'Remove ${x['text']}', icon: const Icon(Icons.close), onPressed: sending ? null : () => _change('alert_delete', {'id': '${x['id']}'}, 'The alert was removed.')))], pad: const EdgeInsets.symmetric(vertical: 6)),
        _box(context, [_title('New alert'), const SizedBox(height: 6), for (final n in asks.keys) q(n), SizedBox(width: double.infinity, height: 46, child: FilledButton(onPressed: sending ? null : () => _change('alert_save', {for (final n in asks.keys) if (n != 'free') n: val(n), if (asks['free']!['v'] == true) 'free': '1'}, 'The alert is on.'), child: sending ? _busyRing(20) : const Text('Turn on this alert')))]),
      ]),
    );
  }
}

void _seePicture(BuildContext context, String url) => showDialog<void>(context: context, useSafeArea: false, builder: (d) => Dialog.fullscreen(backgroundColor: Colors.black, child: Stack(children: [
      Positioned.fill(child: InteractiveViewer(maxScale: 6, child: Image(image: PassPic.of(url, 1440)!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white, size: 48))))),
      SafeArea(child: IconButton(tooltip: 'Close', icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(d))),
    ])));

Widget _sums(BuildContext context, List<(String, String)> l) => Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [
      for (final (i, x) in l.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(color: Look.on(context, _navy).withValues(alpha: .07), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(x.$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          ]),
        )),
      ],
    ]));

/// One payment: the receipt, the amount, and where it stands.
class _Payment extends StatelessWidget {
  final Json x;
  final bool who;
  final VoidCallback? onTap;
  final List<Widget> acts;
  const _Payment(this.x, {this.who = false, this.onTap, this.acts = const []});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, file = '${x['file']}', record = '${x['record']}';
    return _box(context, [InkWell(onTap: onTap, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: file.isEmpty ? onTap : () => _seePicture(context, file),
        child: Container(width: 60, height: 76, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: Look.on(context, _navy).withValues(alpha: .1), borderRadius: BorderRadius.circular(12)), child: file.isEmpty ? Icon(Icons.receipt_long_outlined, color: Look.on(context, _navy)) : Semantics(label: 'Receipt', button: true, child: PassPic(file, height: 76, parts: 5))),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [Text('${x['amount']}', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)), _Tag('${x['label']}', _payColors[x['status']] ?? _navy)]),
        if (who) Text('${x['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(['${x['no']}', '${x['date']}', '${x['method']}', if ('${x['ref']}'.isNotEmpty) 'Ref. ${x['ref']}'].join(' · '), style: TextStyle(fontSize: 12.5, height: 1.5, color: c.onSurfaceVariant)),
        if ('${x['balance'] ?? ''}'.isNotEmpty) Text('${x['balance']}', style: TextStyle(fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w700, color: Look.on(context, x['full'] == true ? _green : _gold))),
        if ('${x['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${x['note']}', style: const TextStyle(fontSize: 13.5, height: 1.4))),
        if (acts.isNotEmpty || record.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, children: [...acts, if (record.isNotEmpty) TextButton(onPressed: () => Native.openWeb(record), child: const Text('Payment record'))])),
      ])),
    ]))], pad: const EdgeInsets.all(13));
  }
}

/// Payment of one enrollment: the member pays the teacher and sends the receipt; the teacher marks it as paid or returns it.
class CoursePayPage extends StatefulWidget {
  final int id;
  const CoursePayPage(this.id, {super.key});
  @override
  State<CoursePayPage> createState() => _CoursePayPageState();
}

class _CoursePayPageState extends State<CoursePayPage> with _Asks, _Load {
  XFile? _photo;

  @override
  Future<Json> read() async { await GkApi.passes(); return _get('pay', {'id': '${widget.id}'}); }
  @override
  void got() {
    asks.clear();
    round++;
    final m = _opts(j!['methods']);
    ask('amount', 'number', 'Amount', v: '${j!['amount']}', req: true, more: const {'live': true});
    ask('method', 'pick', 'Paid with', v: j!['teacher'] == true ? 'cash' : '${m.firstOrNull?.firstOrNull ?? ''}', req: true, opts: m);
    ask('reference', 'text', 'Reference number (optional)', max: 50);
  }

  /// What is still to pay after the amount that is typed.
  String get _after {
    final n = num.tryParse(val('amount').replaceAll(RegExp(r'[, ]'), '')), left = num.tryParse('${j!['amount']}') ?? 0;
    if (n == null || n <= 0) return '';
    final rest = ((left - n) * 100).round() / 100;
    if (rest < 0) return 'This is more than the balance';
    return rest == 0 ? 'Fully paid' : 'With balance: ${j!['sign'] ?? ''}${rest.toStringAsFixed(rest == rest.roundToDouble() ? 0 : 2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';
  }

  Future<void> _pick() async {
    final from = await showModalBottomSheet<ImageSource>(context: context, useRootNavigator: true, showDragHandle: true, builder: (d) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose a screenshot'), onTap: () => Navigator.pop(d, ImageSource.gallery)),
      ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(d, ImageSource.camera)),
    ])));
    if (from == null) return;
    try { final x = await ImagePicker().pickImage(source: from, maxWidth: 2000, maxHeight: 2000, imageQuality: 88); if (x != null && mounted) setState(() => _photo = x); } catch (_) { if (mounted) Native.say(context, 'The picture could not be opened.'); }
  }

  void _go() {
    final teacher = j!['teacher'] == true, n = num.tryParse(val('amount').replaceAll(RegExp(r'[, ]'), '')), left = num.tryParse('${j!['amount']}') ?? 0;
    if (!check({'amount': n == null || n <= 0 ? 'Enter the amount' : n > left ? 'The most you can enter is ${j!['left']}' : null, 'method': val('method').isEmpty ? 'Choose how it was paid' : null})) return;
    if (_photo == null && !teacher) return Native.say(context, 'Attach the screenshot or photo of your receipt');
    submit(() async {
      final body = {'id': '${widget.id}', for (final k in asks.keys) k: val(k)};
      _photo == null ? await _send('pay_send', body) : await GkApi.sendPhoto('${AppConfig.site}/includes/ajax/posts/course.php?do=pay_send', _photo!.path, body);
      _photo = null;
      await load();
      if (mounted) Native.say(context, teacher ? 'Recorded. The enrollee was notified.' : 'Sent. The teacher will check it.');
    });
  }

  Future<void> _set(Json x, String status) async {
    var note = '';
    if (status == 'paid') {
      if (!await sure(context, 'Did you receive ${x['amount']}?', 'Mark as paid', text: 'Check your own GCash or bank first. A screenshot is not proof that the money arrived.')) return;
    } else {
      final t = await askText(context, 'Why are you returning it?', max: 300);
      if (t == null || !mounted) return;
      note = t.trim();
      if (note.isEmpty) return Native.say(context, 'Write the reason');
    }
    if (!mounted) return;
    submit(() async {
      await _send('pay_set', {'payment': '${x['id']}', 'status': status, 'note': note});
      await load();
      if (mounted) Native.say(context, 'Saved. The enrollee was notified.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, teacher = x['teacher'] == true, pay = _map(x['pay']), l = _maps(x['items']), send = x['send'] == true, qr = '${x['qr'] ?? ''}', how = '${x['how'] ?? ''}';
    final said = teacher
        ? (pay['key'] == 'wait' ? 'Confirm the enrollee first. Then they can see how to pay.' : '')
        : switch (pay['key']) { 'wait' => 'You can pay after the teacher confirms your slot. You will get a notification.', 'sent' => 'The teacher is checking your payment. You will get a notification.', 'paid' => 'Your course is fully paid.', _ => '' };
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Payment'), actions: [if (x['chat'] == true && _n(x['uid']) > 0) IconButton(tooltip: 'Message', icon: const Icon(Icons.chat_bubble_outline), onPressed: () => Native.push(ChatPage(to: _n(x['uid']), name: '${x['with']}')))]),
      bottomNavigationBar: send ? save(teacher ? 'Record as paid' : 'Send receipt', _go) : null,
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        _box(context, [
          Text('${x['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
          Text('${x['with']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          if (pay.isNotEmpty) _sums(context, [('Course fee', '${x['fee']}'), ('Paid', '${x['paid']}'), ('Balance', '${x['left']}')]) else const Padding(padding: EdgeInsets.only(top: 8), child: Text('There is nothing to pay.')),
          if (pay.isNotEmpty && pay['key'] != 'wait') Padding(padding: const EdgeInsets.only(top: 12), child: Text('${pay['label']}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Look.on(context, _payColors[pay['key']] ?? _navy)))),
          if (said.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(said, style: const TextStyle(fontSize: 14, height: 1.4))),
          if (teacher && x['no_how'] == true) const Padding(padding: EdgeInsets.only(top: 12), child: Text('Enrollees cannot see how to pay you yet. Add your GCash or bank details in Edit course.', style: TextStyle(fontSize: 13.5, height: 1.4))),
        ]),
        for (final p in l) _Payment(p, acts: [
          if (teacher && p['status'] == 'sent') FilledButton(onPressed: sending ? null : () => _set(p, 'paid'), child: const Text('Mark as paid')),
          if (teacher && p['status'] != 'returned') TextButton(onPressed: sending ? null : () => _set(p, 'returned'), child: Text(p['status'] == 'sent' ? 'Return' : 'Refunded or a mistake')),
        ]),
        if (send && !teacher) _box(context, [
          _title('1. Pay the teacher'),
          if (how.isNotEmpty) SelectableText(how, style: const TextStyle(fontSize: 15.5, height: 1.5)),
          if (qr.startsWith('http')) Padding(padding: const EdgeInsets.only(top: 10), child: InkWell(onTap: () => _seePicture(context, qr), child: Semantics(label: 'QR code to pay', button: true, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 210, child: Pic(qr, height: 210, fit: BoxFit.contain, parts: 2)))))),
          if (how.isEmpty && qr.isEmpty) const Text('The teacher has not added how to pay yet. Send a message to ask before you pay.', style: TextStyle(height: 1.4)),
          Padding(padding: const EdgeInsets.only(top: 10), child: Text('The money goes straight to the teacher. GoKonek does not hold it.', style: TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        ]),
        if (send) _box(context, [
          _title(teacher ? 'Record a payment you received' : '2. Send your receipt'),
          const SizedBox(height: 6),
          q('amount'),
          if (_after.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_after, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Look.on(context, _after == 'Fully paid' ? _green : _gold)))),
          for (final n in const ['method', 'reference']) q(n),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: sending ? null : _pick, icon: Icon(_photo == null ? Icons.add_a_photo_outlined : Icons.check, size: 20), label: Text(_photo != null ? 'Change picture' : teacher ? 'Receipt picture (optional)' : 'Attach your receipt'))),
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Only you, the other person and GoKonek admins can open it.', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        ]),
      ])),
    );
  }
}

/// All payments of one course, for the one who manages it.
class CoursePaymentsPage extends StatefulWidget {
  final int id;
  const CoursePaymentsPage(this.id, {super.key});
  @override
  State<CoursePaymentsPage> createState() => _CoursePaymentsPageState();
}

class _CoursePaymentsPageState extends State<CoursePaymentsPage> {
  String _s = '';
  late Paged _data = _make();
  Paged _make() => Paged('courses', query: {'t': 'payments', 'id': '${widget.id}', if (_s.isNotEmpty) 'step': _s})..start();
  @override
  void initState() { super.initState(); GkApi.passes().then((_) { if (mounted) setState(() {}); }); }
  @override
  void dispose() { _data.dispose(); super.dispose(); }
  void _to(String s) {
    final old = _data;
    setState(() { _s = s; _data = _make()..first = old.first; });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }
  void _open(dynamic id) => Native.push(CoursePayPage(_n(id))).then((_) { if (mounted) _data.refresh(); });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Payments'), actions: [ListenableBuilder(listenable: _data, builder: (_, __) => _n(_data.first['total']) == 0 ? const SizedBox.shrink() : PopupMenuButton<String>(tooltip: 'Download', icon: const Icon(Icons.download_outlined), onSelected: (k) => Native.openWeb('${_data.first['export']}$k'), itemBuilder: (_) => const [PopupMenuItem(value: 'pdf', child: Text('PDF')), PopupMenuItem(value: 'docx', child: Text('Word')), PopupMenuItem(value: 'xlsx', child: Text('Excel'))]))]),
        body: PagedList(
          _data,
          key: ObjectKey(_data),
          empty: '',
          header: ListenableBuilder(listenable: _data, builder: (context, _) {
            final f = _data.first, steps = _opts(f['steps']), people = _maps(f['people']), some = _n(f['total']) > 0;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (f.isNotEmpty) _box(context, [
                Text('${f['title'] ?? ''}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
                _sums(context, [('Received', '${f['received']}'), ('To check', '${f['waiting']}'), ('Balance', '${f['left']}')]),
                if (f['no_how'] == true) Padding(padding: const EdgeInsets.only(top: 12), child: Row(children: [const Expanded(child: Text('Enrollees cannot see how to pay you yet.', style: TextStyle(fontSize: 13.5, height: 1.4))), TextButton(onPressed: () => Native.push(CourseFormPage(id: widget.id)).then((_) { if (mounted) _data.refresh(); }), child: const Text('Add it'))])),
              ]),
              if (people.isNotEmpty && _s.isEmpty) _box(context, [
                Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: _title('Enrollees')),
                for (final p in people) ListTile(title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${_map(p['pay'])['label']}', style: TextStyle(fontWeight: FontWeight.w600, color: Look.on(context, _payColors[_map(p['pay'])['key']] ?? _navy))), trailing: const Icon(Icons.chevron_right), onTap: () => _open(p['id'])),
              ], pad: const EdgeInsets.symmetric(vertical: 6)),
              if (some) Padding(padding: const EdgeInsets.only(top: 6), child: Pills([('All (${_n(f['total'])})', _s.isEmpty, () => _to('')), for (final s in steps) ('${s[1]} (${_n(s[2])})', _s == '${s[0]}', () => _to('${s[0]}'))])),
              if (_data.loaded && _data.items.isEmpty && !_data.busy) Nothing(icon: Icons.receipt_long_outlined, title: some ? 'No payments here' : 'No payments yet', text: some ? '' : 'Confirmed enrollees can send their receipt. For cash, open the enrollee and record it.'),
            ]);
          }),
          item: (_, x, __) => _Payment(x, who: true, onTap: () => _open(x['app'])),
        ),
      );
}

Widget _certPicture(BuildContext context, String url) => Semantics(label: 'Certificate', button: true, child: InkWell(onTap: () => _seePicture(context, url), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AspectRatio(aspectRatio: 2480 / 1754, child: PassPic(url)))));

/// A certificate: real or cancelled, whose it is, and the PDF for its owner. The QR code on the paper opens this.
class CertificatePage extends StatefulWidget {
  final String code;
  const CertificatePage(this.code, {super.key});
  @override
  State<CertificatePage> createState() => _CertificatePageState();
}

class _CertificatePageState extends State<CertificatePage> with _Load {
  @override
  Future<Json> read() async { await GkApi.passes(); return _get('cert', {'code': widget.code}); }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, on = x['on'] == true, img = '${x['image'] ?? ''}', color = on ? _green : const Color(0xFFB91C1C);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Certificate')),
      body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _box(context, [Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(on ? Icons.verified : Icons.cancel, size: 30, color: Look.on(context, color)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(on ? 'This certificate is real' : 'This certificate was cancelled', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Look.on(context, color))),
            Text(on ? 'The teacher or training center gave it on GoKonek.' : 'The teacher or training center cancelled it, so it is no longer valid.', style: const TextStyle(fontSize: 13.5, height: 1.45)),
          ])),
        ])]),
        if (img.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: _certPicture(context, img)),
        if (on) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: Row(children: [
          if ('${x['pdf']}'.isNotEmpty) ...[Expanded(child: FilledButton.icon(onPressed: () => Native.openWeb('${x['pdf']}'), icon: const Icon(Icons.download_outlined, size: 20), label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Download PDF')))), const SizedBox(width: 10)],
          Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface), onPressed: () { Clipboard.setData(ClipboardData(text: '${x['url']}')); Native.say(context, 'Link copied'); }, icon: const Icon(Icons.link, size: 20), label: const FittedBox(fit: BoxFit.scaleDown, child: Text('Copy link')))),
        ])),
        _box(context, [
          for (final f in _opts(x['facts'])) Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 4, child: Text('${f[0]}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))), Expanded(flex: 6, child: SelectableText('${f[1]}', style: const TextStyle(fontWeight: FontWeight.w600)))])),
          if (_n(x['center']) > 0) TextButton(onPressed: () => Native.push(CenterPage(_n(x['center']))), child: const Text('See the training center')),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 0), child: Text('GoKonek shows who gave this certificate and to whom. GoKonek does not run the course and is not the one who gave it.', style: TextStyle(fontSize: 12.5, height: 1.45, color: Theme.of(context).colorScheme.onSurfaceVariant))),
      ]),
    );
  }
}

/// The teacher gives a certificate, corrects the name on it, or cancels it.
class CertFormPage extends StatefulWidget {
  final int id;
  const CertFormPage(this.id, {super.key});
  @override
  State<CertFormPage> createState() => _CertFormPageState();
}

class _CertFormPageState extends State<CertFormPage> with _Asks, _Load {
  @override
  Future<Json> read() async { await GkApi.passes(); return _get('cert_form', {'id': '${widget.id}'}); }
  @override
  void got() { asks.clear(); round++; ask('name', 'text', 'Name on the certificate', v: '${j!['name']}', req: true, max: 80); }

  Future<void> _go() async {
    if (!check({'name': val('name').length < 2 ? 'Enter the name for the certificate' : null})) return;
    final owe = '${j!['balance']}', given = j!['key'] == 'given';
    final left = '${j!['quiz'] ?? ''}';
    if (!given && owe.isNotEmpty && !await sure(context, 'There is still a balance of $owe', 'Give anyway')) return;
    if (!mounted) return;
    if (!given && left.isNotEmpty && !await sure(context, 'The quizzes are not all passed', 'Give anyway', text: left)) return;
    if (!mounted) return;
    submit(() async {
      await _send('cert_give', {'id': '${widget.id}', 'name': val('name'), if (owe.isNotEmpty || left.isNotEmpty) 'anyway': '1'});
      await load();
      if (mounted) Native.say(context, given ? 'Saved' : 'Given. The enrollee was notified.');
    });
  }

  Future<void> _cancel() async {
    if (!await sure(context, 'Cancel this certificate?', 'Cancel it', text: 'Anyone who scans its QR code will see that it is no longer valid.') || !mounted) return;
    submit(() async { await _send('cert_cancel', {'id': '${widget.id}'}); await load(); if (mounted) Native.say(context, 'The certificate was cancelled.'); });
  }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, given = x['key'] == 'given', img = '${x['image'] ?? ''}';
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Certificate')),
      bottomNavigationBar: j == null ? null : save(given ? 'Save the name' : 'Give certificate', _go),
      body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _box(context, [
          Text('${x['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
          Text('${x['who']}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          Text('${x['label']}', style: TextStyle(fontWeight: FontWeight.w700, color: Look.on(context, given ? _green : _gold))),
        ]),
        if (img.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: _certPicture(context, img)),
        _box(context, [const SizedBox(height: 4), q('name'), if (!given) const Text('Give it only when the enrollee completed the class. They are notified and can download the PDF.', style: TextStyle(fontSize: 13, height: 1.4))]),
        if (given) _box(context, [
          ListTile(leading: const Icon(Icons.verified_outlined), title: const Text('Open the certificate'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(CertificatePage('${x['code']}'))),
          ListTile(leading: const Icon(Icons.download_outlined), title: const Text('Download PDF'), onTap: () => Native.openWeb('${x['pdf']}')),
          ListTile(leading: const Icon(Icons.cancel_outlined), title: const Text('Cancel certificate'), onTap: sending ? null : _cancel),
        ], pad: const EdgeInsets.symmetric(vertical: 4)),
      ]),
    );
  }
}

/// The online lessons of one course, in order. The teacher adds and arranges them here, and sees who finished.
class LessonsPage extends StatefulWidget {
  final int id;
  const LessonsPage(this.id, {super.key});
  @override
  State<LessonsPage> createState() => _LessonsPageState();
}

class _LessonsPageState extends State<LessonsPage> with _Load {
  bool _busy = false;
  @override
  Future<Json> read() => _get('lessons', {'id': '${widget.id}'});
  void _to(Widget w) => Native.push(w).then((_) { if (mounted) load(); });
  void _add() => _to(LessonFormPage(post: widget.id));

  Future<void> _do(String act, Map<String, String> body, [String? said]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await _send(act, body); await load(); if (mounted && said != null) Native.say(context, said); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _rule() async {
    final v = await chooseOne(context, 'When can enrollees open the lessons?', _opts(j!['rules']), '${j!['rule']}');
    if (v != null && mounted) _do('lessons_rule', {'post_id': '${widget.id}', 'rule': v}, 'Saved');
  }

  Widget _row(BuildContext context, Json l, int i, int n, bool teacher) {
    final c = Theme.of(context).colorScheme, locked = l['locked'] == true, done = l['done'] == true;
    final kind = switch (l['kind']) { 'video' => _n(l['minutes']) > 0 ? 'Video, ${l['minutes']} min' : 'Video', 'file' => '${l['about']}', _ => 'Reading' } + (_n(l['quiz_n']) > 0 ? ' · Quiz' : '');
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 14, right: 6),
      leading: CircleAvatar(radius: 17, backgroundColor: done ? Look.on(context, _green) : c.surfaceContainerHighest, child: done ? Icon(Icons.check, size: 19, color: c.surface, semanticLabel: 'Finished') : locked ? Icon(Icons.lock_outline, size: 17, color: c.onSurfaceVariant, semanticLabel: 'Locked') : Text('${l['no']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.onSurface))),
      title: Text('${l['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: locked ? c.onSurfaceVariant : null)),
      subtitle: Text([kind, if (l['draft'] == true) 'Draft', if (l['free'] == true && (teacher || j!['open'] != true)) teacher ? 'Open to everyone' : 'Free to open'].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: !teacher ? (locked ? null : const Icon(Icons.chevron_right)) : PopupMenuButton<String>(tooltip: 'Change lesson', enabled: !_busy, onSelected: (v) async {
        final id = {'id': '${l['id']}'};
        if (v == 'edit') _to(LessonFormPage(id: _n(l['id'])));
        if (v == 'up' || v == 'down') _do('lesson_move', {...id, 'up': v == 'up' ? '1' : ''});
        if (v == 'delete' && await sure(context, 'Delete this lesson?', 'Delete', text: 'Its video and file are deleted too. This cannot be undone.')) _do('lesson_delete', id, 'Deleted');
      }, itemBuilder: (_) => [const PopupMenuItem(value: 'edit', child: Text('Edit')), if (i > 0) const PopupMenuItem(value: 'up', child: Text('Move up')), if (i < n - 1) const PopupMenuItem(value: 'down', child: Text('Move down')), const PopupMenuItem(value: 'delete', child: Text('Delete'))]),
      onTap: () => locked ? Native.say(context, '${j!['why']}') : _to(LessonPage(_n(l['id']))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, l = _maps(x['items']), teacher = x['teacher'] == true, people = _maps(x['people']), rule = _opts(x['rules']).where((r) => '${r[0]}' == x['rule']).firstOrNull;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Lessons'), actions: [if (people.isNotEmpty) PopupMenuButton<String>(tooltip: 'Download progress', icon: const Icon(Icons.download_outlined), onSelected: (k) => Native.openWeb('${x['export']}$k'), itemBuilder: (_) => const [PopupMenuItem(value: 'pdf', child: Text('PDF')), PopupMenuItem(value: 'docx', child: Text('Word')), PopupMenuItem(value: 'xlsx', child: Text('Excel'))])]),
      floatingActionButton: teacher && l.isNotEmpty ? FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add a lesson')) : null,
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.only(bottom: teacher ? 90 : 24), children: [
        _box(context, [
          Text('${x['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
          if (x['member'] == true && _n(x['of']) > 0) Padding(padding: const EdgeInsets.only(top: 12), child: _Bar(_n(x['done']), _n(x['of']))),
          if (x['open'] != true && l.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.only(top: 10), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.lock_outline, size: 19, color: Look.on(context, _gold)), const SizedBox(width: 8), Expanded(child: Text('${x['why']}', style: const TextStyle(fontSize: 14, height: 1.45)))])),
            if (x['key'] == 'pay') Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: () => _to(CoursePayPage(_n(x['app']))), child: const Text('Payment'))),
            if (x['can_enroll'] == true) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: () => _to(EnrollPage(widget.id)), child: const Text('Enroll'))),
          ],
        ]),
        if (l.isEmpty) Nothing(icon: Icons.play_circle_outline, title: 'No lessons yet', text: teacher ? 'Add videos, files or text. Enrollees open them at their own time, and you see who finished.' : 'The teacher has not added lessons yet.', button: teacher ? 'Add a lesson' : null, onTap: teacher ? _add : null)
        else _box(context, [for (final (i, e) in l.indexed) _row(context, e, i, l.length, teacher)], pad: const EdgeInsets.symmetric(vertical: 6)),
        if (rule != null && l.isNotEmpty) _box(context, [ListTile(leading: const Icon(Icons.lock_open_outlined), title: const Text('When can enrollees open the lessons?', style: TextStyle(fontSize: 14.5)), subtitle: Text('${rule[1]}'), trailing: const Icon(Icons.chevron_right), onTap: _busy ? null : _rule)], pad: const EdgeInsets.symmetric(vertical: 4)),
        if (people.isNotEmpty) _box(context, [
          _title('Progress of the enrollees'),
          for (final p in people) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))), if ('${p['last']}'.isNotEmpty) Text('${p['last']}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))]),
            const SizedBox(height: 6),
            _Bar(_n(p['done']), _n(p['of'])),
            if ('${p['quiz'] ?? ''}'.isNotEmpty) Text('${p['quiz']}', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ])),
        ]),
      ])),
    );
  }
}

/// One lesson: the video, the words, the file, and the button to finish it.
class LessonPage extends StatefulWidget {
  final int id;
  const LessonPage(this.id, {super.key});
  @override
  State<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<LessonPage> with _Load {
  bool _busy = false;
  @override
  Future<Json> read() => _get('lesson', {'id': '${widget.id}'});
  void _go(int id) => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LessonPage(id)));

  Future<void> _mark(bool done, {bool next = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await _send('lesson_mark', {'id': '${widget.id}', 'done': done ? '1' : '0'}), all = done && _n(r['of']) > 0 && _n(r['done']) >= _n(r['of']);
      if (!mounted) return;
      if (all) Native.say(context, 'You finished all the lessons. The teacher was told.');
      if (next && done && !all && _n(j!['next']) > 0) return _go(_n(j!['next']));
      setState(() => j!['done'] = done);
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Json get _quiz => _map(j?['quiz']);
  Future<void> _openQuiz() async {
    final r = await Native.push<String>(QuizPage(widget.id, '${j!['title']}', _quiz));
    if (!mounted) return;
    if (r == 'next' && _n(j!['next']) > 0) return _go(_n(j!['next']));
    load(); // the score, or a quiz that the teacher changed
  }

  void _play(Json v) {
    final member = j!['member'] == true;
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => VideoPage('${v['src']}', start: _n(j!['at']),
      onLeave: (at) { j!['at'] = at; if (member) _send('lesson_mark', {'id': '${widget.id}', 'at': '$at'}).ignore(); },
      onEnd: () { if (member && j!['done'] != true && _quiz.isEmpty) _mark(true); },
    )));
  }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, v = _map(x['video']), f = _map(x['file']), done = x['done'] == true, next = _n(x['next']), member = x['member'] == true, quiz = _quiz, tube = '${x['youtube'] ?? ''}';
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(j == null ? 'Lesson' : 'Lesson ${x['no']}'), actions: [if (x['teacher'] == true) IconButton(tooltip: 'Edit lesson', icon: const Icon(Icons.edit_outlined), onPressed: () => Native.push(LessonFormPage(id: widget.id)).then((_) { if (mounted) load(); }))]),
      bottomNavigationBar: j == null || (!member && next == 0) ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(height: 48, child: Row(children: [
        if (member) Expanded(child: done
            ? OutlinedButton.icon(onPressed: _busy || quiz.isNotEmpty ? null : () => _mark(false), icon: const Icon(Icons.check, size: 20), label: const Text('Finished'))
            : quiz.isNotEmpty ? FilledButton(onPressed: _openQuiz, child: const Text('Take the quiz'))
            : FilledButton(onPressed: _busy ? null : () => _mark(true, next: true), child: _busy ? _busyRing(20) : FittedBox(fit: BoxFit.scaleDown, child: Text(next > 0 ? 'Finish and go to the next' : 'Mark as finished')))),
        if (member && done && next > 0) const SizedBox(width: 10),
        if (next > 0 && (done || !member)) Expanded(child: FilledButton(onPressed: () => _go(next), child: const Text('Next lesson'))),
      ])))),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        if (v['state'] == 'ready') Semantics(label: 'Play the video', button: true, child: ColoredBox(color: Colors.black, child: VideoThumb(v, onTap: () => _play(v))))
        else if (v.isNotEmpty) _box(context, [_info(context, v['state'] == 'wait' ? Icons.hourglass_bottom : Icons.error_outline, v['state'] == 'wait' ? 'The video is being prepared. Please come back in a few minutes.' : 'This video cannot be played.', lines: 4)]),
        if (tube.isNotEmpty) Semantics(label: 'Watch on YouTube', button: true, child: ColoredBox(color: Colors.black, child: VideoThumb({'thumb': 'https://i.ytimg.com/vi/$tube/hqdefault.jpg'}, onTap: () => Native.open('https://www.youtube.com/watch?v=$tube')))),
        _box(context, [
          Text('${x['course']}', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text('${x['title']}', style: const TextStyle(fontSize: 19, height: 1.3, fontWeight: FontWeight.w800)),
          if ('${x['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: SelectableText('${x['text']}', style: const TextStyle(fontSize: 15.5, height: 1.6))),
        ]),
        if (f.isNotEmpty) _box(context, [ListTile(leading: Icon(Icons.description_outlined, color: Look.on(context, const Color(0xFFB91C1C))), title: Text('${f['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text('${f['about']}'), trailing: const Icon(Icons.download_outlined), onTap: () => Native.openWeb('${f['url']}'))], pad: const EdgeInsets.symmetric(vertical: 4)),
        if (quiz.isNotEmpty) _box(context, [ListTile(
          leading: Icon(quiz['passed'] == true ? Icons.check_circle : Icons.quiz_outlined, color: Look.on(context, quiz['passed'] == true ? _green : _navy)),
          title: Text('Quiz, ${quiz['n']} question${quiz['n'] == 1 ? '' : 's'}', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(quiz['passed'] == true ? 'Passed${quiz['best'] == null ? '' : ' with ${quiz['best']}%'}' : quiz['teacher'] == true || member ? _need(quiz) : 'Enrollees answer the quiz to finish this lesson.'),
          trailing: quiz['teacher'] == true || member ? const Icon(Icons.chevron_right) : null,
          onTap: quiz['teacher'] == true || member ? _openQuiz : null,
        )], pad: const EdgeInsets.symmetric(vertical: 4)),
      ])),
    );
  }
}

/// The teacher adds a lesson, or changes one.
class LessonFormPage extends StatefulWidget {
  final int? id, post;
  const LessonFormPage({super.key, this.id, this.post});
  @override
  State<LessonFormPage> createState() => _LessonFormPageState();
}

class _LessonFormPageState extends State<LessonFormPage> with _Asks, _Load {
  String _video = '', _was = '', _file = '';
  XFile? _doc;
  double? _sent;
  bool _stop = false, _noFile = false, _ai = false;
  List<Json> _quiz = [];

  @override
  Future<Json> read() => _get('lesson_form', {if (widget.id != null) 'id': '${widget.id}', if (widget.post != null) 'post': '${widget.post}'});
  @override
  void got() {
    final now = _map(j!['now']);
    _video = _was = '${now['video'] ?? ''}';
    _file = '${now['file'] ?? ''}';
    ask('title', 'text', 'Title', v: '${now['title'] ?? ''}', req: true, max: 150);
    ask('youtube', 'text', j!['can_video'] == true ? 'Or a YouTube link' : 'YouTube link', v: '${now['youtube'] ?? ''}', max: 200, help: 'A YouTube video can also be seen on YouTube.');
    ask('text', 'long', 'Text', v: '${now['text'] ?? ''}', max: 20000, hint: 'Notes, steps or homework');
    _quiz = _maps(j!['quiz']);
    ask('quiz_pass', 'pick', 'Passing score', v: '${j!['pass'] ?? 70}', opts: [for (final p in (j!['passes'] as List? ?? const [70])) ['$p', '$p%']]);
    ask('free', 'yes', 'Anyone can open this lesson, even without enrolling', v: now['free'] == true);
    ask('draft', 'yes', 'Draft. Only I can see it for now', v: now['draft'] == true);
  }

  @override
  void dispose() { _stop = true; super.dispose(); }

  Future<void> _pickVideo() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x == null || !mounted) return;
    setState(() { _sent = 0; _stop = false; });
    try {
      final s = await GkApi.sendVideo(x.path, x.name, stop: () => _stop, onProgress: (p) { if (mounted) setState(() => _sent = p); });
      if (mounted) setState(() => _video = s);
    } catch (e) {
      if (mounted && !(e is GkError && e.code == 'stop')) Native.say(context, e);
    }
    if (mounted) setState(() => _sent = null);
  }

  Future<void> _pickFile() async {
    final ext = [for (final e in (j!['files'] as List? ?? [])) '$e'];
    const mime = {'pdf': 'application/pdf', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation', 'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'};
    const uti = {'pdf': 'com.adobe.pdf', 'docx': 'org.openxmlformats.wordprocessingml.document', 'pptx': 'org.openxmlformats.presentationml.presentation', 'xlsx': 'org.openxmlformats.spreadsheetml.sheet'};
    try {
      final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: 'Lesson file', extensions: ext, mimeTypes: [for (final e in ext) if (mime[e] != null) mime[e]!], uniformTypeIdentifiers: [for (final e in ext) if (uti[e] != null) uti[e]!])]);
      if (f == null || !mounted) return;
      if (!ext.contains(f.name.split('.').last.toLowerCase())) throw const GkError('Choose a PDF, Word, PowerPoint or Excel file');
      if (!kIsWeb && await File(f.path).length() > _n(j!['max']) * 1048576) throw GkError('The file is too big. The limit is ${j!['max']} MB.');
      if (mounted) setState(() { _doc = f; _noFile = false; });
    } catch (e) {
      if (mounted) Native.say(context, e is GkError ? e : 'The file could not be opened.');
    }
  }

  /// The AI drafts questions from the text and file of this lesson. Nothing is saved until the teacher taps Save.
  Future<void> _write() async {
    if (_ai) return;
    FocusScope.of(context).unfocus();
    setState(() => _ai = true);
    try {
      final body = {if (widget.id != null) 'id': '${widget.id}', 'post_id': '${j!['post']}', 'title': val('title'), 'text': val('text'), 'quiz': jsonEncode(_quiz), if (_noFile) 'remove_file': '1'};
      final r = _doc == null ? await GkApi.postSlow('/includes/ajax/posts/course.php?do=quiz_ai', body) : await GkApi.postFile('/includes/ajax/posts/course.php?do=quiz_ai', body, 'file', _doc!.path, _doc!.name);
      if (!mounted) return;
      setState(() { _quiz.addAll(_maps(r['quiz'])); j!['ai'] = {'on': true, 'left': _n(r['left'])}; });
      Native.say(context, 'Check every question and answer before you save.');
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _ai = false);
  }

  Future<void> _question(int? i) async {
    final r = await Native.push<Json>(QuestionPage(i == null ? const {} : _quiz[i], no: (i ?? _quiz.length) + 1));
    if (r == null || !mounted) return;
    setState(() { r['delete'] == true ? _quiz.removeAt(i!) : i == null ? _quiz.add(r) : _quiz[i] = r; });
  }

  void _go() {
    final tube = val('youtube');
    if (_sent != null) return Native.say(context, 'Please wait until the video is sent');
    if (_ai) return Native.say(context, 'Please wait until the questions are ready');
    if (!check({
      'title': val('title').length < 2 ? 'Enter the title of the lesson' : null,
      'youtube': tube.isNotEmpty && _video.isNotEmpty ? 'Use an uploaded video or a YouTube link, not both' : null,
      'text': val('text').isEmpty && tube.isEmpty && _video.isEmpty && _doc == null && (_file.isEmpty || _noFile) && _quiz.isEmpty ? 'Add a video, a file, some text or a quiz' : null,
    })) return;
    submit(() async {
      final body = {if (widget.id != null) 'id': '${widget.id}', 'post_id': '${j!['post']}', 'video': _video, for (final n in const ['title', 'youtube', 'text', 'quiz_pass']) n: val(n), 'quiz': jsonEncode(_quiz), for (final n in const ['free', 'draft']) if (asks[n]!['v'] == true) n: '1', if (_noFile) 'remove_file': '1'};
      _doc == null ? await _send('lesson_save', body) : await GkApi.postFile('/includes/ajax/posts/course.php?do=lesson_save', body, 'file', _doc!.path, _doc!.name);
      if (!mounted) return;
      Native.say(context, _video.isNotEmpty && _video != _was ? 'Saved. The video will be ready in a few minutes.' : 'Saved');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final grey = TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant), has = _file.isNotEmpty && !_noFile;
    return PopScope(
      canPop: _sent == null,
      onPopInvokedWithResult: (did, _) async {
        if (did || !await sure(context, 'Stop sending the video?', 'Stop', text: 'The lesson is not saved yet.') || !context.mounted) return;
        setState(() { _stop = true; _sent = null; });
        WidgetsBinding.instance.addPostFrameCallback((_) { if (context.mounted) Navigator.of(context).pop(); });
      },
      child: Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text(widget.id == null ? 'Add a lesson' : 'Edit lesson')),
        bottomNavigationBar: j == null ? null : save('Save', _go),
        body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          _box(context, [q('title')]),
          _box(context, [
            _title('Video'),
            if (_sent != null) ...[
              Text('Sending the video, ${(_sent! * 100).floor()}%', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: _sent, minHeight: 8)),
              Row(children: [Expanded(child: Text('Keep this page open.', style: grey)), TextButton(onPressed: () => setState(() => _stop = true), child: Text(_stop ? 'Stopping' : 'Stop'))]),
            ] else if (_video.isNotEmpty) Row(children: [Icon(Icons.check_circle, color: Look.on(context, _green)), const SizedBox(width: 10), Expanded(child: Text(_video == _was ? 'This lesson has a video' : 'The video was sent')), TextButton(onPressed: () => setState(() => _video = ''), child: const Text('Remove'))])
            else if (j!['can_video'] == true) SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: sending ? null : _pickVideo, icon: const Icon(Icons.video_library_outlined, size: 20), label: const Text('Choose a video'))),
            if (_sent == null && _video.isEmpty) ...[const SizedBox(height: 14), q('youtube')],
          ]),
          _box(context, [
            _title('File to read or download'),
            if (_doc != null || has) Row(children: [const Icon(Icons.description_outlined), const SizedBox(width: 10), Expanded(child: Text(_doc?.name ?? _file, maxLines: 2, overflow: TextOverflow.ellipsis)), TextButton(onPressed: sending ? null : () => setState(() { _doc == null ? _noFile = true : _doc = null; }), child: const Text('Remove'))]),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: sending ? null : _pickFile, icon: const Icon(Icons.attach_file, size: 20), label: Text(_doc != null || has ? 'Change file' : 'Choose a file'))),
            const SizedBox(height: 6),
            Text('PDF, Word, PowerPoint or Excel, up to ${j!['max']} MB', style: grey),
          ]),
          _box(context, [q('text')]),
          _box(context, [
            _title('Quiz (optional)'),
            Text('Enrollees must pass the quiz to finish this lesson.', style: grey),
            for (final (i, x) in _quiz.indexed) ListTile(contentPadding: EdgeInsets.zero, leading: Text('${i + 1}.', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)), title: Text('${x['q']}', maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text('Answer: ${(x['a'] as List)[_n(x['ok'])]}', maxLines: 1, overflow: TextOverflow.ellipsis), trailing: const Icon(Icons.edit_outlined, size: 20), onTap: sending ? null : () => _question(i)),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: sending || _quiz.length >= 30 ? null : () => _question(null), icon: const Icon(Icons.add, size: 20), label: const Text('Add a question'))),
            if (_map(j!['ai'])['on'] == true) ...[
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: FilledButton.tonalIcon(onPressed: _ai || sending || _sent != null || _quiz.length >= 30 || _n(_map(j!['ai'])['left']) < 1 ? null : _write, icon: _ai ? _busyRing(18) : const Icon(Icons.auto_awesome_outlined, size: 20), label: Text(_ai ? 'Reading the lesson...' : 'Write the quiz for me'))),
              const SizedBox(height: 6),
              Text('The AI reads the text and file of this lesson and adds up to 5 questions. It cannot read the video. ${_n(_map(j!['ai'])['left'])} left this month.', style: grey),
            ],
            if (_quiz.isNotEmpty) ...[const SizedBox(height: 14), q('quiz_pass')],
          ]),
          _box(context, [q('free'), q('draft')]),
        ]),
      ),
    );
  }
}

String _need(Json q) => 'To pass: ${q['need']} of ${q['n']} right answers.${q['best'] == null || q['passed'] == true ? '' : ' Your best score: ${q['best']}%.'}';

/// One choice of a question: a big row with a circle.
Widget _choice(BuildContext context, String t, {required bool on, bool? right, VoidCallback? tap}) {
  final c = Theme.of(context).colorScheme, color = right == true ? Look.on(context, _green) : on ? c.primary : c.onSurfaceVariant;
  return Semantics(
    inMutuallyExclusiveGroup: true, checked: on,
    child: InkWell(borderRadius: BorderRadius.circular(10), onTap: tap, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
      Icon(right == true ? Icons.check_circle : on ? Icons.radio_button_checked : Icons.radio_button_off, color: color, semanticLabel: right == true ? 'Right answer' : null),
      const SizedBox(width: 12),
      Expanded(child: Text(t, style: TextStyle(fontSize: 15, height: 1.35, fontWeight: right == true ? FontWeight.w700 : FontWeight.w400, color: right == true ? color : null))),
    ])))),
  );
}

/// The quiz of a lesson. The website checks the answers; the right ones show only after passing, or to the teacher.
class QuizPage extends StatefulWidget {
  final int id;
  final String title;
  final Json quiz;
  const QuizPage(this.id, this.title, this.quiz, {super.key});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late final List<Json> _items = _maps(widget.quiz['items']);
  late final List<GlobalKey> _keys = [for (final _ in _items) GlobalKey()];
  late final List<int?> _a = [for (final _ in _items) null];
  late List<int?> _right = [for (final x in _items) x['ok'] is int ? x['ok'] as int : null];
  late int _left = _n(widget.quiz['left']);
  Set<int> _wrong = {}, _miss = {};
  Json? _got;
  bool _busy = false;
  bool get _shut => _right.any((x) => x != null);

  Future<void> _go() async {
    final miss = {for (final (i, x) in _a.indexed) if (x == null) i};
    if (miss.isNotEmpty) {
      setState(() => _miss = miss);
      final at = _keys[miss.first].currentContext;
      if (at != null) Scrollable.ensureVisible(at, alignment: .2, duration: const Duration(milliseconds: 250));
      return Native.say(context, 'Answer question ${miss.first + 1}');
    }
    setState(() => _busy = true);
    try {
      final r = await _send('quiz_send', {'id': '${widget.id}', 'v': '${widget.quiz['v']}', 'answers': jsonEncode(_a)});
      if (!mounted) return;
      setState(() {
        _got = r;
        _left = _n(r['left']);
        _wrong = {for (final x in (r['wrong'] as List? ?? [])) _n(x)};
        if (r['passed'] == true) _right = [for (final x in (r['right'] as List)) _n(x)];
      });
      await showDialog<void>(context: context, builder: (d) => AlertDialog(
        title: Text(r['passed'] == true ? 'You passed!' : 'Not yet'),
        content: Text(r['passed'] == true ? '${r['score']} of ${r['total']} right answers.${_n(r['of']) > 0 && _n(r['done']) >= _n(r['of']) ? ' You finished all the lessons. The teacher was told.' : ''}' : '${r['score']} of ${r['total']} right answers, and you need ${r['need']}. ${_left > 0 ? 'Change the answers marked in red and send again. Tries left today: $_left.' : 'Read the lesson again and try tomorrow.'}'),
        actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(r['passed'] == true ? 'See the answers' : 'OK'))],
      ));
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quiz, red = Theme.of(context).colorScheme.error, passed = _got?['passed'] == true, send = q['member'] == true && !_shut;
    final said = q['teacher'] == true ? 'Only you see the right answers here.' : q['passed'] == true || passed ? 'You passed this quiz.' : _left > 0 ? 'Tries left today: $_left' : 'You used all your tries for today. Read the lesson again and try tomorrow.';
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Quiz')),
      bottomNavigationBar: !send && !passed || send && _left < 1 ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(width: double.infinity, height: 48, child: passed
          ? FilledButton(onPressed: () => Navigator.of(context).pop('next'), child: const Text('Continue'))
          : FilledButton(onPressed: _busy ? null : _go, child: _busy ? _busyRing(20) : const Text('Send my answers'))))),
      body: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 24), child: Column(children: [
        _box(context, [
          Text(widget.title, style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${_need(q)}\n$said', style: TextStyle(fontSize: 14, height: 1.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
        for (final (i, x) in _items.indexed) KeyedSubtree(key: _keys[i], child: _box(context, [
          Text('${x['no']}. ${x['q']}', style: const TextStyle(fontSize: 15.5, height: 1.4, fontWeight: FontWeight.w700)),
          if (_wrong.contains(i) || _miss.contains(i)) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_miss.contains(i) ? 'Answer this question' : 'Wrong answer', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: red))),
          const SizedBox(height: 6),
          for (final (k, t) in (x['a'] as List).indexed) _choice(context, '$t', on: _a[i] == k, right: _right[i] == k, tap: !send || _busy ? null : () => setState(() { _a[i] = k; _wrong.remove(i); _miss.remove(i); })),
        ])),
      ])),
    );
  }
}

/// The teacher writes one question: up to four choices, and which one is right.
class QuestionPage extends StatefulWidget {
  final Json x;
  final int no;
  const QuestionPage(this.x, {super.key, this.no = 1});
  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  late final _q = TextEditingController(text: '${widget.x['q'] ?? ''}');
  late final List _was = widget.x['a'] as List? ?? const [];
  late final _c = [for (var i = 0; i < (_was.length > 4 ? _was.length : 4); i++) TextEditingController(text: i < _was.length ? '${_was[i]}' : '')];
  late int? _ok = widget.x['ok'] is int ? widget.x['ok'] as int : null;

  @override
  void dispose() { _q.dispose(); for (final c in _c) { c.dispose(); } super.dispose(); }

  void _save() {
    final q = _q.text.trim(), a = <String>[];
    int? ok;
    for (final (i, c) in _c.indexed) {
      final t = c.text.trim();
      if (t.isEmpty) continue;
      if (i == _ok) ok = a.length;
      a.add(t);
    }
    final bad = q.length < 2 ? 'Write the question' : a.length < 2 ? 'Write at least 2 choices' : ok == null ? 'Tap the circle beside the right answer' : null;
    if (bad != null) return Native.say(context, bad);
    Navigator.of(context).pop(<String, dynamic>{'q': q, 'a': a, 'ok': ok});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text('Question ${widget.no}'), actions: [if (widget.x.isNotEmpty) IconButton(tooltip: 'Delete question', icon: const Icon(Icons.delete_outline), onPressed: () => Navigator.of(context).pop(<String, dynamic>{'delete': true}))]),
        bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: _save, child: const Text('Done'))))),
        body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [_box(context, [
          TextField(controller: _q, minLines: 2, maxLines: 5, maxLength: 500, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Question', counterText: '')),
          const Padding(padding: EdgeInsets.only(top: 14, bottom: 4), child: Text('Tap the circle beside the right answer. Leave the choices you do not need empty.', style: TextStyle(fontSize: 13.5, height: 1.4))),
          for (final (i, c) in _c.indexed) Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [
            IconButton(tooltip: 'Choice ${i + 1} is right', isSelected: _ok == i, onPressed: () => setState(() => _ok = i), icon: const Icon(Icons.radio_button_off), selectedIcon: Icon(Icons.check_circle, color: Look.on(context, _green))),
            Expanded(child: TextField(controller: c, maxLength: 200, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'Choice ${i + 1}', counterText: ''))),
          ])),
        ])]),
      );
}

/// One message of the teacher to all enrollees. Enrollees read the same page without the form.
class NoticesPage extends StatefulWidget {
  final int id;
  const NoticesPage(this.id, {super.key});
  @override
  State<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<NoticesPage> with _Load {
  final _text = TextEditingController();
  String _to = '';
  bool _busy = false;
  @override
  Future<Json> read() => _get('notices', {'id': '${widget.id}'});
  @override
  void dispose() { _text.dispose(); super.dispose(); }
  List<List> get _groups => [for (final g in _opts(j?['groups'])) if (_n(g[2]) > 0) g];
  List get _on => _groups.firstWhere((g) => '${g[0]}' == _to, orElse: () => _groups.first);

  void _quick(String t) {
    final was = _text.text.trimRight(), now = was.isEmpty ? t : '$was\n$t';
    _text.value = TextEditingValue(text: now, selection: TextSelection.collapsed(offset: now.length));
  }

  Future<void> _go() async {
    final t = _text.text.trim(), g = _on, n = _n(g[2]);
    if (t.length < 3) return Native.say(context, 'Write the message');
    FocusScope.of(context).unfocus();
    if (!await sure(context, 'Send to $n enrollee${n == 1 ? '' : 's'}?', 'Send', text: 'Each one gets a notification.') || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _send('notice_send', {'post_id': '${widget.id}', 'audience': '${g[0]}', 'text': t});
      _text.clear();
      if (mounted) Native.say(context, 'Sent to ${_n(r['n'])} enrollee${_n(r['n']) == 1 ? '' : 's'}');
      await load();
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete(int id) async {
    if (!await sure(context, 'Delete this message?', 'Delete', text: 'It leaves this page. Notifications that were already sent stay.') || !mounted) return;
    try { await _send('notice_delete', {'id': '$id'}); await load(); } catch (e) { if (mounted) Native.say(context, e); }
  }

  @override
  Widget build(BuildContext context) {
    final x = j ?? {}, teacher = x['teacher'] == true, l = _maps(x['items']), g = _groups, grey = TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(teacher ? 'Message enrollees' : 'Messages from the teacher')),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        _box(context, [Text('${x['title']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800))]),
        if (teacher && g.isNotEmpty) _box(context, [
          Text('Send to', style: grey),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [for (final o in g) ChoiceChip(label: Text('${o[1]} (${o[2]})'), selected: '${o[0]}' == '${_on[0]}', onSelected: _busy ? null : (_) => setState(() => _to = '${o[0]}'))]),
          const SizedBox(height: 10),
          TextField(controller: _text, enabled: !_busy, minLines: 3, maxLines: 8, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true)),
          Wrap(spacing: 8, children: [for (final o in _opts(x['quick'])) ActionChip(label: Text('${o[0]}'), onPressed: _busy ? null : () => _quick('${o[1]}'))]),
          const SizedBox(height: 8),
          Text('Each one gets a notification. They do not see who else received it.', style: grey),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: _busy ? null : _go, child: _busy ? _busyRing(20) : const Text('Send'))),
        ]),
        if (l.isEmpty && (!teacher || g.isEmpty)) Nothing(icon: Icons.campaign_outlined, title: teacher ? 'No enrollees yet' : 'No messages yet', text: teacher ? 'You can send a message when somebody has enrolled.' : ''),
        for (final m in l) _box(context, [
          SelectableText('${m['text']}', style: const TextStyle(fontSize: 15.5, height: 1.5)),
          for (final u in {for (final k in RegExp(r'https?://[^\s<]+').allMatches('${m['text']}')) k[0]!.replaceAll(RegExp(r'[.,;:!?)]+$'), '')}) _info(context, Icons.link, u, onTap: () => Native.open(u)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text([ago(m['ago']), if ('${m['to']}'.isNotEmpty) '${m['to']}'].join(' · '), style: grey)),
            if (teacher) IconButton(tooltip: 'Delete message', icon: const Icon(Icons.delete_outline, size: 20), onPressed: _busy ? null : () => _delete(_n(m['id']))),
          ]),
        ]),
      ])),
    );
  }
}
