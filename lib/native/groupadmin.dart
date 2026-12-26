import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';
import 'extras.dart';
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
    final id = x['id'] as int, group = _d.first['id'] as int;
    final why = yes ? ('', false) : await showModalBottomSheet<(String, bool)>(context: context, useRootNavigator: true, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => DeclineSheet('${x['name']}', [for (final r in _d.first['reasons'] as List? ?? []) '$r']));
    if (why == null || !mounted) return;
    setState(() => _busy.add(id));
    try {
      yes ? await GkApi.connect('group-accept', group, uid: id) : await GkApi.post('/includes/ajax/modules/gk-group.php?do=decline&id=$group&uid=$id', {'app': '1', 'reason': why.$1, if (why.$2) 'block': '1'});
      _d.items.remove(x);
      _d.changed();
      if (mounted) Native.say(context, yes ? '${x['name']} is now a member' : why.$2 ? '${x['name']} was declined and blocked' : 'Request declined');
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

/// Declining a request, with a reason if the admin wants to give one. Answers the reason ('' for none) and whether to block them too, or null for Cancel.
class DeclineSheet extends StatefulWidget {
  final String name;
  final List<String> reasons;
  const DeclineSheet(this.name, this.reasons, {super.key});
  @override
  State<DeclineSheet> createState() => _DeclineSheetState();
}

class _DeclineSheetState extends State<DeclineSheet> {
  final _t = TextEditingController();
  bool _block = false;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Decline ${widget.name}?', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('With a reason, they get a notification. Without one, the request is declined quietly.', style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
                const SizedBox(height: 10),
                for (final r in widget.reasons)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(_t.text == r ? Icons.radio_button_checked : Icons.radio_button_off, color: _t.text == r ? c.primary : c.onSurfaceVariant),
                    title: Text(r, style: const TextStyle(fontSize: 14.5)),
                    onTap: () => setState(() => _t.text = _t.text == r ? '' : r),
                  ),
                const SizedBox(height: 8),
                TextField(controller: _t, onChanged: (_) => setState(() {}), minLines: 2, maxLines: 4, maxLength: 200, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Reason (optional)')),
                CheckboxListTile(value: _block, onChanged: (v) => setState(() => _block = v == true), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero, dense: true, title: const Text('Also block them, so they can\'t ask again', style: TextStyle(fontSize: 14.5))),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: c.error, foregroundColor: c.onError), onPressed: () => Navigator.pop(context, (_t.text.trim(), _block)), child: Text(_t.text.trim().isEmpty ? 'Decline' : 'Decline and tell'))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The members of a group, admins first: find someone, make them an admin, or take them out.
class GroupMembersPage extends StatefulWidget {
  final String name;
  const GroupMembersPage(this.name, {super.key});
  @override
  State<GroupMembersPage> createState() => _GroupMembersPageState();
}

class _GroupMembersPageState extends State<GroupMembersPage> {
  late Paged _d = _find('');
  final _busy = <int>{};
  Timer? _wait;

  Paged _find(String q) => Paged('group_members', query: {'u': widget.name, if (q.isNotEmpty) 'q': q})..start();

