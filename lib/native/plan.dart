import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'widgets.dart';
import 'files.dart';
import 'site.dart';

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Json _map(dynamic m) => m is Map ? Map<String, dynamic>.from(m) : {};
String _two(int n) => '$n'.padLeft(2, '0');
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
const _mon = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String _nice(String? d) { final x = DateTime.tryParse(d ?? ''); return x == null ? '' : '${_mon[x.month - 1].substring(0, 3)} ${x.day}${x.year == DateTime.now().year ? '' : ', ${x.year}'}'; }
String _key() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${math.Random().nextInt(1 << 30).toRadixString(36)}'.padRight(12, '0');
String peso(num v) {
  final s = v.abs().toStringAsFixed(2).split('.'), b = StringBuffer();
  for (var i = 0; i < s[0].length; i++) { if (i > 0 && (s[0].length - i) % 3 == 0) b.write(','); b.write(s[0][i]); }
  return '${v < 0 ? '-' : ''}₱$b${s[1] == '00' ? '' : '.${s[1]}'}';
}

/// One line of a short form: text, long, money, date, time, yes or pick.
class Ask {
  final String k, label, type;
  final List<List> opts;
  final int max;
  const Ask(this.k, this.label, [this.type = 'text', this.opts = const [], this.max = 200]);
}

/// A short form from the bottom. [save] sends it; the form stays open and says why when the website refuses.
Future<bool> askForm(BuildContext context, String title, List<Ask> l, Map<String, String> now, Future<void> Function(Map<String, String>) save, {String button = 'Save'}) async =>
    await showModalBottomSheet<bool>(context: context, useRootNavigator: true, isScrollControlled: true, showDragHandle: true, builder: (_) => _AskForm(title, l, now, save, button)) == true;

class _AskForm extends StatefulWidget {
  final String title, button;
  final List<Ask> l;
  final Map<String, String> now;
  final Future<void> Function(Map<String, String>) save;
  const _AskForm(this.title, this.l, this.now, this.save, this.button);
  @override
  State<_AskForm> createState() => _AskFormState();
}

class _AskFormState extends State<_AskForm> {
  late final Map<String, String> _v = {for (final a in widget.l) a.k: widget.now[a.k] ?? (a.type == 'pick' ? '${a.opts.first[0]}' : '')};
  late final Map<String, TextEditingController> _t = {for (final a in widget.l) if (const ['text', 'long', 'money'].contains(a.type)) a.k: TextEditingController(text: _v[a.k])};
  bool _busy = false;
  String? _why;
  @override
  void dispose() { for (final t in _t.values) { t.dispose(); } super.dispose(); }

  Future<void> _go() async {
    setState(() { _busy = true; _why = null; });
    try {
      await widget.save({..._v, for (final e in _t.entries) e.key: e.value.text.trim()});
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) { if (mounted) setState(() { _busy = false; _why = e is GkError ? e.message : 'No connection. Please try again.'; }); }
  }

  Widget _field(Ask a) {
    final v = _v[a.k]!;
    switch (a.type) {
      case 'yes': return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(a.label), value: v == '1', onChanged: (x) => setState(() => _v[a.k] = x ? '1' : ''));
      case 'pick':
        return ListTile(contentPadding: EdgeInsets.zero, title: Text(a.label), subtitle: Text('${a.opts.where((o) => '${o[0]}' == v).firstOrNull?[1] ?? v}'), trailing: const Icon(Icons.expand_more), onTap: () async { final x = await chooseOne(context, a.label, a.opts, v); if (x != null && mounted) setState(() => _v[a.k] = x); });
      case 'date':
        return ListTile(contentPadding: EdgeInsets.zero, title: Text(a.label), subtitle: Text(v.isEmpty ? 'Choose a date' : _nice(v)), trailing: v.isEmpty ? const Icon(Icons.calendar_today_outlined) : IconButton(tooltip: 'Clear ${a.label}', icon: const Icon(Icons.close), onPressed: () => setState(() => _v[a.k] = '')), onTap: () async {
          final d = await showDatePicker(context: context, initialDate: DateTime.tryParse(v) ?? DateTime.now(), firstDate: DateTime(1990), lastDate: DateTime(2090));
          if (d != null && mounted) setState(() => _v[a.k] = _iso(d));
        });
      case 'time':
        if (_v['all_day'] == '1') return const SizedBox();
        return ListTile(contentPadding: EdgeInsets.zero, title: Text(a.label), subtitle: Text(v.isEmpty ? 'Choose a time' : v), trailing: const Icon(Icons.schedule), onTap: () async {
          final p = v.split(':'), t = await showTimePicker(context: context, initialTime: p.length == 2 ? TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])) : const TimeOfDay(hour: 9, minute: 0));
          if (t != null && mounted) setState(() => _v[a.k] = '${_two(t.hour)}:${_two(t.minute)}');
        });
    }
    final long = a.type == 'long', money = a.type == 'money';
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: _t[a.k], minLines: long ? 3 : 1, maxLines: long ? 8 : 1, maxLength: money ? 14 : a.max, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, keyboardType: money ? const TextInputType.numberWithOptions(decimal: true) : long ? TextInputType.multiline : null, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: a.label, prefixText: money ? '₱ ' : null)));
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, 14 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          for (final a in widget.l) _field(a),
          if (_why != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_why!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 4),
          FilledButton(onPressed: _busy ? null : _go, child: Padding(padding: const EdgeInsets.all(11), child: Text(_busy ? 'Saving…' : widget.button))),
        ])),
      ));
}

