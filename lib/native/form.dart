import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'pick_map.dart';
import 'widgets.dart';

/// One question. [f] is what the site's own form says about it; the answer is kept in f['v'].
class Question extends StatefulWidget {
  final Json f;
  final VoidCallback? changed;
  /// The answer to another question of the same form (a city list needs its province).
  final String Function(String name)? of;
  const Question(this.f, {super.key, this.changed, this.of});
  @override
  State<Question> createState() => _QuestionState();
}

class _QuestionState extends State<Question> {
  Json get f => widget.f;
  late final _t = TextEditingController(text: f['v'] is String ? f['v'] as String : '');
  bool _hide = true, _busy = false;
  String _from = '';

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(Question old) {
    super.didUpdateWidget(old);
    _follow();
  }

  static List<List> _items(Json j) => [for (final x in (j['items'] as List? ?? [])) if (x is Map) ['${x['psgc'] ?? x['id']}', '${x['name']}']];
  static Future<List<List>> _read(String url) async {
    final u = Uri.parse(url);
    return _items(await GkApi.read(u.path, u.queryParameters));
  }

  /// A list that depends on another answer: read again when that answer changes.
  Future<void> _follow() async {
    final l = f['load'];
    if (l is! Map || widget.of == null) return;
    final up = widget.of!('${l['from']}');
    if (up == _from) return;
    final first = _from.isEmpty, kept = (f['opts'] as List? ?? []).length > 1;
    _from = up;
    if (first && kept) return; // the site already filled it
    final blank = [for (final o in _opts(f)) if ('${o[0]}'.isEmpty) o].take(1).toList();
    if (!first) f['v'] = '';
    if (up.isEmpty) { f['opts'] = blank; return; }
    if (l['map'] is Map) { f['opts'] = [...blank, for (final o in ((l['map'] as Map)[up] as List? ?? [])) if (o is List) ['${o[0]}', '${o[1]}']]; return; }
    try {
      final got = await _read('${l['url']}$up');
      if (!mounted || _from != up) return;
      setState(() { f['opts'] = [if (blank.isEmpty) ['', 'Choose'] else ...blank, ...got]; if (got.length == 1) f['v'] = got.first[0]; });
      if (got.length == 1) widget.changed?.call();
    } catch (_) {
      _from = '';
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _set(dynamic v) {
    setState(() => f['v'] = v);
    widget.changed?.call();
  }

  static List<List> _opts(Json f) => [for (final o in (f['opts'] as List? ?? [])) if (o is List && o.length > 1) o];

  Future<void> _date() async {
    final type = f['type'], now = DateTime.now(), was = DateTime.tryParse('${f['v']}') ?? now;
    String two(int n) => '$n'.padLeft(2, '0');
    String day = '', time = '';
    if (type != 'time') {
      final d = await showDatePicker(context: context, initialDate: was, firstDate: DateTime(1900), lastDate: DateTime(now.year + 20));
      if (d == null) return;
      day = '${d.year}-${two(d.month)}-${two(d.day)}';
    }
    if (type != 'date' && mounted) {
      final p = '${f['v']}'.split(':');
      final t = await showTimePicker(context: context, initialTime: type == 'time' && p.length > 1 ? TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: int.tryParse(p[1]) ?? 0) : TimeOfDay.fromDateTime(was));
      if (t == null) return;
      time = '${two(t.hour)}:${two(t.minute)}';
    }
    _t.text = type == 'time' ? time : type == 'date' ? day : '${day}T$time';
    _set(_t.text);
  }

  Future<void> _file() async {
    final many = f['many'] == true, l = many ? await ImagePicker().pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 85) : [await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 85)];
    final paths = [for (final x in l) if (x != null) x.path];
    if (paths.isEmpty) return;
    if (f['type'] == 'file') return _set(paths);
    setState(() => _busy = true);
    try {
      _set(await GkApi.upload(paths.first, paths.first.split('/').last, handle: '${f['handle']}', type: '${f['kind'] ?? 'photos'}'));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Photos that are sent one by one as they are chosen; the first is the cover.
  Future<void> _photos() async {
    final l = await ImagePicker().pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
    if (l.isEmpty || !mounted) return;
    setState(() => _busy = true);
    final max = f['max'] as int? ?? 20;
    for (final x in l) {
      final on = f['v'] as List;
      if (on.length >= max) { if (mounted) Native.say(context, 'You can add up to $max photos.'); break; }
      try {
        final a = await GkApi.sendPhoto('${f['up']}', x.path, {for (final e in (f['with'] as Map).entries) '${e.key}': '${e.value}'});
        on.add(['${a['id']}', x.path]);
        if (mounted) setState(() {});
      } catch (e) {
        if (mounted) Native.say(context, e);
      }
    }
    if (mounted) setState(() => _busy = false);
    widget.changed?.call();
  }

  Future<void> _area() async {
    try {
      final reg = await chooseOne(context, 'Region', _opts(f), '');
      if (reg == null || !mounted) return;
      final p = await _read('${f['url']}type=p&parent=$reg');
      if (!mounted) return;
      final pr = p.isEmpty ? reg : await chooseOne(context, 'Province', p, '');
      if (pr == null || !mounted) return;
      final cities = await _read('${f['url']}type=c&parent=$pr'), name = '${p.where((o) => o[0] == pr).firstOrNull?[1] ?? ''}';
      if (!mounted) return;
      final ci = cities.isEmpty ? '' : await chooseOne(context, 'City', [if (name.isNotEmpty) ['', 'All of $name'], ...cities], '');
      if (ci == null) return;
      final id = ci.isEmpty ? pr : ci, l = f['v'] as List;
      if (l.any((x) => '${(x as List)[0]}' == id)) return;
      l.add([id, ci.isEmpty ? name : '${cities.firstWhere((o) => o[0] == ci)[1]}']);
      _set(l);
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = '${f['type']}', c = Theme.of(context).colorScheme;
    final label = '${f['label'] ?? ''}${f['req'] == true ? ' *' : ''}';
    final deco = InputDecoration(labelText: label, hintText: f['hint'] == null || '${f['hint']}' == '${f['label']}' ? null : '${f['hint']}', suffixText: f['unit'] as String?, border: const OutlineInputBorder(), alignLabelWithHint: true, errorText: f['bad'] as String?, helperText: f['help'] as String?, helperMaxLines: 3);
    final Widget w;
    switch (type) {
      case 'hidden':
        return const SizedBox();
      case 'head':
        return Padding(padding: const EdgeInsets.only(top: 4, bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${f['label']}'.replaceAll(RegExp(r' \*(?= |$)| Optional$'), ''), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), if ('${f['help'] ?? ''}'.isNotEmpty) Text('${f['help']}', style: TextStyle(color: c.onSurfaceVariant))]));
      case 'gallery':
        final List on = f['v'] is List ? f['v'] as List : (f['v'] = <dynamic>[]);
        w = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$label (${on.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('The first photo is the cover. Tap a photo to make it the cover.', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, x) in on.indexed)
              GestureDetector(
                onTap: () { on..remove(x)..insert(0, x); _set(on); },
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 92, height: 92, child: Stack(fit: StackFit.expand, children: [
                  '${(x as List)[1]}'.startsWith('http') ? Pic('${x[1]}', height: 92, parts: 4) : localPic('${x[1]}'),
                  if (i == 0) const Positioned(left: 4, bottom: 4, child: Chip2('Cover')),
                  Positioned(right: -6, top: -6, child: IconButton(tooltip: 'Remove photo', onPressed: () { on.remove(x); _set(on); }, icon: const CircleAvatar(radius: 12, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 15, color: Colors.white)))),
                ]))),
              ),
            InkWell(onTap: _busy ? null : _photos, borderRadius: BorderRadius.circular(10), child: Container(width: 92, height: 92, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: c.primary)), child: Center(child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)) : Icon(Icons.add_a_photo_outlined, color: c.primary)))),
          ]),
          if (f['bad'] != null) Text('${f['bad']}', style: TextStyle(color: c.error, fontSize: 12)),
        ]);
      case 'areas':
        final List on = f['v'] is List ? f['v'] as List : (f['v'] = <dynamic>[]);
        w = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 8, children: [for (final x in on) InputChip(label: Text('${(x as List)[1]}'), onDeleted: () { on.remove(x); _set(on); }), ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Add an area'), onPressed: _area)]),
          if (f['bad'] != null) Text('${f['bad']}', style: TextStyle(color: c.error, fontSize: 12)),
        ]);
      case 'yes':
        w = SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label), value: f['v'] == true, onChanged: _set);
      case 'pick':
        final o = _opts(f), at = o.where((x) => '${x[0]}' == '${f['v']}').firstOrNull;
        w = InkWell(
          onTap: () async {
            final v = await chooseOne(context, label, o, '${f['v']}');
            if (v != null) _set(v);
          },
          child: InputDecorator(decoration: deco.copyWith(suffixIcon: const Icon(Icons.expand_more)), isEmpty: at == null || '${at[1]}'.isEmpty, child: Text(at == null ? '' : '${at[1]}', maxLines: 1, overflow: TextOverflow.ellipsis)),
        );
      case 'many':
        final List on = f['v'] is List ? f['v'] as List : (f['v'] = <dynamic>[]);
        w = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 2, children: [
            for (final o in _opts(f)) FilterChip(label: Text('${o[1]}'), selected: on.contains(o[0]), onSelected: (y) { y ? on.add(o[0]) : on.remove(o[0]); _set(on); }),
          ]),
          if (f['bad'] != null) Text('${f['bad']}', style: TextStyle(color: c.error, fontSize: 12)),
        ]);
      case 'file' || 'upload':
        final has = f['v'] is List ? (f['v'] as List).length : '${f['v'] ?? ''}'.isEmpty ? 0 : 1;
        w = Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(onPressed: _busy ? null : _file, icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(has > 0 ? Icons.check : Icons.photo_outlined), label: Text(has > 1 ? '$has photos' : has == 1 ? 'Change photo' : 'Choose photo')),
        ]);
      case 'point':
        w = PointPick(label, f['v'] is List ? f['v'] as List : null, _set, bad: f['bad'] as String?);
      case 'date' || 'time' || 'datetime-local':
        w = TextField(controller: _t, readOnly: true, onTap: _date, decoration: deco.copyWith(suffixIcon: Icon(type == 'time' ? Icons.schedule : Icons.calendar_today, size: 20)));
      case 'suggest':
        w = TextField(
          controller: _t,
          onChanged: (v) => f['v'] = v,
          decoration: deco.copyWith(suffixIcon: IconButton(tooltip: 'Choose from the list', icon: const Icon(Icons.expand_more), onPressed: () async {
            final v = await chooseOne(context, label, _opts(f), _t.text);
            if (v != null) { _t.text = v; _set(v); }
          })),
        );
      default:
        w = TextField(
          controller: _t,
          onChanged: (v) { f['v'] = v; if (f['live'] == true) widget.changed?.call(); },
          obscureText: type == 'password' && _hide,
          minLines: type == 'long' ? 3 : 1,
          maxLines: type == 'long' ? 10 : 1,
          maxLength: f['max'] as int?,
          textCapitalization: type == 'long' || type == 'text' ? TextCapitalization.sentences : TextCapitalization.none,
          keyboardType: switch (type) { 'number' || 'range' => const TextInputType.numberWithOptions(decimal: true), 'email' => TextInputType.emailAddress, 'tel' => TextInputType.phone, 'url' => TextInputType.url, 'long' => TextInputType.multiline, _ => TextInputType.text },
          decoration: deco.copyWith(counterText: '', suffixIcon: type == 'password' ? IconButton(tooltip: _hide ? 'Show password' : 'Hide password', icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide)) : null),
        );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: w);
  }
}