  void _type(String q) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      final old = _d;
      setState(() => _d = _find(q.trim()));
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _d.dispose();
    super.dispose();
  }

  /// Muting: still a member, but no posts or comments in this group for a while.
  Future<void> _mute(Json x, bool on) async {
    final id = x['id'] as int, name = '${x['name']}', d = _d;
    final days = on
        ? await showDialog<int>(
            context: context,
            builder: (c) => SimpleDialog(title: Text('Mute $name for how long?'), children: [
              const Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text('They stay in the group and can read it, but can\'t post or comment here until the time ends.')),
              for (final n in const [1, 7, 30]) SimpleDialogOption(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), onPressed: () => Navigator.pop(c, n), child: Text(n == 1 ? '1 day' : '$n days', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              SimpleDialogOption(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), onPressed: () => Navigator.pop(c), child: const Text('Cancel', style: TextStyle(fontSize: 16))),
            ]))
        : (await sure(context, 'Unmute $name?', 'Unmute', text: 'They can post and comment in this group again.') ? 0 : null);
    if (days == null || !mounted) return;
    setState(() => _busy.add(id));
    try {
      final r = await GkApi.post('/includes/ajax/modules/gk-group.php?do=${on ? 'mute' : 'unmute'}&id=${d.first['id']}&uid=$id', {'app': '1', if (on) 'days': '$days'});
      x['muted'] = r['muted'] is int ? r['muted'] : days * 86400;
      d.changed();
      if (mounted) Native.say(context, on ? '$name is muted for ${days == 1 ? '1 day' : '$days days'}' : '$name can post again');
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  Future<void> _do(Json x, String what) async {
    if (what == 'mute' || what == 'unmute') return _mute(x, what == 'mute');
    final id = x['id'] as int, name = '${x['name']}', d = _d;
    final ok = await switch (what) {
      'group-admin-addation' => sure(context, 'Make $name an admin?', 'Make admin', text: 'Admins can approve requests, edit the rules, and remove members.'),
      'group-admin-remove' => sure(context, 'Remove $name as admin?', 'Remove as admin', text: 'They stay in the group as a member.'),
      'block' => sure(context, 'Block $name from this group?', 'Block', text: 'They are removed and can\'t join, ask to join, be invited or comment here. They are not told about it. You can unblock them any time.'),
      _ => sure(context, 'Remove $name from the group?', 'Remove', text: 'They can ask to join again.'),
    };
    if (!ok || !mounted) return;
    setState(() => _busy.add(id));
    try {
      what == 'block' ? await GkApi.post('/includes/ajax/modules/gk-group.php?do=block&id=${d.first['id']}&uid=$id', {'app': '1'}) : await GkApi.connect(what, d.first['id'] as int, uid: id);
      if (what == 'group-member-remove' || what == 'block') {
        d.items.remove(x);
        d.first['count'] = ((d.first['count'] as int? ?? 1) - 1).clamp(0, 1 << 31);
        if (d.more) await d.refresh(); // the next page moved up by one
      } else {
        x['admin'] = what == 'group-admin-addation';
      }
      d.changed();
      if (mounted) Native.say(context, switch (what) { 'group-admin-addation' => '$name is now an admin', 'group-admin-remove' => '$name is no longer an admin', 'block' => '$name was blocked', _ => '$name was removed' });
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: c.surface,
      appBar: AppBar(title: const Text('Members'), actions: [IconButton(tooltip: 'Blocked', icon: const Icon(Icons.block), onPressed: () async { await Native.push(GroupBlockedPage(widget.name)); if (mounted) _d.refresh(); })]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 4), child: TextField(onChanged: _type, textInputAction: TextInputAction.search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Find a member', isDense: true))),
        Expanded(
          child: PagedList(
            _d,
            key: ObjectKey(_d),
            empty: 'No member with that name',
            header: ListenableBuilder(
              listenable: _d,
              builder: (_, __) => _d.first['count'] is! int || _d.query.containsKey('q') ? const SizedBox() : Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text('${count(_d.first['count'] as int)} member${_d.first['count'] == 1 ? '' : 's'}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.onSurfaceVariant))),
            ),
            item: (context, x, __) {
              final own = x['owner'] == true, admin = x['admin'] == true, mute = x['muted'] as int? ?? 0;
              return ListTile(
                key: ValueKey(x['id']),
                leading: Avatar('${x['image']}', 22),
                title: NameLine(x),
                subtitle: Text(own ? 'Owner' : admin ? 'Admin · @${x['username']}' : mute > 0 ? 'Muted, ${ago(mute)} left · @${x['username']}' : '@${x['username']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: own || admin ? c.primary : c.onSurfaceVariant)),
                onTap: () => Native.push(ProfilePage(id: x['id'] as int)),
                trailing: own || x['id'] == _d.first['uid']
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: 'Manage member',
                        enabled: !_busy.contains(x['id']),
                        onSelected: (w) => _do(x, w),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: admin ? 'group-admin-remove' : 'group-admin-addation', child: Text(admin ? 'Remove as admin' : 'Make admin')),
                          if (!admin) PopupMenuItem(value: mute > 0 ? 'unmute' : 'mute', child: Text(mute > 0 ? 'Unmute' : 'Mute')),
                          PopupMenuItem(value: 'group-member-remove', child: Text('Remove from group', style: TextStyle(color: c.error))),
                          if (!admin) PopupMenuItem(value: 'block', child: Text('Block from group', style: TextStyle(color: c.error))),
                        ],
                      ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Who is blocked from a group, with a button to unblock.
class GroupBlockedPage extends StatefulWidget {
  final String name;
  const GroupBlockedPage(this.name, {super.key});
  @override
  State<GroupBlockedPage> createState() => _GroupBlockedPageState();
}

class _GroupBlockedPageState extends State<GroupBlockedPage> {
  late final _d = Paged('group_blocked', query: {'u': widget.name})..start();
  final _busy = <int>{};

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  Future<void> _unblock(Json x) async {
    final id = x['id'] as int;
    if (!await sure(context, 'Unblock ${x['name']}?', 'Unblock', text: 'They can join or ask to join this group again.') || !mounted) return;
    setState(() => _busy.add(id));
    try {
      await GkApi.post('/includes/ajax/modules/gk-group.php?do=unblock&id=${_d.first['id']}&uid=$id', {'app': '1'});
      _d.items.remove(x);
      _d.changed();
      if (mounted) Native.say(context, '${x['name']} was unblocked');
      if (_d.more) await _d.refresh();
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Blocked')),
        body: PagedList(
          _d,
          empty: 'No one is blocked',
          item: (context, x, __) => ListTile(
            key: ValueKey(x['id']),
            leading: Avatar('${x['image']}', 22),
            title: NameLine(x),
            subtitle: Text(['${x['by'] ?? ''}'.isEmpty ? '' : 'Blocked by ${x['by']}', ago(x['ago'])].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => Native.push(ProfilePage(id: x['id'] as int)),
            trailing: OutlinedButton(onPressed: _busy.contains(x['id']) ? null : () => _unblock(x), child: const Text('Unblock')),
          ),
        ),
      );
}

/// What the admins of a group did: approvals, removals, blocks, new admins, rule changes.
class GroupHistoryPage extends StatefulWidget {
  final String name;
  const GroupHistoryPage(this.name, {super.key});
  @override
  State<GroupHistoryPage> createState() => _GroupHistoryPageState();
}

class _GroupHistoryPageState extends State<GroupHistoryPage> {
  static const _icons = {'accept': Icons.check_circle_outline, 'decline': Icons.cancel_outlined, 'remove': Icons.person_remove_outlined, 'block': Icons.block, 'unblock': Icons.lock_open, 'admin_add': Icons.shield_outlined, 'admin_remove': Icons.remove_moderator_outlined, 'rules': Icons.rule, 'mute': Icons.volume_off_outlined, 'unmute': Icons.volume_up_outlined, 'post_approve': Icons.task_alt, 'post_decline': Icons.unpublished_outlined, 'post_delete': Icons.delete_outline, 'comment_delete': Icons.comments_disabled_outlined};
  late final _d = Paged('group_history', query: {'u': widget.name})..start();

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: PagedList(
        _d,
        empty: 'Nothing yet. What the admins do with members, posts and rules will show here.',
        item: (context, x, __) => ListTile(
          key: ValueKey(x['id']),
          leading: Icon(_icons[x['action']] ?? Icons.history, color: c.primary),
          title: Text.rich(TextSpan(children: [TextSpan(text: '${x['name']} ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${x['text']}')]), style: const TextStyle(fontSize: 15)),
          subtitle: Text(['${x['note'] ?? ''}'.isEmpty ? '' : '“${x['note']}”', ago(x['ago'])].where((s) => s.isNotEmpty).join('\n')),
        ),
      ),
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
