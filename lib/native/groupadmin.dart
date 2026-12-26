import 'package:flutter/material.dart';

import 'api.dart';
import 'look.dart';
import 'people.dart';
import 'profile.dart';
import 'widgets.dart';

/// Who asked to join a group, with their answers to the admin's questions. For the group admins only.
class GroupRequestsPage extends StatefulWidget {
  final String name;
  const GroupRequestsPage(this.name, {super.key});
  @override
  State<GroupRequestsPage> createState() => _GroupRequestsPageState();
}

class _GroupRequestsPageState extends State<GroupRequestsPage> {
  late final _d = Paged('group_requests', query: {'u': widget.name})..start();
  final _busy = <int>{};

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  Future<void> _answer(Json x, bool yes) async {
    final id = x['id'] as int;
    setState(() => _busy.add(id));
    try {
      await GkApi.connect(yes ? 'group-accept' : 'group-decline', _d.first['id'] as int, uid: id);
      _d.items.remove(x);
      _d.changed();
      if (mounted) Native.say(context, yes ? '${x['name']} is now a member' : 'Request declined');
      if (_d.items.isEmpty) await _d.refresh(); // the next ones moved up
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Join requests'), actions: [IconButton(tooltip: 'Rules and questions', icon: const Icon(Icons.rule), onPressed: () => Native.push(GroupRulesPage(widget.name)))]),
        body: PagedList(
          _d,
          empty: '',
          header: ListenableBuilder(
            listenable: _d,
            builder: (_, __) => _d.loaded && _d.items.isEmpty && !_d.busy
                ? _d.first['privacy'] == 'public'
                    ? const Nothing(icon: Icons.public, title: 'This group is public', text: 'Members join right away, so there is nothing to approve.')
                    : const Nothing(icon: Icons.how_to_reg_outlined, title: 'No join requests', text: 'People who ask to join will show here with their answers.')
                : const SizedBox(),
          ),
          item: (_, x, __) => _card(context, x),
        ),
      );

  Widget _card(BuildContext context, Json x) {
    final c = Theme.of(context).colorScheme, wait = _busy.contains(x['id']), said = [for (final a in x['answers'] as List? ?? []) if (a is List && a.length > 1) a];
    return Container(
      key: ValueKey(x['id']),
      decoration: Look.card(context),
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => Native.push(ProfilePage(id: x['id'] as int)),
          child: Row(children: [
            Avatar('${x['image']}', 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Flexible(child: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))), if (x['verified'] == true) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, size: 16, color: Color(0xFF1D9BF0)))]),
                Text('@${x['username']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        for (final a in said)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: c.surfaceContainerHighest.withValues(alpha: .6), borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${a[0]}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)), const SizedBox(height: 2), Text('${a[1]}')]),
          ),
        if (x['agreed'] == true)
          Row(children: [const Icon(Icons.check_circle, size: 16, color: Color(0xFF15803D)), const SizedBox(width: 6), Expanded(child: Text('Agreed to the group rules', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)))])
        else
          Text('Asked to join from an older app, before the rules and questions.', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: wait ? null : () => _answer(x, false), child: const Text('Decline'))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: wait ? null : () => _answer(x, true), child: const Text('Approve'))),
        ]),
      ]),
    );
  }
}

/// The group's own rules, and up to 3 questions before joining. The website checks and saves them.
class GroupRulesPage extends StatefulWidget {
  final String name;
  const GroupRulesPage(this.name, {super.key});
  @override
  State<GroupRulesPage> createState() => _GroupRulesPageState();
}

class _GroupRulesPageState extends State<GroupRulesPage> {
  static const _hints = ['Why do you want to join this group?', 'Where are you from?', 'Will you follow the group rules?'];
  Json? _g;
  String _error = '', _was = '';
  bool _busy = false;
  final _rules = TextEditingController();
  final _asks = [for (var i = 0; i < 3; i++) TextEditingController()];