Widget _card(BuildContext c, List<Widget> l) => Container(margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), clipBehavior: Clip.antiAlias, decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)));
Widget _head(String t, [String? b, VoidCallback? f]) => Padding(padding: const EdgeInsets.fromLTRB(16, 8, 6, 0), child: Row(children: [Expanded(child: Text(t, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))), if (b != null) TextButton(onPressed: f, child: Text(b)) else const SizedBox(height: 40)]));
Widget _wrong(String? e, VoidCallback again) => Center(child: e == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: again, child: Text(e, textAlign: TextAlign.center))));
Future<String?> _export(BuildContext c, List<(String, IconData, String)> l) => showModalBottomSheet<String>(context: c, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [for (final x in l) ListTile(leading: Icon(x.$2), title: Text(x.$3), onTap: () => Navigator.pop(c, x.$1))])));
void _file(BuildContext c, String q) => openFile(c, '${AppConfig.site}/content/plugins/gonotes/export.php?$q');

/* ---------------- GoCalendar ---------------- */

const _kinds = {'event': (Icons.event, Color(0xFF2563EB)), 'task': (Icons.check_circle_outline, Color(0xFF0F766E)), 'note': (Icons.sticky_note_2_outlined, Color(0xFFB45309)), 'reminder': (Icons.notifications_outlined, Color(0xFF7C3AED)), 'bill': (Icons.receipt_long_outlined, Color(0xFFB91C1C)), 'birthday': (Icons.cake_outlined, Color(0xFFC2185B)), 'gokonek': (Icons.groups_outlined, Color(0xFFB4491F)), 'holiday': (Icons.flag_outlined, Color(0xFF15803D))};
const _repeat = [['none', 'Does not repeat'], ['daily', 'Every day'], ['weekdays', 'Monday to Friday'], ['weekly', 'Every week'], ['monthly', 'Every month'], ['yearly', 'Every year']];
const _remind = [['none', 'No reminder'], ['0', 'When it starts'], ['10', '10 minutes before'], ['60', '1 hour before'], ['1440', '1 day before'], ['10080', '1 week before']];

/// The member's events, tasks, notes, reminders, bills, birthdays and holidays, by month.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _m = DateTime(DateTime.now().year, DateTime.now().month);
  String _day = _iso(DateTime.now()), _today = _iso(DateTime.now());
  List<Json> _l = [];
  bool _done = false;
  String? _error;
  int _run = 0;

  @override
  void initState() { super.initState(); Saved.read('cal_${_iso(_m)}').then((j) { if (mounted && j != null && !_done) setState(() { _l = _maps(j['items']); _done = true; }); }); _load(); }

  DateTime get _from => _m.subtract(Duration(days: _m.weekday % 7));
  Future<void> _load() async {
    final run = ++_run, m = _m, a = _from, b = DateTime(a.year, a.month, a.day + 41);
    setState(() => _error = null);
    try {
      final j = await GkApi.notes('cal_feed', {'from': _iso(a), 'to': _iso(b)});
      if (!mounted || run != _run) return;
      setState(() { _l = _maps(j['items']); _today = '${j['today'] ?? _today}'; _done = true; });
      Saved.write('cal_${_iso(m)}', {'items': _l});
    } catch (e) { if (mounted && run == _run) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  void _move(int n) { setState(() { _m = DateTime(_m.year, _m.month + n); _l = []; _day = _iso(_m); }); _load(); }

  Future<void> _edit([Json e = const {}]) async {
    final a = '${e['start'] ?? '${_day}T09:00'}'.split('T'), b = '${e['end'] ?? '${_day}T10:00'}'.split('T');
    final ok = await askForm(context, e.isEmpty ? 'New event' : 'Event', const [Ask('title', 'What'), Ask('all_day', 'All day', 'yes'), Ask('d1', 'Starts', 'date'), Ask('t1', 'Start time', 'time'), Ask('d2', 'Ends', 'date'), Ask('t2', 'End time', 'time'), Ask('repeat', 'Repeats', 'pick', _repeat), Ask('until', 'Repeat until (optional)', 'date'), Ask('remind', 'Remind me', 'pick', _remind), Ask('place', 'Where (optional)'), Ask('details', 'Details (optional)', 'long', [], 5000)],
        {'title': '${e['title'] ?? ''}', 'all_day': e['all_day'] == 1 ? '1' : '', 'd1': a[0], 't1': a.length > 1 ? a[1] : '09:00', 'd2': b[0], 't2': b.length > 1 ? b[1] : '10:00', 'repeat': '${e['repeat'] ?? 'none'}', 'until': '${e['until'] ?? ''}', 'remind': '${e['remind'] ?? 'none'}', 'place': '${e['place'] ?? ''}', 'details': '${e['details'] ?? ''}'},
        (v) => GkApi.notes('cal_save', {if (e['id'] != null) 'id': '${e['id']}', 'title': v['title']!, 'all_day': v['all_day']!, 'start': '${v['d1']}T${v['t1']}', 'end': '${v['d2']!.isEmpty ? v['d1'] : v['d2']}T${v['t2']}', 'repeat': v['repeat']!, 'until': v['until']!, 'remind': v['remind']!, 'place': v['place']!, 'details': v['details']!, 'color': '${e['color'] ?? 'blue'}'}));
    if (ok) _load();
  }

  Future<void> _tap(Json x) async {
    if (x['event'] is Map) {
      final e = _map(x['event']);
      final v = await _export(context, const [('edit', Icons.edit_outlined, 'Open or change'), ('del', Icons.delete_outline, 'Delete')]);
      if (v == 'edit' && mounted) _edit(e);
      if (v == 'del' && mounted && await sure(context, 'Delete ${e['title']}?', 'Delete', text: e['repeat'] == 'none' ? null : 'Every repeat of it is deleted too.')) {
        try { await GkApi.notes('cal_delete', {'id': '${e['id']}'}); _load(); } catch (e) { if (mounted) Native.say(context, e); }
      }
      return;
    }
    final u = switch ('${x['type']}') { 'task' => '/gonotes#/tasks', 'note' => '/gonotes#/notes', 'reminder' => '/gonotes#/reminders', 'bill' => '/gonotes#/budget', _ => '' };
    if (u.isNotEmpty) { Native.open('${AppConfig.site}$u'); } else if ('${x['url'] ?? ''}'.isNotEmpty) { Native.open('${x['url']}'); }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, by = <String, List<Json>>{};
    for (final x in _l) { (by['${x['day']}'] ??= []).add(x); }
    final now = by[_day] ?? [], a = _from;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('GoCalendar'), actions: [
        TextButton(onPressed: () { final n = DateTime.now(); setState(() { _m = DateTime(n.year, n.month); _day = _iso(n); _l = []; }); _load(); }, child: const Text('Today')),
        IconButton(tooltip: 'Save to another calendar', icon: const Icon(Icons.ios_share), onPressed: () => _file(context, 'ics=1')),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('Event')),
      body: RefreshIndicator(onRefresh: _load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 90), children: [
        _card(context, [
          Row(children: [IconButton(tooltip: 'Month before', icon: const Icon(Icons.chevron_left), onPressed: () => _move(-1)), Expanded(child: Text('${_mon[_m.month - 1]} ${_m.year}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right), onPressed: () => _move(1))]),
          Row(children: [for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S']) Expanded(child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)))]),
          for (var w = 0; w < 6; w++) Row(children: [for (var i = 0; i < 7; i++) Expanded(child: Builder(builder: (_) {
            final d = DateTime(a.year, a.month, a.day + w * 7 + i), k = _iso(d), on = k == _day, l = by[k] ?? const <Json>[], red = l.any((x) => x['type'] == 'holiday') || i == 0;
            return InkWell(borderRadius: BorderRadius.circular(12), onTap: () => setState(() => _day = k), child: Container(
              height: 46, margin: const EdgeInsets.all(1),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: on ? c.primary : null, border: k == _today && !on ? Border.all(color: c.primary) : null),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${d.day}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? c.onPrimary : d.month != _m.month ? c.onSurfaceVariant.withValues(alpha: .5) : red ? c.error : c.onSurface)),
                SizedBox(height: 7, child: Row(mainAxisSize: MainAxisSize.min, children: [for (final x in l.take(3)) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(shape: BoxShape.circle, color: on ? c.onPrimary : Look.on(context, (_kinds['${x['type']}'] ?? _kinds['event']!).$2)))])),
              ]),
            ));
          }))]),
          const SizedBox(height: 8),
        ]),
        headline(_day == _today ? 'Today' : _nice(_day)),
        if (_error != null && !_done) TextButton(onPressed: _load, child: Text(_error!))
        else if (now.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(_done ? 'Nothing on this day.' : 'Loading…', style: TextStyle(color: c.onSurfaceVariant)))
        else _card(context, [for (final x in now) ListTile(leading: Icon((_kinds['${x['type']}'] ?? _kinds['event']!).$1, color: Look.on(context, (_kinds['${x['type']}'] ?? _kinds['event']!).$2)), title: Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, decoration: x['done'] == 1 ? TextDecoration.lineThrough : null)), subtitle: '${x['time'] ?? ''}${x['place'] ?? ''}${x['amount'] ?? ''}'.isEmpty ? null : Text([x['time'], x['place'], if (x['amount'] is num) peso(x['amount'] as num)].where((v) => v != null && '$v'.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => _tap(x))]),
      ])),
    );
  }
}

