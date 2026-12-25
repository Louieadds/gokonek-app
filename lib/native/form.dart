import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'widgets.dart';

/// One question. [f] is what the site's own form says about it; the answer is kept in f['v'].
class Question extends StatefulWidget {
  final Json f;
  final VoidCallback? changed;
  const Question(this.f, {super.key, this.changed});
  @override
  State<Question> createState() => _QuestionState();
}

class _QuestionState extends State<Question> {
  Json get f => widget.f;
  late final _t = TextEditingController(text: f['v'] is String ? f['v'] as String : '');
  bool _hide = true, _busy = false;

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

  @override
  Widget build(BuildContext context) {
    final type = '${f['type']}', c = Theme.of(context).colorScheme;
    final label = '${f['label'] ?? ''}${f['req'] == true ? ' *' : ''}';
    final deco = InputDecoration(labelText: label, hintText: f['hint'] == null || '${f['hint']}' == '${f['label']}' ? null : '${f['hint']}', suffixText: f['unit'] as String?, border: const OutlineInputBorder(), alignLabelWithHint: true, errorText: f['bad'] as String?, helperText: f['help'] as String?, helperMaxLines: 3);
    final Widget w;
    switch (type) {
      case 'hidden':
        return const SizedBox();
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
        final on = f['v'] is List ? f['v'] as List : (f['v'] = <dynamic>[]) as List;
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
          onChanged: (v) => f['v'] = v,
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
  int _round = 0;
  late final _fields = [for (final f in (widget.form['fields'] as List? ?? [])) if (f is Map) Map<String, dynamic>.from(f)];

  Future<void> _send(Map b) async {
    if (_busy) return;
    final get = widget.form['kind'] == 'get';
    var bad = false;
    for (final f in _fields) {
      f.remove('bad');
      if (!get && f['req'] == true && (f['v'] == null || (f['v'] is String && (f['v'] as String).trim().isEmpty) || (f['v'] is List && (f['v'] as List).isEmpty))) { f['bad'] = 'Please fill this in'; bad = true; }
    }
    if (bad) return setState(() => _round++);
    final ask = widget.form['confirm'] as String?;
    if (ask != null) {
      final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(content: Text(ask), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Yes'))]));
      if (yes != true || !mounted) return;
    }
    final values = <String, List<String>>{}, files = <String, List<String>>{};
    for (final f in _fields.where((f) => f['type'] == 'hidden').followedBy(_fields.where((f) => f['type'] != 'hidden'))) {
      final n = '${f['n']}', v = f['v'];
      switch (f['type']) {
        case 'yes': if (v == true) values[n] = ['${f['on'] ?? 'on'}'];
        case 'many': if (v is List && v.isNotEmpty) values[n.endsWith('[]') ? n : '$n[]'] = [for (final x in v) '$x'];
        case 'file': if (v is List && v.isNotEmpty) files[n] = [for (final x in v) '$x'];
        default: values[n] = ['${v ?? ''}'];
      }
    }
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

  @override
  Widget build(BuildContext context) {
    final get = widget.form['kind'] == 'get', shown = _fields.where((f) => f['type'] != 'hidden').toList();
    final buttons = (widget.form['buttons'] as List? ?? []).whereType<Map>().toList();
    // a search box with many filters: the first line, and the rest behind one tap
    final first = shown.where((f) => f['type'] == 'text' || f['type'] == 'search').firstOrNull;
    final short = get && shown.length > 2 && !_all && first != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if ('${widget.form['title'] ?? ''}'.isNotEmpty && shown.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${widget.form['title']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      for (final f in short ? [first] : shown) Question(f, key: ValueKey('${f['n']}${identityHashCode(f)}$_round')),
      if (short) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => _all = true), icon: const Icon(Icons.tune), label: const Text('Filters'))),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, b) in buttons.indexed)
          SizedBox(
            width: buttons.length == 1 ? double.infinity : null,
            child: i == 0 && buttons.length < 3
                ? FilledButton(onPressed: _busy ? null : () => _send(b), child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)) : Text('${b['label']}'))
                : OutlinedButton(onPressed: _busy ? null : () => _send(b), child: Text('${b['label']}')),
          ),
      ]),
      const SizedBox(height: 4),
    ]);
  }
}

/// A form on a page of its own: one opened by a button, or one of the site's pop-ups (create a page, a group, report...).
class FormPage extends StatefulWidget {
  final Json? form;
  final String? modal;
  final String title;
  const FormPage({super.key, this.form, this.modal, this.title = ''});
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

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.page(modal: widget.modal);
      if (!mounted) return;
      if (j['web'] == true) { Navigator.of(context).pop(); Native.openWeb('${AppConfig.site}/'); return; }
      final b = (j['blocks'] as List? ?? []).whereType<Map>().firstOrNull;
      setState(() => b == null ? _error = '${j['error'] ?? 'This is not available.'}' : _form = Map<String, dynamic>.from(b['v'] as Map));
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
