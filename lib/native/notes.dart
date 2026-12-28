import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'day.dart';
import 'extras.dart';
import 'form.dart' show chooseOne;
import 'look.dart';
import 'people.dart';
import 'widgets.dart';
import 'files.dart';

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
const _paper = {'white': Color(0xFFFFFFFF), 'yellow': Color(0xFFFEF3B4), 'orange': Color(0xFFFFE0BF), 'pink': Color(0xFFFFD6E3), 'purple': Color(0xFFE7DCFF), 'blue': Color(0xFFD5E7FF), 'teal': Color(0xFFCBF2EE), 'green': Color(0xFFD8F3D0), 'gray': Color(0xFFE6E9EF)};
Color _ink(BuildContext c, String k) => Theme.of(c).brightness == Brightness.dark ? Color.alphaBlend((_paper[k] ?? Colors.white).withValues(alpha: k == 'white' ? 0 : .16), Theme.of(c).colorScheme.surface) : _paper[k] ?? Colors.white;
String _two(int n) => '$n'.padLeft(2, '0');
String _day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// GoNotes: private notes, tasks and reminders. The website keeps them; the last list stays on the phone.
class NotesPage extends StatefulWidget {
  final int at;
  const NotesPage({super.key, this.at = 0});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _q = TextEditingController();
  late int _tab = widget.at;
  String _view = 'all', _tasks = 'open', _sort = 'updated';
  int _folder = 0, _tag = 0, _board = 0, _run = 0;
  Json _side = {}, _j = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Saved.read('notes').then((j) { if (mounted && j != null && _j.isEmpty && _tab == 0) setState(() => _j = j); });
    _boot();
    _load();
  }

  @override
  void dispose() { _q.dispose(); super.dispose(); }

  Future<void> _boot() async { try { final j = await GkApi.notes('side'); if (mounted) setState(() => _side = j); } catch (_) {/* the list says what is wrong */} }

  Future<void> _load() async {
    final run = ++_run;
    setState(() { _busy = true; _error = null; });
    try {
      final j = await switch (_tab) {
        0 => GkApi.notes('list', {'view': _view, 'sort': _sort, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_folder > 0) 'folder': '$_folder', if (_tag > 0) 'tag': '$_tag', if (_board > 0) 'board': '$_board'}),
        1 => GkApi.notes('tasks', {'view': _tasks, if (_q.text.trim().isNotEmpty) 'q': _q.text.trim()}),
        _ => GkApi.notes('reminders'),
      };
      if (!mounted || run != _run) return;
      setState(() => _j = j);
      if (_tab == 0 && _view == 'all' && _q.text.isEmpty && _folder == 0 && _tag == 0) Saved.write('notes', j);
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again');
    }
    if (mounted && run == _run) setState(() => _busy = false);
  }

  Future<void> _older() async {
    final run = _run, page = (_j['page'] as int? ?? 1) + 1;
    setState(() => _busy = true);
    try {
      final j = await GkApi.notes('list', {'view': _view, 'sort': _sort, 'page': '$page', if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_folder > 0) 'folder': '$_folder', if (_tag > 0) 'tag': '$_tag', if (_board > 0) 'board': '$_board'});
      if (mounted && run == _run) setState(() => _j = {...j, 'notes': [..._maps(_j['notes']), ..._maps(j['notes'])]});
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted && run == _run) setState(() => _busy = false);
  }

  void _to(int i) { setState(() { _tab = i; _j = {}; }); _load(); }

  Future<void> _new() async {
    if (_tab == 0) await Native.push(const NotePage(0));
    if (_tab == 1) await _task({});
    if (_tab == 2) await _remind();
    if (mounted) { _load(); _boot(); }
  }

  Future<void> _remind() async {
    final t = await askText(context, 'Remind me about', lines: 1, max: 200, button: 'Next');
    if (t == null || t.isEmpty || !mounted) return;
    final d = await pickTime(context, days: 365);
    if (d == null || !mounted) return;
    try { await GkApi.notes('remind', {'title': t, 'at': '${_day(d)}T${_two(d.hour)}:${_two(d.minute)}'}); if (mounted) Native.say(context, 'Reminder set'); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _task(Json x) async {
    final t = TextEditingController(text: '${x['title'] ?? ''}'), d = TextEditingController(text: '${x['description'] ?? ''}');
    var pri = x['priority'] as int? ?? 2, due = '${x['due'] ?? ''}', rep = '${x['repeat'] ?? 'none'}';
    final a = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, useRootNavigator: true, builder: (c) => StatefulBuilder(builder: (c, set) => SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(x.isEmpty ? 'New task' : 'Task', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))), if (x.isNotEmpty) IconButton(tooltip: 'Delete task', onPressed: () => Navigator.pop(c, 'delete'), icon: const Icon(Icons.delete_outline))]),
        const SizedBox(height: 10),
        TextField(controller: t, autofocus: x.isEmpty, maxLength: 255, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'What to do', counterText: '')),
        const SizedBox(height: 10),
        TextField(controller: d, minLines: 2, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Details (optional)')),
        const SizedBox(height: 10),
        const Text('Priority', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, children: [for (final (n, l) in const [(1, 'Low'), (2, 'Normal'), (3, 'High'), (4, 'Urgent')]) ChoiceChip(label: Text(l), selected: pri == n, onSelected: (_) => set(() => pri = n))]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () async { final p = await showDatePicker(context: c, initialDate: DateTime.tryParse(due) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100)); if (p != null) set(() => due = _day(p)); }, icon: const Icon(Icons.event, size: 18), label: Text(due.isEmpty ? 'Due date' : due))),
          if (due.isNotEmpty) IconButton(tooltip: 'No due date', onPressed: () => set(() { due = ''; rep = 'none'; }), icon: const Icon(Icons.close)),
        ]),
        if (due.isNotEmpty) Wrap(spacing: 8, children: [for (final (k, l) in const [('none', 'Once'), ('daily', 'Every day'), ('weekdays', 'Weekdays'), ('weekly', 'Every week'), ('monthly', 'Every month'), ('yearly', 'Every year')]) ChoiceChip(label: Text(l), selected: rep == k, onSelected: (_) => set(() => rep = k))]),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Save'))),
      ])),
    ))));
    if (a == null || !mounted) return;
    try {
      if (a == 'delete') {
        if (!await sure(context, 'Delete this task?', 'Delete')) return;
        await GkApi.notes('task_delete', {'id': '${x['id']}'});
      } else {
        await GkApi.notes('task_save', {if (x['id'] != null) 'id': '${x['id']}', 'title': t.text, 'description': d.text, 'priority': '$pri', 'due': due, 'repeat': due.isEmpty ? 'none' : rep, if (x['start'] != null) 'start': '${x['start']}', if (x['folder'] != null) 'folder': '${x['folder']}', if (x['note'] != null) 'note': '${x['note']}', 'checklist': jsonEncode(x['checklist'] ?? [])});
      }
      _load();
      _boot();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  int _n(String k) => (_side['counts'] as Map?)?[k] as int? ?? 0;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('GoNotes'), actions: [
        PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => v == 'board' ? _boards() : v == 'settings' ? Native.push(const NotesSettingsPage()) : Native.open('${AppConfig.site}/gonotes#/$v'), itemBuilder: (_) => const [PopupMenuItem(value: 'board', child: Text('Boards')), PopupMenuItem(value: 'calendar', child: Text('GoCalendar')), PopupMenuItem(value: 'budget', child: Text('GoBudget')), PopupMenuItem(value: 'resume', child: Text('GoResume')), PopupMenuItem(value: 'settings', child: Text('Settings'))]),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: _new, icon: const Icon(Icons.add), label: Text(const ['New note', 'New task', 'New reminder'][_tab])),
      body: Column(children: [
        TopTabs([('Notes', 0), ('Tasks', _n('late')), ('Reminders', _n('reminders'))], _tab, _to),
        if (_busy) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 90), children: [
              if (_tab < 2) Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 4), child: TextField(controller: _q, textInputAction: TextInputAction.search, onSubmitted: (_) => _load(), decoration: InputDecoration(isDense: true, filled: true, fillColor: c.surface, hintText: _tab == 0 ? 'Search notes' : 'Search tasks', prefixIcon: const Icon(Icons.search), suffixIcon: _q.text.isEmpty ? null : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close), onPressed: () { _q.clear(); _load(); })))),
              ..._error != null && _j.isEmpty ? [Padding(padding: const EdgeInsets.all(40), child: Center(child: TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center))))] : switch (_tab) { 0 => _notes(), 1 => _list(c), _ => _rems(c) },
            ]),
          ),
        ),
      ]),
    );
  }

  void _toBoard(int id) { _board = id; _view = id > 0 ? 'board' : 'all'; _folder = 0; _tag = 0; }

  /// Boards: a page of notes that belong together.
  Future<void> _boards() async {
    final l = _maps(_side['boards']);
    final v = await chooseOne(context, 'Boards', [for (final b in l) ['${b['id']}', '${b['name']}'], ['new', '+ New board'], if (_board > 0) ['name', 'Rename this board'], if (_board > 0) ['gone', 'Delete this board']], '$_board');
    if (v == null || !mounted) return;
    try {
      if (v == 'new' || v == 'name') {
        final n = await askText(context, v == 'new' ? 'New board' : 'Rename board', text: v == 'new' ? '' : '${l.where((b) => b['id'] == _board).firstOrNull?['name'] ?? ''}', lines: 1, max: 80);
        if (n == null || n.isEmpty || !mounted) return;
        final j = await GkApi.notes('board_save', {'id': v == 'new' ? '0' : '$_board', 'name': n});
        if (!mounted) return;
        setState(() { _side = {..._side, ...j}; _tab = 0; _toBoard(int.tryParse('${j['id']}') ?? _board); _j = {}; });
      } else if (v == 'gone') {
        if (!await sure(context, 'Delete this board?', 'Delete', text: 'The notes on it are kept.')) return;
        final j = await GkApi.notes('board_delete', {'id': '$_board'});
        if (!mounted) return;
        setState(() { _side = {..._side, ...j}; _toBoard(0); _j = {}; });
      } else {
        setState(() { _tab = 0; _toBoard(int.parse(v)); _j = {}; });
      }
      _load();
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  List<Widget> _notes() {
    final l = _maps(_j['notes']);
    void go(VoidCallback f) { setState(f); _load(); }
    return [
      Pills([
        for (final (k, t) in const [('all', 'All'), ('favorites', 'Favorites'), ('saved', 'Saved posts'), ('archived', 'Archived'), ('trash', 'Trash')]) (_n(k) > 0 && k != 'all' ? '$t (${_n(k)})' : t, _view == k && _folder == 0 && _tag == 0, () => go(() { _view = k; _folder = 0; _tag = 0; _board = 0; })),
        for (final f in _maps(_side['boards'])) ('▦ ${f['name']}', _board == f['id'], () => go(() => _toBoard(_board == f['id'] ? 0 : f['id'] as int))),
        for (final f in _maps(_side['folders'])) ('📁 ${f['name']}', _folder == f['id'], () => go(() { _folder = _folder == f['id'] ? 0 : f['id'] as int; })),
        for (final f in _maps(_side['tags'])) ('#${f['name']}', _tag == f['id'], () => go(() { _tag = _tag == f['id'] ? 0 : f['id'] as int; })),
      ]),
      Pills([for (final (k, t) in const [('updated', 'Last changed'), ('created', 'Newest'), ('title', 'A to Z'), ('due', 'Due date')]) (t, _sort == k, () => go(() => _sort = k))]),
      if (l.isEmpty && !_busy) const Nothing(icon: Icons.sticky_note_2_outlined, title: 'No notes here yet', text: 'Tap New note to write one. Only you can see it.'),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final side in [0, 1]) Expanded(child: Column(children: [for (final (i, n) in l.indexed) if (i % 2 == side) _card(n)])),
        ]),
      ),
      if (_j['more'] == true) TextButton(onPressed: _busy ? null : _older, child: const Text('Show more')),
    ];
  }

  Widget _card(Json n) {
    final c = Theme.of(context).colorScheme, items = (n['items'] as List? ?? []).whereType<List>().toList();
    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: _ink(context, '${n['color']}'), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.outlineVariant.withValues(alpha: .6))),
      clipBehavior: Clip.antiAlias,
      child: Material(type: MaterialType.transparency, child: InkWell(
        onTap: () async { await Native.push(NotePage(n['id'] as int, trash: n['deleted_at'] != null)); if (mounted) { _load(); _boot(); } },
        child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: Text('${n['title']}'.isEmpty ? 'Untitled' : '${n['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))), if (n['pinned'] == 1) const Icon(Icons.push_pin, size: 15), if (n['favorite'] == 1) const Icon(Icons.star, size: 16, color: Color(0xFFB45309))]),
          for (final x in items.take(5)) Padding(padding: const EdgeInsets.only(top: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(x[2] == 1 ? Icons.check_box_outlined : Icons.check_box_outline_blank, size: 16), const SizedBox(width: 4), Expanded(child: Text('${x[1]}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, decoration: x[2] == 1 ? TextDecoration.lineThrough : null)))])),
          if ('${n['text']}'.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${n['text']}'.trim(), maxLines: 6, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.4, color: c.onSurfaceVariant))),
          if ((n['total'] as int? ?? 0) > 0) Padding(padding: const EdgeInsets.only(top: 5), child: Text('${n['done']} of ${n['total']} done', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
          if (n['due'] != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text('Due ${n['due']}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
        ])),
      )),
    );
  }

  List<Widget> _list(ColorScheme c) {
    final l = _maps(_j['tasks']), t = _j['tally'] as Map? ?? {}, today = '${_j['today'] ?? ''}';
    return [
      Pills([for (final (k, n) in const [('open', 'To do'), ('today', 'Today'), ('upcoming', 'Upcoming'), ('overdue', 'Overdue'), ('completed', 'Completed')]) ((t[k] as int? ?? 0) > 0 ? '$n (${t[k]})' : n, _tasks == k, () { setState(() => _tasks = k); _load(); })]),
      if (l.isEmpty && !_busy) const Nothing(icon: Icons.task_alt, title: 'No tasks here', text: 'Tap New task to add one.'),
      if (l.isNotEmpty)
        Container(decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(10, 6, 10, 0), clipBehavior: Clip.antiAlias, child: Material(type: MaterialType.transparency, child: Column(children: [
          for (final x in l)
            ListTile(
              leading: Checkbox(value: x['done_at'] != null, onChanged: (v) async { setState(() => x['done_at'] = v == true ? 'now' : null); try { final a = await GkApi.notes('task_done', {'id': '${x['id']}', 'on': v == true ? '1' : '0'}); if (mounted && a['next'] != null) Native.say(context, 'Next one: ${a['next']}'); _load(); _boot(); } catch (e) { if (mounted) { setState(() => x['done_at'] = v == true ? null : 'now'); Native.say(context, e); } } }),
              title: Text('${x['title']}', style: TextStyle(fontWeight: FontWeight.w600, decoration: x['done_at'] != null ? TextDecoration.lineThrough : null)),
              subtitle: x['due'] == null && '${x['description']}'.isEmpty ? null : Text([if (x['due'] != null) 'Due ${x['due']}', if ('${x['description'] ?? ''}'.isNotEmpty) '${x['description']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: x['done_at'] == null && x['due'] != null && '${x['due']}'.compareTo(today) < 0 ? c.error : null)),
              trailing: (x['priority'] as int? ?? 2) > 2 ? Icon(Icons.flag, size: 18, color: x['priority'] == 4 ? const Color(0xFFDC2626) : const Color(0xFFB45309)) : null,
              onTap: () => _task(x),
            ),
        ]))),
    ];
  }

  List<Widget> _rems(ColorScheme c) {
    final due = _maps(_j['due']), up = _maps(_j['upcoming']);
    Future<void> act(String a, Json x, [Map<String, String> b = const {}]) async { try { await GkApi.notes(a, {'id': '${x['id']}', ...b}); _load(); _boot(); } catch (e) { if (mounted) Native.say(context, e); } }
    Widget box(List<Json> l, bool now) => Container(decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(10, 0, 10, 8), clipBehavior: Clip.antiAlias, child: Material(type: MaterialType.transparency, child: Column(children: [
          for (final x in l)
            ListTile(
              leading: Icon(now ? Icons.notifications_active_outlined : Icons.alarm, color: now ? c.error : c.primary),
              title: Text('${x['title']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${x['local']}'.replaceFirst('T', ' · ')),
              trailing: PopupMenuButton<String>(tooltip: 'Options', onSelected: (v) => v == 'later' ? act('rem_snooze', x, {'minutes': '60'}) : act(v, x), itemBuilder: (_) => [if (now) const PopupMenuItem(value: 'rem_dismiss', child: Text('Done')), if (now) const PopupMenuItem(value: 'later', child: Text('In 1 hour')), const PopupMenuItem(value: 'rem_delete', child: Text('Delete'))]),
              onTap: (x['note'] as int? ?? 0) > 0 ? () => Native.push(NotePage(x['note'] as int)) : null,
            ),
        ])));
    return [
      if (due.isEmpty && up.isEmpty && !_busy) const Nothing(icon: Icons.alarm, title: 'No reminders', text: 'Tap New reminder. GoKonek sends you a notification at that time.'),
      if (due.isNotEmpty) ...[headline('Now'), box(due, true)],
      if (up.isNotEmpty) ...[headline('Coming up'), box(up, false)],
    ];
  }
}

class _Line {
  String kind; // p, h, li, check
  bool done;
  final TextEditingController t;
  final FocusNode f = FocusNode();
  _Line(this.kind, String s, [this.done = false]) : t = TextEditingController(text: s);
  void dispose() { t.dispose(); f.dispose(); }
}

/// One note: title, lines and checklists, colour, favourite, reminder. It saves by itself.
class NotePage extends StatefulWidget {
  final int id;
  final bool trash;
  const NotePage(this.id, {super.key, this.trash = false});
  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  final _title = TextEditingController();
  final _l = <_Line>[];
  late int _id = widget.id;
  int _ver = 0;
  late final _key = 'app${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
  Json _n = {};
  bool _busy = false, _dirty = false, _rich = false;
  String? _error;
  String _html = '';

  @override
  void initState() { super.initState(); if (_id == 0) { _l.add(_Line('p', '')); } else { _load(); } }

  @override
  void dispose() {
    _title.dispose();
    for (final x in _l) { x.dispose(); }
    super.dispose();
  }

  static String _plain(String s) => s.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&nbsp;', ' ').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&amp;', '&');
  static String _safe(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);

  void _parse(String h) {
    // tables, pictures, links and styled words belong to the website's own editor: here they are only shown
    _rich = RegExp(r'<(?!/?(p|div|br|ul|li|h[1-3])\b)[a-z/]', caseSensitive: false).hasMatch(h) || RegExp(r'<li\b[^>]*>(?:(?!</li>).)*<(ul|p|div)\b', dotAll: true).hasMatch(h);
    for (final x in _l) { x.dispose(); }
    _l.clear();
    final check = <int>[];
    for (final m in RegExp(r'<ul class="gn-check"[^>]*>.*?</ul>', dotAll: true).allMatches(h)) { check.addAll([m.start, m.end]); }
    var at = 0;
    void words(String s) { for (final p in s.replaceAll('\n', ' ').split(RegExp(r'<br\s*/?>|</p>|</div>|</blockquote>|</pre>|</tr>', caseSensitive: false))) { final t = _plain(p).trim(); if (t.isNotEmpty) _l.add(_Line('p', t)); } }
    for (final m in RegExp(r'<(li|h[1-3])\b([^>]*)>(.*?)</\1>', dotAll: true, caseSensitive: false).allMatches(h)) {
      words(h.substring(at, m.start));
      final li = m[1]!.toLowerCase() == 'li';
      var inside = false;
      for (var i = 0; i < check.length; i += 2) { if (m.start > check[i] && m.start < check[i + 1]) inside = true; }
      _l.add(_Line(!li ? 'h' : inside ? 'check' : 'li', _plain(m[3]!).trim(), m[2]!.contains('data-done')));
      at = m.end;
    }
    words(h.substring(at));
    if (_l.isEmpty) _l.add(_Line('p', ''));
  }

  /// Adds words under a styled note. What is there already is not touched.
  Future<void> _more() async {
    final t = await askText(context, 'Add to this note', lines: 6, max: 5000, button: 'Add');
    if (t == null || t.trim().isEmpty || !mounted) return;
    setState(() { _html = '$_html${t.trim().split('\n').map((x) => '<p>${_safe(x)}</p>').join()}'; _dirty = true; _parse(_html); });
    if (await _save() && mounted) Native.say(context, 'Added');
  }

  Future<void> _simple() async {
    if (!await sure(context, 'Change to a simple note?', 'Change', text: 'You can then edit every line here. Pictures, links, tables and styled words in this note are removed; the words stay.')) return;
    setState(() { _rich = false; _dirty = true; });
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final n = Map<String, dynamic>.from((await GkApi.notes('get', {'id': '$_id'}))['note'] as Map);
      if (!mounted) return;
      setState(() { _n = n; _ver = n['version'] as int? ?? 0; _title.text = '${n['title']}'; _html = '${n['body']}'; _parse(_html); _dirty = false; });
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again');
    }
  }

  String _body() {
    final b = StringBuffer();
    for (var i = 0; i < _l.length; i++) {
      final x = _l[i], s = _safe(x.t.text.trim());
      if (x.kind == 'li' || x.kind == 'check') {
        final first = i == 0 || _l[i - 1].kind != x.kind, last = i == _l.length - 1 || _l[i + 1].kind != x.kind;
        if (first) b.write(x.kind == 'check' ? '<ul class="gn-check">' : '<ul>');
        b.write('<li${x.kind == 'check' && x.done ? ' data-done="1"' : ''}>$s</li>');
        if (last) b.write('</ul>');
      } else if (x.kind == 'h') { b.write('<h2>$s</h2>'); } else { b.write('<p>${x.t.text.split('\n').map(_safe).join('<br>')}</p>'); }
    }
    return b.toString();
  }

  Future<bool> _save() async {
    if (!_dirty || _busy) return true;
    if (_id == 0 && _title.text.trim().isEmpty && _l.every((x) => x.t.text.trim().isEmpty)) return true;
    setState(() => _busy = true);
    try {
      final a = await GkApi.notes('save', {'id': '$_id', 'version': '$_ver', 'key': _key, 'title': _title.text, 'body': _rich ? _html : _body(), if (_id == 0 && _n['color'] != null) 'color': '${_n['color']}'});
      _id = a['id'] as int? ?? (a['note'] as Map?)?['id'] as int? ?? _id;
      _ver = a['version'] as int? ?? (a['note'] as Map?)?['version'] as int? ?? _ver + 1;
      _dirty = false;
      if (mounted) setState(() => _busy = false);
      return true;
    } catch (e) {
      if (mounted) { setState(() => _busy = false); Native.say(context, e); }
      return false;
    }
  }

  Future<void> _meta(Map<String, String> m) async {
    if (_id == 0) { if (m['color'] != null) setState(() { _n['color'] = m['color']; _dirty = true; }); if (!await _save() || _id == 0) return; if (m['color'] != null) return; }
    try { final a = await GkApi.notes('meta', {'id': '$_id', ...m}); if (mounted) setState(() => _n = {..._n, ...Map<String, dynamic>.from(a['note'] as Map)}); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _bulk(String op, String said) async {
    if (!await _save() || _id == 0 || !mounted) return;
    try { await GkApi.notes('bulk', {'ids': '$_id', 'op': op}); if (!mounted) return; Native.say(context, said); Navigator.of(context).pop(); } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _onBoard() async {
    if (!await _save() || _id == 0 || !mounted) return;
    try {
      final l = _maps((await GkApi.notes('side'))['boards']);
      if (!mounted) return;
      final v = await chooseOne(context, 'Put on a board', [for (final b in l) ['${b['id']}', '${b['name']}'], ['0', 'Not on a board']], '${_n['board'] ?? 0}');
      if (v == null) return;
      await GkApi.notes('bulk', {'ids': '$_id', 'op': 'board', 'value': v});
      _n['board'] = int.parse(v);
      if (mounted) Native.say(context, 'Moved');
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _remind() async {
    if (!await _save() || _id == 0 || !mounted) return Native.say(context, 'Write something first.');
    final d = await pickTime(context, days: 365);
    if (d == null || !mounted) return;
    try { await GkApi.notes('remind', {'note': '$_id', 'at': '${_day(d)}T${_two(d.hour)}:${_two(d.minute)}'}); if (mounted) Native.say(context, 'Reminder set'); } catch (e) { if (mounted) Native.say(context, e); }
  }

  void _add(String kind, [int? after]) {
    final x = _Line(kind, '');
    setState(() { _l.insert(after == null ? _l.length : after + 1, x); _dirty = true; });
    WidgetsBinding.instance.addPostFrameCallback((_) => x.f.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, color = '${_n['color'] ?? 'white'}', fav = _n['favorite'] == 1, pin = _n['pinned'] == 1;
    final ready = _id == 0 || _n.isNotEmpty || _l.isNotEmpty;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final nav = Navigator.of(context);
        if (await _save() || !mounted || await sure(context, 'Leave without saving?', 'Leave')) nav.pop();
      },
      child: Scaffold(
        backgroundColor: _ink(context, color),
        appBar: AppBar(backgroundColor: _ink(context, color), title: Text(_busy ? 'Saving…' : widget.trash ? 'In the Trash' : 'Note'), actions: widget.trash ? [
          TextButton(onPressed: () => _bulk('restore', 'Restored'), child: const Text('Restore')),
        ] : [
          IconButton(tooltip: fav ? 'Remove from favorites' : 'Favorite', onPressed: () => _meta({'favorite': fav ? '0' : '1'}), icon: Icon(fav ? Icons.star : Icons.star_border)),
          IconButton(tooltip: 'Remind me', onPressed: _remind, icon: const Icon(Icons.alarm_add_outlined)),
          PopupMenuButton<String>(tooltip: 'More', onSelected: (v) => switch (v) { 'pin' => _meta({'pinned': pin ? '0' : '1'}), 'simple' => _simple(), 'pdf' => openFile(context, '${AppConfig.site}/content/plugins/gonotes/export.php?note=$_id&format=pdf'), 'archive' => _bulk('archive', 'Archived'), 'board' => _onBoard(), _ => _bulk('trash', 'Moved to the Trash') }, itemBuilder: (_) => [PopupMenuItem(value: 'pin', child: Text(pin ? 'Unpin' : 'Pin to the top')), const PopupMenuItem(value: 'board', child: Text('Put on a board')), const PopupMenuItem(value: 'archive', child: Text('Archive')), if (_rich) const PopupMenuItem(value: 'simple', child: Text('Change to a simple note')), if (_id > 0) const PopupMenuItem(value: 'pdf', child: Text('Save as PDF')), const PopupMenuItem(value: 'trash', child: Text('Move to the Trash'))]),
        ]),
        body: !ready
            ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!)))
            : Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(18, 6, 10, 30), children: [
                    TextField(controller: _title, readOnly: widget.trash, onChanged: (_) => _dirty = true, maxLength: 255, maxLines: null, textCapitalization: TextCapitalization.sentences, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800), decoration: const InputDecoration(border: InputBorder.none, hintText: 'Title', counterText: '')),
                    if (_rich) Container(margin: const EdgeInsets.only(bottom: 10, right: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)), child: Row(children: [const Expanded(child: Text('This note has pictures, links or styled text. It stays as it is; you can add more below it.', style: TextStyle(fontSize: 13))), TextButton(onPressed: _more, child: const Text('Add text'))])),
                    for (final (i, x) in _l.indexed) _row(c, i, x),
                  ]),
                ),
                if (!widget.trash)
                  SafeArea(
                    top: false,
                    child: SizedBox(height: 52, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                      if (!_rich) for (final (k, i, t) in const [('p', Icons.notes, 'Add text'), ('check', Icons.check_box_outlined, 'Add checklist'), ('li', Icons.format_list_bulleted, 'Add list'), ('h', Icons.title, 'Add heading')]) IconButton(tooltip: t, onPressed: () => _add(k), icon: Icon(i)),
                      for (final e in _paper.entries) Center(child: Tooltip(message: e.key, child: InkWell(customBorder: const CircleBorder(), onTap: () => _meta({'color': e.key}), child: Container(width: 32, height: 32, margin: const EdgeInsets.symmetric(horizontal: 5), decoration: BoxDecoration(color: e.value, shape: BoxShape.circle, border: Border.all(width: color == e.key ? 3 : 1, color: color == e.key ? c.primary : Colors.black26)))))),
                    ])),
                  ),
              ]),
      ),
    );
  }

  Widget _row(ColorScheme c, int i, _Line x) => Row(key: ObjectKey(x), crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (x.kind == 'check') Checkbox(value: x.done, onChanged: widget.trash || _rich ? null : (v) => setState(() { x.done = v == true; _dirty = true; })),
        if (x.kind == 'li') const Padding(padding: EdgeInsets.fromLTRB(8, 12, 10, 0), child: Icon(Icons.circle, size: 7)),
        Expanded(
          child: TextField(
            controller: x.t, focusNode: x.f, readOnly: widget.trash || _rich, onChanged: (_) => _dirty = true, maxLines: x.kind == 'p' ? null : 1, minLines: 1, textCapitalization: TextCapitalization.sentences,
            textInputAction: x.kind == 'p' ? TextInputAction.newline : TextInputAction.next,
            onSubmitted: x.kind == 'p' ? null : (s) { if (s.trim().isEmpty) { setState(() { x.kind = 'p'; _dirty = true; }); } else { _add(x.kind == 'h' ? 'p' : x.kind, i); } },
            style: TextStyle(fontSize: x.kind == 'h' ? 18 : 15.5, height: 1.45, fontWeight: x.kind == 'h' ? FontWeight.w700 : null, decoration: x.done ? TextDecoration.lineThrough : null),
            decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: x.kind == 'p' ? (i == 0 && _l.length == 1 ? 'Write a note…' : '') : x.kind == 'h' ? 'Heading' : 'List item'),
          ),
        ),
        if (_l.length > 1 && !widget.trash && !_rich) IconButton(tooltip: 'Remove line', visualDensity: VisualDensity.compact, icon: Icon(Icons.close, size: 16, color: c.onSurfaceVariant), onPressed: () => setState(() { _l.removeAt(i).dispose(); _dirty = true; })),
      ]);
}