/* ---------------- GoBudget ---------------- */

const _out = ['Food', 'Groceries', 'Transport', 'Bills', 'Load and internet', 'Rent', 'Health', 'School', 'Shopping', 'Family', 'Fun', 'Other'], _in = ['Salary', 'Business', 'Sales', 'Gift', 'Other'];

/// Money in and out, bills, savings and debts. Only a private record: it never touches the wallet.
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});
  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  late String _ym = _iso(DateTime.now()).substring(0, 7);
  Json _j = {};
  int _tab = 0, _run = 0;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final run = ++_run;
    setState(() => _error = null);
    try { await GkApi.passes(); final j = await GkApi.notes('bud_month', {'month': _ym}); if (mounted && run == _run) setState(() => _j = j); } catch (e) { if (mounted && run == _run) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }
  void _move(int n) { final p = _ym.split('-').map(int.parse).toList(), d = DateTime(p[0], p[1] + n); setState(() { _ym = _iso(d).substring(0, 7); _j = {..._j, 'entries': []}; }); _load(); }
  Future<void> _do(String a, Map<String, String> b, [String? file]) async { try { await GkApi.notes(a, b, file); _load(); } catch (e) { if (mounted) Native.say(context, e); } }
  Future<void> _form(String t, List<Ask> l, Map<String, String> now, String action, {Map<String, String> more = const {}, String button = 'Save'}) async { if (await askForm(context, t, l, now, (v) => GkApi.notes(action, {...v, ...more}), button: button)) _load(); }
  num _n(dynamic v) => v is num ? v : 0;

  List<List> _cats(bool income) { final used = [for (final x in _j['used'] as List? ?? []) '$x']; return [for (final c in {...income ? _in : _out, ...used}) [c, c]]; }

  Future<void> _entry(bool income, [Json e = const {}]) => _form(e.isEmpty ? (income ? 'Money in' : 'Money out') : 'Change entry', [const Ask('amount', 'Amount', 'money'), Ask('category', 'Category', 'pick', [..._cats(income)]), const Ask('note', 'Note (optional)'), const Ask('day', 'Date', 'date')],
      {'amount': e.isEmpty ? '' : '${e['amount']}', 'category': '${e['category'] ?? (income ? _in : _out).first}', 'note': '${e['note'] ?? ''}', 'day': '${e['day'] ?? _j['today'] ?? _iso(DateTime.now())}'}, 'bud_entry', more: {'kind': income ? 'income' : 'expense', if (e['id'] != null) 'id': '${e['id']}' else 'key': _key()});
  Future<void> _bill([Json e = const {}]) => _form(e.isEmpty ? 'New bill' : 'Change bill', const [Ask('name', 'What bill', 'text', [], 100), Ask('amount', 'Amount', 'money'), Ask('due', 'Due date', 'date'), Ask('repeat', 'Repeats', 'pick', [['monthly', 'Every month'], ['weekly', 'Every week'], ['yearly', 'Every year'], ['none', 'Only once']]), Ask('remind', 'Remind me', 'pick', [['3', '3 days before'], ['1', '1 day before'], ['7', '1 week before'], ['0', 'On the due date'], ['none', 'No reminder']])],
      {'name': '${e['name'] ?? ''}', 'amount': '${e['amount'] ?? ''}', 'due': '${e['due'] ?? ''}', 'repeat': '${e['repeat'] ?? 'monthly'}', 'remind': '${e['remind'] ?? '3'}'}, 'bud_bill', more: {'category': '${e['category'] ?? 'Bills'}', if (e['id'] != null) 'id': '${e['id']}'});
  Future<void> _goal([Json e = const {}]) => _form(e.isEmpty ? 'New savings goal' : 'Change goal', [const Ask('name', 'Saving for', 'text', [], 100), const Ask('target', 'How much', 'money'), if (e.isEmpty) const Ask('saved', 'Already saved (optional)', 'money'), const Ask('by', 'By when (optional)', 'date')], {'name': '${e['name'] ?? ''}', 'target': '${e['target'] ?? ''}', 'by': '${e['by'] ?? ''}'}, 'bud_goal', more: {if (e['id'] != null) 'id': '${e['id']}'});
  Future<void> _debt([Json e = const {}]) => _form(e.isEmpty ? 'New debt' : 'Change debt', const [Ask('direction', 'Kind', 'pick', [['owe', 'I owe someone'], ['owed', 'Someone owes me']]), Ask('person', 'Who', 'text', [], 100), Ask('amount', 'Amount', 'money'), Ask('due', 'Due date (optional)', 'date'), Ask('note', 'Note (optional)')], {'direction': '${e['direction'] ?? 'owe'}', 'person': '${e['person'] ?? ''}', 'amount': '${e['amount'] ?? ''}', 'due': '${e['due'] ?? ''}', 'note': '${e['note'] ?? ''}'}, 'bud_debt', more: {if (e['id'] != null) 'id': '${e['id']}'});

  Future<void> _open(Json e) async {
    final f = _maps(e['files']);
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      for (final x in f.take(3)) ListTile(leading: const Icon(Icons.receipt_outlined), title: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => Navigator.pop(c, 'f:${x['url']}')),
      ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Change'), onTap: () => Navigator.pop(c, 'edit')),
      ListTile(leading: const Icon(Icons.add_a_photo_outlined), title: const Text('Add a receipt'), onTap: () => Navigator.pop(c, 'receipt')),
      ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete'), onTap: () => Navigator.pop(c, 'del')),
    ])));
    if (v == null || !mounted) return;
    if (v.startsWith('f:')) openFile(context, v.substring(2));
    if (v == 'edit') await _entry(e['kind'] == 'income', e);
    if (v == 'receipt') { final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, maxHeight: 1800, imageQuality: 85); if (x != null) await _do('bud_receipt', {'id': '${e['id']}'}, x.path); }
    if (v == 'del' && await sure(context, 'Delete this entry?', 'Delete', text: 'Its receipts are deleted too.')) await _do('bud_entry_delete', {'id': '${e['id']}'});
  }

  PopupMenuButton<String> _more(String what, VoidCallback edit, String del, Json x, {List<(String, String, VoidCallback)> extra = const []}) => PopupMenuButton<String>(tooltip: 'More for ${x['name'] ?? x['person']}', onSelected: (v) async {
        if (v == 'edit') return edit();
        for (final e in extra) { if (e.$1 == v) return e.$3(); }
        if (await sure(context, 'Delete this $what?', 'Delete')) _do(del, {'id': '${x['id']}'});
      }, itemBuilder: (_) => [for (final e in extra) PopupMenuItem(value: e.$1, child: Text(e.$2)), const PopupMenuItem(value: 'edit', child: Text('Change')), const PopupMenuItem(value: 'del', child: Text('Delete'))]);

  Widget _bar(num a, num b, Color col) => Padding(padding: const EdgeInsets.only(top: 6), child: LinearProgressIndicator(value: b <= 0 ? 0 : (a / b).clamp(0, 1).toDouble(), minHeight: 7, borderRadius: BorderRadius.circular(4), color: Look.on(context, col), backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, p = _ym.split('-').map(int.parse).toList(), t = _map(_j['total']), i = _n(t['income']), o = _n(t['expense']);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('GoBudget'), actions: [IconButton(tooltip: 'Save the report', icon: const Icon(Icons.ios_share), onPressed: _j.isEmpty ? null : () async { final v = await _export(context, const [('print', Icons.picture_as_pdf_outlined, 'PDF or print'), ('doc', Icons.description_outlined, 'Word'), ('csv', Icons.table_chart_outlined, 'Excel (CSV)')]); if (v != null) _file(context, 'budget=$_ym&format=$v'); })]),
      floatingActionButton: FloatingActionButton.extended(onPressed: _j.isEmpty ? null : () => switch (_tab) { 0 => _entry(false), 1 => _bill(), 2 => _goal(), _ => _debt() }, icon: const Icon(Icons.add), label: Text(const ['Money out', 'Bill', 'Goal', 'Debt'][_tab])),
      body: _j.isEmpty ? _wrong(_error, _load) : Column(children: [
        TopTabs(const [('Money', 0), ('Bills', 0), ('Savings', 0), ('Debts', 0)], _tab, (x) => setState(() => _tab = x)),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 90), children: switch (_tab) {
          0 => [
            _card(context, [
              Row(children: [IconButton(tooltip: 'Month before', icon: const Icon(Icons.chevron_left), onPressed: () => _move(-1)), Expanded(child: Text('${_mon[p[1] - 1]} ${p[0]}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))), IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right), onPressed: () => _move(1))]),
              Text(peso(i - o), textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: i < o ? c.error : null)),
              Text(i < o ? 'over what came in' : 'left this month', textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)),
              Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _entry(true), child: Text('+ In  ${peso(i)}', maxLines: 1, overflow: TextOverflow.ellipsis))), const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => _entry(false), child: Text('− Out  ${peso(o)}', maxLines: 1, overflow: TextOverflow.ellipsis))),
              ])),
            ]),
            if ((_j['trend'] as List? ?? []).isNotEmpty) _card(context, [_head('Last months'), _Bars([for (final r in _j['trend'] as List) if (r is List && r.length > 2) ('${r[0]}', _n(r[1]).toDouble(), _n(r[2]).toDouble())])]),
            if (_maps(_j['categories']).isNotEmpty) _card(context, [
              _head('Where it went', 'Set a limit', () async { final k = await chooseOne(context, 'Limit for', _cats(false), ''); if (k != null && context.mounted) await _form('Limit for $k', const [Ask('amount', 'A month (empty: no limit)', 'money')], {'amount': '${_maps(_j['limits']).where((x) => x['name'] == k).firstOrNull?['amount'] ?? ''}'}, 'bud_limit', more: {'category': k}); }),
              for (final x in _maps(_j['categories'])) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 10), child: Builder(builder: (_) {
                final lim = _n(_maps(_j['limits']).where((l) => l['name'] == x['name']).firstOrNull?['amount']), s = _n(x['sum']);
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis)), Text(lim > 0 ? '${peso(s)} of ${peso(lim)}' : peso(s), style: TextStyle(fontWeight: FontWeight.w700, color: lim > 0 && s > lim ? c.error : null))]), _bar(s, lim > 0 ? lim : o, lim > 0 && s > lim ? c.error : Look.blue)]);
              })),
            ]),
            headline('Entries'),
            if (_maps(_j['entries']).isEmpty) const Nothing(icon: Icons.savings_outlined, title: 'No entries this month', text: 'Add what you spent or earned today.')
            else _card(context, [for (final e in _maps(_j['entries'])) ListTile(leading: Icon(e['kind'] == 'income' ? Icons.south_west : Icons.north_east, color: Look.on(context, e['kind'] == 'income' ? const Color(0xFF15803D) : const Color(0xFFB91C1C))), title: Text('${e['category']}', maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text([_nice('${e['day']}'), if ('${e['note']}'.isNotEmpty) '${e['note']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis), trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (_maps(e['files']).isNotEmpty) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.attach_file, size: 16)), Text('${e['kind'] == 'income' ? '+' : '−'}${peso(_n(e['amount']))}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))]), onTap: () => _open(e))]),
          ],
          1 => [
            if (_maps(_j['bills']).isEmpty) const Nothing(icon: Icons.receipt_long_outlined, title: 'No bills yet', text: 'Add your bills and get reminded before they are due.')
            else _card(context, [for (final b in _maps(_j['bills'])) ListTile(
              title: Text('${b['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(b['active'] == 0 ? 'Paid' : '${peso(_n(b['amount']))} · ${'${b['due']}'.compareTo('${_j['today']}') < 0 ? 'late since' : 'due'} ${_nice('${b['due']}')}', style: TextStyle(color: b['active'] != 0 && '${b['due']}'.compareTo('${_j['today']}') < 0 ? c.error : null)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (b['active'] != 0) FilledButton.tonal(onPressed: () => _form('Paid ${b['name']}', const [Ask('amount', 'Amount', 'money'), Ask('day', 'Date', 'date')], {'amount': _n(b['amount']) > 0 ? '${b['amount']}' : '', 'day': '${_j['today']}'}, 'bud_bill_pay', more: {'id': '${b['id']}', 'due': '${b['due']}'}, button: 'Record payment'), child: const Text('Paid')), _more('bill', () => _bill(b), 'bud_bill_delete', b)]),
            )]),
          ],
          2 => [
            if (_maps(_j['goals']).isEmpty) const Nothing(icon: Icons.flag_outlined, title: 'No savings goals yet', text: 'Save for something: a phone, a trip, an emergency fund.')
            else for (final g in _maps(_j['goals'])) _card(context, [Padding(padding: const EdgeInsets.fromLTRB(16, 6, 4, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('${g['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))), _more('goal', () => _goal(g), 'bud_goal_delete', g, extra: [('take', 'Take some out', () => _form('Take from ${g['name']}', const [Ask('amount', 'Amount', 'money')], const {}, 'bud_goal_add', more: {'id': '${g['id']}', 'take': '1'}, button: 'Take out'))])]),
              Padding(padding: const EdgeInsets.only(right: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('${peso(_n(g['saved']))} of ${peso(_n(g['target']))}${g['by'] == null ? '' : ' · by ${_nice('${g['by']}')}'}'), _bar(_n(g['saved']), _n(g['target']), const Color(0xFF15803D)), const SizedBox(height: 10), FilledButton.tonal(onPressed: () => _form('Add to ${g['name']}', const [Ask('amount', 'Amount', 'money')], const {}, 'bud_goal_add', more: {'id': '${g['id']}'}, button: 'Add'), child: const Text('Add savings'))])),
            ]))]),
          ],
          _ => [
            if (_maps(_j['debts']).isEmpty) const Nothing(icon: Icons.handshake_outlined, title: 'No debts written down', text: 'Keep track of what you owe and what others owe you.')
            else _card(context, [for (final d in _maps(_j['debts'])) Builder(builder: (_) { final left = _n(d['amount']) - _n(d['paid']), owe = d['direction'] == 'owe'; return ListTile(
              title: Text(owe ? 'I owe ${d['person']}' : '${d['person']} owes me', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(left <= 0 ? 'Fully paid' : '${peso(left)} left${d['due'] == null ? '' : ' · due ${_nice('${d['due']}')}'}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (left > 0) FilledButton.tonal(onPressed: () => _form(owe ? 'Pay ${d['person']}' : 'Collected from ${d['person']}', const [Ask('amount', 'Amount', 'money'), Ask('record', 'Also add it to my entries', 'yes')], {'amount': '$left', 'record': '1'}, 'bud_debt_pay', more: {'id': '${d['id']}'}, button: 'Record'), child: Text(owe ? 'Pay' : 'Collect')), _more('record', () => _debt(d), 'bud_debt_delete', d)]),
            ); })]),
          ],
        }))),
      ]),
    );
  }
}