/// A list to choose one answer from, with a search box when it is long.
Future<String?> chooseOne(BuildContext context, String title, List<List> opts, String now) => showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        var q = '';
        return StatefulBuilder(builder: (ctx, set) {
          final l = q.isEmpty ? opts : opts.where((o) => '${o[1]}'.toLowerCase().contains(q)).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .7),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                  if (opts.length > 12) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: TextField(onChanged: (v) => set(() => q = v.trim().toLowerCase()), decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search', border: OutlineInputBorder()))),
                  Flexible(child: ListView.builder(shrinkWrap: true, itemCount: l.length, itemBuilder: (_, i) => ListTile(title: Text('${l[i][1]}'.isEmpty ? 'None' : '${l[i][1]}'), trailing: '${l[i][0]}' == now ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(ctx, '${l[i][0]}')))),
                ]),
              ),
            ),
          );
        });
      },
    );

/// A form of the website, drawn by the app and sent to the website's own address.
class SiteForm extends StatefulWidget {
  final Json form;
  /// The site answered with a page (for example the form again, with what to correct).
  final ValueChanged<Json>? onPage;
  /// Sent, and nothing else to open.
  final VoidCallback? onDone;
  const SiteForm(this.form, {super.key, this.onPage, this.onDone});
  @override
  State<SiteForm> createState() => _SiteFormState();
}