  String get _now => [_rules, ..._asks].map((t) => t.text.trim()).join('\u0000');
  List<String> _list(dynamic l) => [for (final x in l as List? ?? []) '$x'];
  List<String> get _lines => [for (final l in _rules.text.split('\n')) if (l.trim().isNotEmpty) l.trim()];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final t in [_rules, ..._asks]) { t.dispose(); }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = '');
    try {
      final g = await GkApi.get('group_settings', {'u': widget.name});
      if (g['ok'] != true) throw GkError('${g['error'] ?? 'This group is not available.'}');
      if (!mounted) return;
      _rules.text = _list(g['rules']).join('\n');
      for (final (i, q) in _list(g['questions']).take(3).indexed) { _asks[i].text = q; }
      _was = _now;
      setState(() => _g = g);
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Please try again.');
    }
  }

  void _use(List<String> set) {
    final have = _lines;
    for (final r in set) { if (!have.contains(r)) have.add(r); }
    setState(() => _rules.text = have.take(10).join('\n'));
  }

  Future<void> _save() async {
    if (_lines.length > 10) return Native.say(context, 'Up to 10 rules only. You have ${_lines.length}.');
    if (_lines.any((l) => l.length > 200)) return Native.say(context, 'Keep each rule under 200 letters.');
    setState(() => _busy = true);
    try {
      await GkApi.post('/includes/ajax/modules/gk-group.php?do=save&id=${_g!['id']}', {'rules': _lines.join('\n'), for (final (i, t) in _asks.indexed) 'questions[$i]': t.text.trim()});
      _was = _now;
      if (mounted) Native.say(context, 'The rules of your group have been saved');
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _leave() async {
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Leave without saving?'), content: const Text('Your changes to the rules and questions will be lost.'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Keep editing')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Leave'))]));
    if (ok == true && mounted) { _was = _now; Navigator.pop(context); }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (done, _) { if (done) return; _g == null || _now == _was ? Navigator.pop(context) : _leave(); },
        child: Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: const Text('Rules and questions')),
          body: _g == null
              ? Center(child: _error.isEmpty ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: _load, child: const Text('Try again'))])))
              : _form(context, _g!),
          bottomNavigationBar: _g == null ? null : SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom), child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save')))),
        ),
      );

  Widget _box(BuildContext context, String title, List<Widget> l) => Container(
        decoration: Look.card(context),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), const SizedBox(height: 8), ...l]),
      );

  Widget _form(BuildContext context, Json g) {
    final c = Theme.of(context).colorScheme, small = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return ListView(padding: const EdgeInsets.all(10), children: [
      _box(context, 'Your own rules', [
        Text('One rule per line, up to 10. Members agree to all the rules before they join.', style: small),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final s in g['sets'] as List? ?? []) if (s is Map) ActionChip(avatar: const Icon(Icons.add, size: 16), label: Text('${s['name']}'), onPressed: _busy ? null : () => _use(_list(s['rules'])))]),
        const SizedBox(height: 8),
        TextField(controller: _rules, enabled: !_busy, minLines: 5, maxLines: 14, keyboardType: TextInputType.multiline, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Write a rule, then press Enter for the next one')),
      ]),
      _box(context, 'Questions before joining', [
        Text(g['privacy'] == 'public' ? 'Your group is public, so members join right away and are not asked. Set the group to Closed to use the questions.' : 'Up to 3. You see the answers in Join requests.', style: small),
        for (final (i, t) in _asks.indexed) Padding(padding: const EdgeInsets.only(top: 12), child: TextField(controller: t, enabled: !_busy, maxLength: 200, minLines: 1, maxLines: 3, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'Question ${i + 1}', hintText: _hints[i], counterText: ''))),
      ]),
      _box(context, 'Rules of every GoKonek group', [
        Text('These always apply and cannot be removed.', style: small),
        for (final (i, r) in _list(g['site']).indexed) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${i + 1}. $r')),
      ]),
    ]);
  }
}