class _Bars extends StatelessWidget {
  final List<(String, double, double)> l;
  const _Bars(this.l);
  @override
  Widget build(BuildContext context) {
    final top = l.fold<double>(1, (m, x) => math.max(m, math.max(x.$2, x.$3))), c = Theme.of(context).colorScheme, a = Look.on(context, const Color(0xFF15803D)), b = Look.on(context, const Color(0xFFB91C1C));
    Widget key(Color k, String t) => Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: k, borderRadius: BorderRadius.circular(3))), const SizedBox(width: 5), Text(t, style: const TextStyle(fontSize: 12))]);
    return Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: Column(children: [
      SizedBox(height: 90, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final x in l) Expanded(child: Semantics(label: '${x.$1}: in ${peso(x.$2)}, out ${peso(x.$3)}', child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [for (final (v, k) in [(x.$2, a), (x.$3, b)]) Container(width: 11, height: math.max(2, v / top * 62), margin: const EdgeInsets.symmetric(horizontal: 1), decoration: BoxDecoration(color: k, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))))]),
        const SizedBox(height: 4), Text(_mon[(int.tryParse(x.$1.split('-').last) ?? 1) - 1].substring(0, 3), style: TextStyle(fontSize: 11, color: c.onSurfaceVariant)),
      ])))])),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [key(a, 'In'), const SizedBox(width: 16), key(b, 'Out')]),
    ]));
  }
}