class _SiteFormState extends State<SiteForm> {
  bool _busy = false, _all = false;
  int _round = 0, _step = 0;
  late List<Json> _fields = _copy(widget.form['fields']);
  static List<Json> _copy(dynamic l) => [for (final f in (l as List? ?? [])) if (f is Map) Map<String, dynamic>.from(f)];

  @override
  void initState() {
    super.initState();
    // the site sent the form back: open the step with something to correct
    final s = _steps(), bad = s.indexWhere((g) => g.any((f) => f['bad'] != null));
    if (s.length > 1 && bad > 0) _step = bad;
  }

  String _of(String n) {
    for (final f in _fields) { if (f['n'] == n && f['type'] != 'hidden') return f['type'] == 'yes' ? (f['v'] == true ? '${f['on'] ?? 'on'}' : '') : '${f['v'] ?? ''}'; }
    return '${_fields.where((f) => f['n'] == n).firstOrNull?['v'] ?? ''}';
  }

  bool _shown(Json f) {
    for (final w in (f['when'] as List? ?? [])) { if (w is List && w.length > 2 && (w[1] as List).contains(_of('${w[0]}')) == (w[2] == true)) return false; }
    return true;
  }

  /// A long form of the site has parts with a title: each is a step of its own.
  List<List<Json>> _steps() {
    final heads = _fields.where((f) => f['type'] == 'head' && f['first'] == true).length;
    final all = _fields.where((f) => f['type'] != 'hidden').toList();
    if (heads < 3) return [all];
    final out = <List<Json>>[];
    for (final f in all) { if (out.isEmpty || (f['type'] == 'head' && f['first'] == true)) out.add([]); out.last.add(f); }
    return out;
  }