/// Settings of GoNotes: how reminders reach the member, when they ring, and how notes look.
class NotesSettingsPage extends StatefulWidget {
  const NotesSettingsPage({super.key});
  @override
  State<NotesSettingsPage> createState() => _NotesSettingsPageState();
}

class _NotesSettingsPageState extends State<NotesSettingsPage> {
  Json? _p;
  String? _error;
  num _used = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = Map<String, dynamic>.from((await GkApi.notes('prefs'))['prefs'] as Map), u = await GkApi.notes('usage');
      if (mounted) setState(() { _p = p; _used = (u['used'] as num?) ?? 0; });
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again');
    }
  }

  Future<void> _put(String k, String v) async {
    try {
      final p = Map<String, dynamic>.from((await GkApi.notes('prefs', {k: v}))['prefs'] as Map);
      if (mounted) { setState(() => _p = p); Native.say(context, 'Saved'); }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Widget _sw(String k, String t, [String? s]) => SwitchListTile(value: _p![k] == true, title: Text(t), subtitle: s == null ? null : Text(s), onChanged: (v) => _put(k, v ? '1' : '0'));
  Widget _sel(String k, String t, List<List> o) => ListTile(title: Text(t), subtitle: Text('${o.where((x) => '${x[0]}' == '${_p![k]}').firstOrNull?[1] ?? _p![k]}'), trailing: const Icon(Icons.chevron_right), onTap: () async { final v = await chooseOne(context, t, o, '${_p![k]}'); if (v != null) _put(k, v); });
  Widget _time(String k, String t) => ListTile(title: Text(t), subtitle: Text(_say('${_p![k]}')), trailing: const Icon(Icons.schedule), onTap: () async {
        final x = '${_p![k]}'.split(':'), v = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(x.first) ?? 8, minute: int.tryParse(x.last) ?? 0));
        if (v != null) _put(k, '${_two(v.hour)}:${_two(v.minute)}');
      });
  String _say(String s) { final x = s.split(':'), h = int.tryParse(x.first) ?? 0; return '${h % 12 == 0 ? 12 : h % 12}:${x.last} ${h < 12 ? 'AM' : 'PM'}'; }

  Widget _box(String t, List<Widget> l) => Container(margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))), ...l])));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('GoNotes settings')),
        body: _p == null
            ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
            : ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                _box('How reminders reach me', [
                  _sw('notify_bell', 'GoKonek notifications'),
                  _sw('notify_phone', 'This phone', 'Rings even when the app is closed'),
                  _sw('notify_email', 'Email'),
                  ListTile(title: const Text('Send a test'), subtitle: const Text('It rings in about 1 minute'), trailing: const Icon(Icons.notifications_active_outlined), onTap: () async { try { await GkApi.notes('rem_test'); if (context.mounted) Native.say(context, 'Test sent. It rings in about 1 minute.'); } catch (e) { if (context.mounted) Native.say(context, e); } }),
                ]),
                _box('When reminders ring', [
                  _time('remind_time', 'My usual reminder time'),
                  _sel('auto_remind', 'Remind me about task due dates', const [['off', 'Do not add'], ['0', 'On the due date'], ['1', '1 day before'], ['2', '2 days before'], ['7', '1 week before']]),
                  _sw('quiet', 'Quiet hours', 'Reminders wait until quiet hours end'),
                  if (_p!['quiet'] == true) ...[_time('quiet_from', 'Quiet from'), _time('quiet_to', 'Quiet until')],
                  _sw('summary', 'Daily summary', 'One notification with your tasks and reminders'),
                  if (_p!['summary'] == true) _time('summary_time', 'Summary time'),
                ]),
                _box('Notes', [
                  _sel('color', 'Color of new notes', [for (final e in _paper.keys) [e, '${e[0].toUpperCase()}${e.substring(1)}']]),
                  _sw('to_board', 'Put new notes on my board'),
                ]),
                _box('My data', [
                  ListTile(title: const Text('File storage'), subtitle: Text('${(_used / 1048576).toStringAsFixed(1)} MB used')),
                  ListTile(title: const Text('Download all my notes'), subtitle: const Text('A ZIP file with your notes and attachments'), trailing: const Icon(Icons.download_outlined), onTap: () => openFile(context, '${AppConfig.site}/content/plugins/gonotes/export.php?all=1&format=zip')),
                ]),
              ]),
      );
}