/* ---------------- GoResume ---------------- */

const _styles = [['modern', 'Modern'], ['sidebar', 'Sidebar'], ['timeline', 'Timeline'], ['bold', 'Bold'], ['fresh', 'Fresh'], ['elegant', 'Elegant'], ['classic', 'Classic'], ['simple', 'Simple']];
const _colors = {'blue': Color(0xFF1D3F8F), 'teal': Color(0xFF0F6B65), 'green': Color(0xFF266230), 'maroon': Color(0xFF801C28), 'purple': Color(0xFF54308C), 'navy': Color(0xFF102A54), 'orange': Color(0xFFAC440A), 'rose': Color(0xFFA82456), 'gold': Color(0xFF805C0A), 'black': Color(0xFF222630)};
const _rows = <String, (String, String, List<Ask>)>{
  'jobs': ('Work experience', 'job', [Ask('role', 'Position', 'text', [], 100), Ask('company', 'Company', 'text', [], 120), Ask('place', 'Place (optional)', 'text', [], 100), Ask('from', 'From (year, or year-month like 2022-05)', 'text', [], 7), Ask('now', 'I still work here', 'yes'), Ask('to', 'To (empty if still there)', 'text', [], 7), Ask('details', 'What you did (one per line)', 'long', [], 2000)]),
  'education': ('Education', 'school', [Ask('course', 'Course or level', 'text', [], 140), Ask('school', 'School', 'text', [], 140), Ask('from', 'From (year)', 'text', [], 7), Ask('now', 'I still study here', 'yes'), Ask('to', 'To (year)', 'text', [], 7), Ask('details', 'Details (optional)', 'long', [], 800)]),
  'certs': ('Certificates and training', 'certificate', [Ask('name', 'Name', 'text', [], 160), Ask('by', 'Given by (optional)', 'text', [], 120), Ask('year', 'Year (optional)', 'text', [], 4)]),
  'refs': ('References', 'reference', [Ask('name', 'Name', 'text', [], 100), Ask('role', 'Position and company', 'text', [], 140), Ask('contact', 'Phone or email', 'text', [], 120)]),
};