  bool _check(List<Json> l) {
    var bad = false;
    for (final f in l) {
      f.remove('bad');
      if (f['req'] == true && _shown(f) && (f['v'] == null || f['v'] == false || (f['v'] is String && (f['v'] as String).trim().isEmpty) || (f['v'] is List && (f['v'] as List).isEmpty))) { f['bad'] = 'Please fill this in'; bad = true; }
    }
    return !bad;
  }

  /// Some forms ask other questions after a choice (the kind of property): read them again and keep what was typed.
  Future<void> _changed(Json f) async {
    setState(() {});
    final a = widget.form['again'];
    if (a is! Map || !(a['with'] as Map).containsKey(f['n'])) return;
    setState(() => _busy = true);
    try {
      final q = {for (final e in (a['with'] as Map).entries) if (_of('${e.key}').isNotEmpty) '${e.value}': _of('${e.key}')};
      final j = await GkApi.page(path: '${a['path']}?${Uri(queryParameters: q).query}');
      Map? found;
      void look(dynamic l) { for (final b in (l as List? ?? []).whereType<Map>()) { if (b['t'] == 'form' && (b['v'] as Map)['again'] != null) found = b['v'] as Map; if (b['v'] is List) look(b['v']); } }
      look(j['blocks']);
      if (!mounted || found == null) return;
      final next = _copy(found!['fields']), keep = [...(a['keep'] as List? ?? [])];
      for (final n in next) {
        final old = _fields.where((o) => o['n'] == n['n'] && o['type'] == n['type']).firstOrNull;
        if (old == null || (n['type'] == 'hidden' && !keep.contains(n['n']))) continue;
        if (n['type'] == 'pick' && n['load'] == null && !(n['opts'] as List).any((o) => '${(o as List)[0]}' == '${old['v']}')) continue;
        n['v'] = old['v'];
        if (n['type'] == 'gallery') n['with'] = old['with'];
        if (n['load'] != null) n['opts'] = old['opts'];
      }
      setState(() { _fields = next; _round++; });
    } catch (e) {
      if (mounted) Native.say(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send(Map b) async {
    if (_busy) return;
    final get = widget.form['kind'] == 'get';
    if (!get && b['v'] != 'draft' && !(b['n'] == 'publish' && b['v'] == '0') && !_check(_fields)) {
      final at = _steps().indexWhere((g) => g.any((f) => f['bad'] != null));
      Native.say(context, 'Please check the parts marked in red.');
      return setState(() { _round++; if (at >= 0) _step = at; });
    }
    final ask = widget.form['confirm'] as String?;
    if (ask != null) {
      final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(content: Text(ask), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Yes'))]));
      if (yes != true || !mounted) return;
    }
    final values = <String, List<String>>{}, files = <String, List<String>>{};
    final also = <String, String>{}; // the website keeps some answers under a second name too
    for (final f in _fields.where((f) => f['type'] == 'hidden').followedBy(_fields.where((f) => f['type'] != 'hidden'))) {
      final n = '${f['n']}', v = f['v'];
      if (f['type'] == 'head' || !_shown(f)) continue;
      for (final a in (f['also'] as List? ?? [])) { also['$a'] = f['type'] == 'yes' ? (v == true ? '1' : '0') : '${v ?? ''}'; }
      switch (f['type']) {
        case 'yes': if (v == true) values[n] = ['${f['on'] ?? 'on'}'];
        case 'many': if (v is List && v.isNotEmpty) values[n.endsWith('[]') ? n : '$n[]'] = [for (final x in v) '$x'];
        case 'file': if (v is List && v.isNotEmpty) files[n] = [for (final x in v) '$x'];
        case 'gallery' || 'areas': if (v is List && v.isNotEmpty) values[n] = [for (final x in v) '${(x as List)[0]}'];
        case 'point': if (v is List) { values[n] = ['${v[0]}']; values['${f['n2']}'] = ['${v[1]}']; }
        default:
          final t = f['tags'] == true ? jsonEncode([for (final x in '${v ?? ''}'.split(',')) if (x.trim().isNotEmpty) {'value': x.trim()}]) : f['rich'] == true ? '${v ?? ''}'.trim().split(RegExp(r'\n+')).where((l) => l.trim().isNotEmpty).map((l) => '<p>${const HtmlEscape(HtmlEscapeMode.element).convert(l)}</p>').join() : '${v ?? ''}';
          n.contains('[]') ? (values[n] ??= []).add(t) : values[n] = [t];
      }
    }
    also.forEach((k, v) => values[k] = [v]);
    if ('${b['n'] ?? ''}'.isNotEmpty) values['${b['n']}'] = ['${b['v'] ?? ''}'];
    if (get) {
      final q = [for (final e in values.entries) for (final v in e.value) if (v.isNotEmpty) '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(v)}'].join('&');
      final u = '${widget.form['url']}';
      return Native.open('$u${u.contains('?') ? '&' : '?'}$q');
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final a = await GkApi.submit(widget.form, values, files);
      if (!mounted) return;
      if (a['blocks'] is List) {
        widget.onPage?.call(a);
      } else {
        final m = '${a['message'] ?? ''}';
        Native.say(context, m.isEmpty ? 'Done' : m);
        widget.onDone?.call();
        if ('${a['go'] ?? ''}'.isNotEmpty) Native.open('${a['go']}');
      }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  List<Widget> _draw(List<Json> l) {
    final out = <Widget>[];
    for (var i = 0; i < l.length; i++) {
      Widget one(Json f) => Question(f, key: ValueKey('${f['n']}${identityHashCode(f)}$_round'), of: _of, changed: () => _changed(f));
      if (!_shown(l[i])) continue;
      final fold = l[i]['fold'];
      if (fold == null) { out.add(one(l[i])); continue; }
      final g = [l[i]];
      while (i + 1 < l.length && l[i + 1]['fold'] == fold) { g.add(l[++i]); }
      out.add(Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(key: ValueKey('$fold$_step'), tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(top: 8), initiallyExpanded: g.any((f) => f['bad'] != null), title: Text('$fold', style: const TextStyle(fontWeight: FontWeight.w600)), children: [for (final f in g) if (_shown(f)) one(f)])));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final get = widget.form['kind'] == 'get', steps = _steps(), many = steps.length > 1, c = Theme.of(context).colorScheme;
    if (_step >= steps.length) _step = steps.length - 1;
    final shown = steps[_step], last = _step == steps.length - 1;
    // the one that publishes or saves comes first
    int rank(Map b) => const ['publish', 'save'].contains(b['v']) ? 0 : b['v'] == 'schedule' ? 2 : 1;
    final all = [for (final b in (widget.form['buttons'] as List? ?? []).whereType<Map>()) if (b['v'] != 'preview') b], buttons = [for (var r = 0; r < 3; r++) ...all.where((b) => rank(b) == r)];
    // a search box with many filters: the first line, and the rest behind one tap
    final first = shown.where((f) => f['type'] == 'text' || f['type'] == 'search').firstOrNull;
    final short = get && shown.length > 2 && !_all && first != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!many && '${widget.form['title'] ?? ''}'.isNotEmpty && shown.isNotEmpty && !shown.any((f) => f['type'] == 'head' && f['label'] == widget.form['title'])) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${widget.form['title']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      if (many) ...[
        Text('Step ${_step + 1} of ${steps.length}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
        const SizedBox(height: 6),
        Row(children: [for (var i = 0; i < steps.length; i++) Expanded(child: InkWell(onTap: i < _step ? () => setState(() => _step = i) : null, child: Container(height: 5, margin: const EdgeInsets.only(right: 4), decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: i <= _step ? c.primary : c.surfaceContainerHighest))))]),
        const SizedBox(height: 12),
      ],
      if (_busy && many) const LinearProgressIndicator(minHeight: 2),
      ..._draw(short ? [first] : shown),
      if (short) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => _all = true), icon: const Icon(Icons.tune), label: const Text('Filters'))),
      if (many)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            if (_step > 0) Expanded(child: OutlinedButton(onPressed: () => setState(() => _step--), child: const Text('Back'))),
            if (_step > 0 && !last) const SizedBox(width: 10),
            if (!last) Expanded(child: FilledButton(onPressed: _busy ? null : () => setState(() { FocusScope.of(context).unfocus(); _check(shown) ? _step++ : _round++; }), child: const Text('Continue'))),
          ]),
        ),
      if (!many || last)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, b) in buttons.indexed)
            SizedBox(
              width: buttons.length == 1 || (many && i == 0) ? double.infinity : null,
              child: i == 0 && (many || buttons.length < 3)
                  ? FilledButton(onPressed: _busy ? null : () => _send(b), child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)) : Text('${b['label']}'))
                  : OutlinedButton(onPressed: _busy ? null : () => _send(b), child: Text('${b['label']}')),
            ),
        ])
      else if (buttons.where((b) => b['v'] == 'draft').firstOrNull case final Map d)
        Align(alignment: Alignment.center, child: TextButton(onPressed: _busy ? null : () => _send(d), child: Text('${d['label']}'))),
      const SizedBox(height: 4),
    ]);
  }
}

class Chip2 extends StatelessWidget {
  final String t;
  const Chip2(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)));
}

/// A form on a page of its own: one opened by a button, or one of the site's pop-ups (create a page, a group, report...).
class FormPage extends StatefulWidget {
  final Json? form;
  final String? modal;
  final String title;
  /// Answers already known when it opens (the category that was tapped).
  final Map<String, String> fill;
  const FormPage({super.key, this.form, this.modal, this.title = '', this.fill = const {}});
  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  late Json? _form = widget.form;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_form == null) _load();
  }

  Json _filled(Json f) {
    for (final x in (f['fields'] as List? ?? [])) { if (x is Map && widget.fill.containsKey(x['n'])) x['v'] = widget.fill[x['n']]; }
    return f;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.page(modal: widget.modal);
      if (!mounted) return;
      if (j['web'] == true) { Navigator.of(context).pop(); Native.openWeb('${AppConfig.site}/'); return; }
      final b = (j['blocks'] as List? ?? []).whereType<Map>().firstOrNull;
      setState(() => b == null ? _error = '${j['error'] ?? 'This is not available.'}' : _form = _filled(Map<String, dynamic>.from(b['v'] as Map)));
    } catch (e) {
      if (mounted) setState(() => _error = 'No connection. Tap to try again');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: Text(widget.title.isNotEmpty ? widget.title : '${_form?['title'] ?? ''}')),
        body: _form == null
            ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
            : ListView(padding: const EdgeInsets.all(12), children: [
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(padding: const EdgeInsets.all(16), child: SiteForm({..._form!, if (widget.title.isNotEmpty || widget.modal != null) 'title': ''}, onDone: () { if (mounted) Navigator.of(context).pop(true); })),
                ),
              ]),
      );
}