/// One resume, saved as PDF or Word, and a portfolio of works that can be opened to the public.
class ResumePage extends StatefulWidget {
  final int at;
  const ResumePage({super.key, this.at = 0});
  @override
  State<ResumePage> createState() => _ResumePageState();
}

class _ResumePageState extends State<ResumePage> {
  late int _tab = widget.at;
  Json _j = {};
  String? _error;
  bool _busy = false;
  Json get _d => _map(_j['data']);

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async { setState(() => _error = null); try { await GkApi.passes(); final j = await GkApi.notes('res_get'); if (mounted) setState(() => _j = j); } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); } }

  Future<void> _put(Json change) async { final j = await GkApi.notes('res_save', {'data': jsonEncode({..._d, ...change}), 'version': '${_j['version'] ?? 0}'}); if (mounted) setState(() => _j = j); }
  Future<void> _quick(Future<Json> Function() f) async { if (_busy) return; setState(() => _busy = true); try { final j = await f(); if (mounted && j['data'] is Map) { setState(() => _j = j); } else if (mounted) { await _load(); } } catch (e) { if (mounted) Native.say(context, e); } if (mounted) setState(() => _busy = false); }

  Future<void> _row(String k, [int at = -1]) async {
    final (_, what, l) = _rows[k]!;
    final all = _maps(_d[k]), x = at < 0 ? <String, dynamic>{} : all[at];
    await askForm(context, at < 0 ? 'Add a $what' : 'Change $what', l, {for (final a in l) a.k: a.type == 'yes' ? (x[a.k] == true ? '1' : '') : '${x[a.k] ?? ''}'}, (v) {
      final n = <String, dynamic>{for (final a in l) a.k: a.type == 'yes' ? v[a.k] == '1' : v[a.k]};
      return _put({k: at < 0 ? [...all, n] : [for (var i = 0; i < all.length; i++) i == at ? n : all[i]]});
    });
  }

  Future<String?> _pick() async => (await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 88))?.path;
  String _abs(dynamic u) => '$u'.isEmpty ? '' : Uri.parse(AppConfig.site).resolve('$u').toString();

  Future<void> _work([Json w = const {}]) async {
    final ok = await askForm(context, w.isEmpty ? 'New work' : 'Change work', const [Ask('title', 'Title', 'text', [], 120), Ask('category', 'Category (optional)', 'text', [], 40), Ask('year', 'Year (optional)', 'text', [], 4), Ask('client', 'Client (optional)', 'text', [], 100), Ask('link', 'Link (optional)', 'text', [], 300), Ask('details', 'About it', 'long', [], 3000)], {for (final k in const ['title', 'category', 'year', 'client', 'link', 'details']) k: '${w[k] ?? ''}'}, (v) => GkApi.notes('res_work', {...v, if (w['id'] != null) 'id': '${w['id']}' else 'key': _key()}));
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d, look = _map(d['look']), show = _map(d['show']), pub = _map(_j['public']), photo = '${_j['photo'] ?? ''}', works = _maps(_j['works']), c = Theme.of(context).colorScheme, open = pub['on'] == 1;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('GoResume'), actions: [IconButton(tooltip: 'Save as PDF or Word', icon: const Icon(Icons.ios_share), onPressed: _j['saved'] != true ? null : () async { final v = await _export(context, const [('pdf', Icons.picture_as_pdf_outlined, 'PDF'), ('doc', Icons.description_outlined, 'Word')]); if (v != null) _file(context, 'resume=$v'); })]),
      floatingActionButton: _tab == 1 && _j.isNotEmpty ? FloatingActionButton.extended(onPressed: () => _work(), icon: const Icon(Icons.add), label: const Text('Work')) : null,
      body: _j.isEmpty ? _wrong(_error, _load) : Column(children: [
        TopTabs([const ('Resume', 0), ('Portfolio', works.length)], _tab, (i) => setState(() => _tab = i)),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 90), children: _tab == 0 ? [
          _card(context, [
            const SizedBox(height: 14),
            Center(child: InkWell(customBorder: const CircleBorder(), onTap: _busy ? null : () async { final p = await _pick(); if (p != null) _quick(() => GkApi.notes('res_photo', const {}, p)); }, child: Stack(children: [
              ClipOval(child: SizedBox(width: 92, height: 92, child: photo.isEmpty ? ColoredBox(color: c.surfaceContainerHighest, child: const Icon(Icons.person, size: 48)) : PassPic(_abs(photo), height: 92, parts: 3))),
              Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 14, backgroundColor: c.primary, child: Icon(Icons.photo_camera, size: 15, color: c.onPrimary))),
            ]))),
            const SizedBox(height: 8),
            Text('${d['name'] ?? ''}'.isEmpty ? 'Your name' : '${d['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            if ('${d['headline'] ?? ''}'.isNotEmpty) Text('${d['headline']}', textAlign: TextAlign.center),
            Padding(padding: const EdgeInsets.all(12), child: OutlinedButton.icon(onPressed: () => askForm(context, 'About you', const [Ask('name', 'Name', 'text', [], 100), Ask('headline', 'What you do', 'text', [], 120), Ask('phone', 'Phone', 'text', [], 40), Ask('email', 'Email', 'text', [], 120), Ask('address', 'Address', 'text', [], 160), Ask('website', 'Website or page (optional)', 'text', [], 300), Ask('summary', 'About you, in a few sentences', 'long', [], 1500)], {for (final k in const ['name', 'headline', 'phone', 'email', 'address', 'website', 'summary']) k: '${d[k] ?? ''}'}, (v) => _put(v)), icon: const Icon(Icons.edit_outlined), label: const Text('Name and contact'))),
          ]),
          if (_j['saved'] != true) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Text('Started from your GoKonek profile. Open Name and contact, then Save.', style: TextStyle(color: c.onSurfaceVariant))),
          for (final e in _rows.entries) _card(context, [
            _head(e.value.$1, 'Add', () => _row(e.key)),
            for (final (i, x) in _maps(d[e.key]).indexed) ListTile(title: Text('${x['role'] ?? x['course'] ?? x['name']}'.isEmpty ? '${x['company'] ?? x['school'] ?? ''}' : '${x['role'] ?? x['course'] ?? x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text([x['company'] ?? x['school'] ?? x['by'] ?? x['contact'], [x['from'] ?? x['year'], if (x['now'] == true) 'now' else x['to']].where((v) => v != null && '$v'.isNotEmpty).join(' to ')].where((v) => v != null && '$v'.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => _row(e.key, i), trailing: IconButton(tooltip: 'Remove', icon: const Icon(Icons.close, size: 19), onPressed: () async { if (await sure(context, 'Remove this?', 'Remove')) _quick(() async { await _put({e.key: [for (final (n, y) in _maps(d[e.key]).indexed) if (n != i) y]}); return _j; }); })),
            const SizedBox(height: 6),
          ]),
          for (final (k, t) in const [('skills', 'Skills'), ('languages', 'Languages')]) _card(context, [
            _head(t, 'Change', () => askForm(context, t, [Ask('v', '$t, one per line', 'long', const [], 2000)], {'v': (d[k] as List? ?? []).join('\n')}, (v) => _put({k: [for (final x in v['v']!.split(RegExp(r'[\n,]'))) if (x.trim().isNotEmpty) x.trim()]}))),
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: Wrap(spacing: 8, runSpacing: 8, children: [for (final x in d[k] as List? ?? []) Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)), child: Text('$x', style: const TextStyle(fontSize: 13)))])),
          ]),
          _card(context, [
            _head('Design'),
            SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final s in _styles) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: Text(s[1]), selected: look['style'] == s[0], onSelected: (_) => _quick(() async { await _put({'look': {...look, 'style': s[0]}}); return _j; })))])),
            Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 14), child: Wrap(spacing: 10, runSpacing: 10, children: [for (final e in _colors.entries) Semantics(label: e.key, button: true, selected: look['color'] == e.key, child: InkWell(customBorder: const CircleBorder(), onTap: () => _quick(() async { await _put({'look': {...look, 'color': e.key}}); return _j; }), child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: e.value, border: Border.all(width: 3, color: look['color'] == e.key ? c.primary : c.outlineVariant)))))])),
            if (_j['saved'] == true) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: FilledButton.icon(onPressed: () => _file(context, 'resume=view'), icon: const Icon(Icons.visibility_outlined), label: const Text('See my resume'))),
          ]),
        ] : [
          _card(context, [
            SwitchListTile(value: open, title: const Text('Public page', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(pub['blocked'] == 1 ? 'Turned off by an admin' : open ? 'Anyone with the link can see it' : 'Only you can see it'), onChanged: _busy ? null : (v) async { if (v && !await sure(context, 'Open your portfolio to the public?', 'Open', text: 'Your name, photo and works can be seen by anyone with the link.')) return; _quick(() => GkApi.notes('res_public', {'on': v ? '1' : '0', 'search': '${pub['search'] ?? 0}'})); }),
            if (open) SwitchListTile(value: pub['search'] == 1, title: const Text('Show in Google'), onChanged: _busy ? null : (v) => _quick(() => GkApi.notes('res_public', {'on': '1', 'search': v ? '1' : '0'}))),
            if (open) for (final (k, t) in const [('phone', 'Show my phone'), ('email', 'Show my email'), ('history', 'Show my work history')]) SwitchListTile(value: show[k] == true, title: Text(t), onChanged: _busy ? null : (v) => _quick(() async { await _put({'show': {...show, k: v}}); return _j; })),
            if (open) ListTile(leading: const Icon(Icons.open_in_new), title: const Text('See my page'), onTap: () => Native.push(SitePage(Uri.parse('${pub['url']}').path, title: 'My page'))),
          ]),
          if (works.isEmpty) const Nothing(icon: Icons.photo_library_outlined, title: 'No works yet', text: 'Add your projects with photos, so people see what you can do.'),
          for (final w in works) _card(context, [
            if (_maps(w['photos']).isNotEmpty) SizedBox(height: 170, child: ListView(scrollDirection: Axis.horizontal, children: [for (final p in _maps(w['photos'])) SizedBox(width: 240, child: Stack(fit: StackFit.expand, children: [Padding(padding: const EdgeInsets.only(right: 2), child: PassPic(_abs(p['thumb'] ?? p['url']), height: 170, parts: 2)), Positioned(right: 4, top: 0, child: IconButton(tooltip: 'Remove photo', icon: const CircleAvatar(radius: 13, backgroundColor: Color(0x99000000), child: Icon(Icons.close, size: 16, color: Colors.white)), onPressed: () async { if (await sure(context, 'Remove this photo?', 'Remove')) _quick(() => GkApi.notes('res_work_photo_delete', {'id': '${p['id']}'})); }))]))])),
            ListTile(title: Text('${w['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(['${w['category']}', '${w['year']}', '${w['client']}'].where((v) => v.isNotEmpty && v != 'null').join(' · ')), onTap: () => _work(w), trailing: PopupMenuButton<String>(tooltip: 'More for ${w['title']}', onSelected: (v) async {
              if (v == 'photo') { final p = await _pick(); if (p != null) _quick(() => GkApi.notes('res_work_photo', {'id': '${w['id']}'}, p)); }
              if (v == 'edit') _work(w);
              if (v == 'del' && context.mounted && await sure(context, 'Delete ${w['title']}?', 'Delete')) _quick(() => GkApi.notes('res_work_delete', {'id': '${w['id']}'}));
            }, itemBuilder: (_) => const [PopupMenuItem(value: 'photo', child: Text('Add a photo')), PopupMenuItem(value: 'edit', child: Text('Change')), PopupMenuItem(value: 'del', child: Text('Delete'))])),
          ]),
        ])),
      ]),
    );
  }
}
