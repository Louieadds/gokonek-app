import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'extras.dart';
import 'form.dart';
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
    final why = yes ? ('', false) : await showModalBottomSheet<(String, bool)>(context: context, useRootNavigator: true, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => DeclineSheet('${x['name']}', [for (final r in _d.first['reasons'] as List? ?? []) '$r'], canBlock: _d.first['me'] != 'mod'));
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
        appBar: AppBar(title: const Text('Join requests'), actions: [ListenableBuilder(listenable: _d, builder: (_, __) => _d.first['me'] == 'mod' ? const SizedBox() : IconButton(tooltip: 'Rules and questions', icon: const Icon(Icons.rule), onPressed: () => Native.push(GroupRulesPage(widget.name))))]),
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

/// Posts that wait for an answer, for the admins and moderators of a group.
class GroupPendingPage extends StatefulWidget {
  final String name;
  const GroupPendingPage(this.name, {super.key});
  @override
  State<GroupPendingPage> createState() => _GroupPendingPageState();
}

class _GroupPendingPageState extends State<GroupPendingPage> {
  late final _d = Paged('group_pending', query: {'u': widget.name})..start();
  final _busy = <int>{};

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  Future<void> _answer(Json p, bool yes) async {
    final id = p['id'] as int;
    if (!yes && !await sure(context, 'Decline this post?', 'Decline', text: 'The post will be deleted. This cannot be undone.')) return;
    if (!mounted) return;
    setState(() => _busy.add(id));
    try {
      await GkApi.postAction(yes ? 'approve_post' : 'delete_post', id);
      _d.items.remove(p);
      _d.changed();
      if (mounted) Native.say(context, yes ? 'Approved. The group can see it now.' : 'Post declined');
      if (_d.items.isEmpty) await _d.refresh(); // the next ones moved up
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy.remove(id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Posts to approve')),
        body: PagedList(
          _d,
          empty: '',
          header: ListenableBuilder(
            listenable: _d,
            builder: (_, __) => _d.loaded && _d.items.isEmpty && !_d.busy ? const Nothing(icon: Icons.fact_check_outlined, title: 'No posts are waiting', text: 'Posts that need your approval will show here.') : const SizedBox(),
          ),
          item: (_, p, __) {
            final wait = _busy.contains(p['id']);
            return Column(key: ValueKey(p['id']), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FeedItem(p, changed: () {}),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                child: Row(children: [
                  Expanded(child: OutlinedButton(onPressed: wait ? null : () => _answer(p, false), child: const Text('Decline'))),
                  const SizedBox(width: 10),
                  Expanded(child: FilledButton(onPressed: wait ? null : () => _answer(p, true), child: const Text('Approve'))),
                ]),
              ),
            ]);
          },
        ),
      );
}

/// Declining a request, with a reason if the admin wants to give one. Answers the reason ('' for none) and whether to block them too, or null for Cancel.
class DeclineSheet extends StatefulWidget {
  final String name;
  final List<String> reasons;
  final bool canBlock;
  const DeclineSheet(this.name, this.reasons, {this.canBlock = true, super.key});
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
                if (widget.canBlock) CheckboxListTile(value: _block, onChanged: (v) => setState(() => _block = v == true), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero, dense: true, title: const Text('Also block them, so they can\'t ask again', style: TextStyle(fontSize: 14.5))),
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
      'mod_add' => sure(context, 'Make $name a moderator?', 'Make moderator', text: 'Moderators approve or decline requests and posts, delete posts and comments, and mute members. They can\'t change the group, remove or block people, or choose admins.'),
      'mod_remove' => sure(context, 'Remove $name as moderator?', 'Remove as moderator', text: 'They stay in the group as a member.'),
      'block' => sure(context, 'Block $name from this group?', 'Block', text: 'They are removed and can\'t join, ask to join, be invited or comment here. They are not told about it. You can unblock them any time.'),
      _ => sure(context, 'Remove $name from the group?', 'Remove', text: 'They can ask to join again.'),
    };
    if (!ok || !mounted) return;
    setState(() => _busy.add(id));
    try {
      const own = {'block', 'mod_add', 'mod_remove'};
      own.contains(what) ? await GkApi.post('/includes/ajax/modules/gk-group.php?do=$what&id=${d.first['id']}&uid=$id', {'app': '1'}) : await GkApi.connect(what, d.first['id'] as int, uid: id);
      if (what == 'group-member-remove' || what == 'block') {
        d.items.remove(x);
        d.first['count'] = ((d.first['count'] as int? ?? 1) - 1).clamp(0, 1 << 31);
        if (d.more) await d.refresh(); // the next page moved up by one
      } else if (what.startsWith('mod_')) {
        x['mod'] = what == 'mod_add';
        if (x['mod'] == true) x['muted'] = 0;
      } else {
        x['admin'] = what == 'group-admin-addation';
        x['mod'] = false;
      }
      d.changed();
      if (mounted) Native.say(context, switch (what) { 'group-admin-addation' => '$name is now an admin', 'group-admin-remove' => '$name is no longer an admin', 'mod_add' => '$name is now a moderator', 'mod_remove' => '$name is no longer a moderator', 'block' => '$name was blocked', _ => '$name was removed' });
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
      appBar: AppBar(title: const Text('Members'), actions: [ListenableBuilder(listenable: _d, builder: (_, __) => _d.first['me'] == 'mod' ? const SizedBox() : IconButton(tooltip: 'Blocked', icon: const Icon(Icons.block), onPressed: () async { await Native.push(GroupBlockedPage(widget.name)); if (mounted) _d.refresh(); }))]),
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
              final own = x['owner'] == true, admin = x['admin'] == true, mute = x['muted'] as int? ?? 0, mod = x['mod'] == true, boss = _d.first['me'] != 'mod';
              return ListTile(
                key: ValueKey(x['id']),
                leading: Avatar('${x['image']}', 22),
                title: NameLine(x),
                subtitle: Text(own ? 'Owner' : admin ? 'Admin · @${x['username']}' : mod ? 'Moderator · @${x['username']}' : mute > 0 ? 'Muted, ${ago(mute)} left · @${x['username']}' : '@${x['username']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: own || admin || mod ? c.primary : c.onSurfaceVariant)),
                onTap: () => Native.push(ProfilePage(id: x['id'] as int)),
                trailing: own || x['id'] == _d.first['uid'] || (!boss && (admin || mod))
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: 'Manage member',
                        enabled: !_busy.contains(x['id']),
                        onSelected: (w) => _do(x, w),
                        itemBuilder: (_) => [
                          if (boss) PopupMenuItem(value: admin ? 'group-admin-remove' : 'group-admin-addation', child: Text(admin ? 'Remove as admin' : 'Make admin')),
                          if (boss && !admin) PopupMenuItem(value: mod ? 'mod_remove' : 'mod_add', child: Text(mod ? 'Remove as moderator' : 'Make moderator')),
                          if (!admin && !mod) PopupMenuItem(value: mute > 0 ? 'unmute' : 'mute', child: Text(mute > 0 ? 'Unmute' : 'Mute')),
                          if (boss) PopupMenuItem(value: 'group-member-remove', child: Text('Remove from group', style: TextStyle(color: c.error))),
                          if (boss && !admin) PopupMenuItem(value: 'block', child: Text('Block from group', style: TextStyle(color: c.error))),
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
  static const _icons = {'accept': Icons.check_circle_outline, 'decline': Icons.cancel_outlined, 'remove': Icons.person_remove_outlined, 'block': Icons.block, 'unblock': Icons.lock_open, 'admin_add': Icons.shield_outlined, 'admin_remove': Icons.remove_moderator_outlined, 'rules': Icons.rule, 'mod_add': Icons.verified_user_outlined, 'mod_remove': Icons.remove_moderator_outlined, 'appeal_yes': Icons.balance, 'mute': Icons.volume_off_outlined, 'unmute': Icons.volume_up_outlined, 'post_approve': Icons.task_alt, 'post_decline': Icons.unpublished_outlined, 'post_delete': Icons.delete_outline, 'comment_delete': Icons.comments_disabled_outlined};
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

/// All settings of a group: pictures, name, who can join and post, delete. The website checks and saves everything.
/// Answers the new address of the group when it changed, or '' when the group was deleted.
class GroupEditPage extends StatefulWidget {
  final String name;
  const GroupEditPage(this.name, {super.key});
  @override
  State<GroupEditPage> createState() => _GroupEditPageState();
}

class _GroupEditPageState extends State<GroupEditPage> {
  static const _privacy = [
    ('public', Icons.public, 'Public', 'Anyone can see the posts and join right away.'),
    ('closed', Icons.lock_outline, 'Closed', 'Anyone can find it. People ask to join, and only members see the posts.'),
    ('secret', Icons.visibility_off_outlined, 'Secret', 'Only members and invited people can find it.'),
  ];
  late String _name = widget.name;
  Json? _g;
  String _error = '', _was = '';
  bool _busy = false;
  final _title = TextEditingController(), _url = TextEditingController(), _about = TextEditingController();

  String get _now => [_title.text.trim(), _url.text.trim(), _about.text.trim(), for (final k in ['privacy', 'category', 'country', 'language', 'chat', 'publish', 'approve']) '${_g?[k]}'].join('\u0000');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final t in [_title, _url, _about]) { t.dispose(); }
    super.dispose();
  }

  Future<Json> _read() async {
    final g = await GkApi.get('group_edit', {'u': _name});
    if (g['ok'] != true) throw GkError('${g['error'] ?? 'This group is not available.'}');
    return g;
  }

  Future<void> _load() async {
    setState(() => _error = '');
    try {
      final g = await _read();
      if (!mounted) return;
      _title.text = '${g['title']}';
      _url.text = '${g['name']}';
      _about.text = '${g['about']}';
      _g = g;
      _was = _now;
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Please try again.');
    }
  }

  /// Changes one picture; what is typed and not saved yet stays.
  Future<void> _picture(bool cover, bool remove) async {
    final id = _g!['id'] as int, handle = cover ? 'cover-group' : 'picture-group';
    XFile? x;
    if (remove) {
      if (!await sure(context, cover ? 'Remove the cover photo?' : 'Remove the group picture?', 'Remove', text: 'A picture that fits the category will be used.')) return;
    } else {
      x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
      if (x == null) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      x == null ? await GkApi.post('/includes/ajax/users/image_delete.php', {'handle': handle, 'id': '$id'}) : await GkApi.upload(x.path, x.name, handle: handle, more: {'id': '$id'});
      final g = await _read();
      for (final k in ['avatar', 'cover', 'own_avatar', 'own_cover']) { _g![k] = g[k]; }
      if (mounted) Native.say(context, x == null ? 'Removed' : 'Changed');
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    final g = _g!, asks = g['asks'] as int? ?? 0, waits = g['waits'] as int? ?? 0;
    FocusScope.of(context).unfocus();
    if (_title.text.trim().length < 3) return Native.say(context, 'The group name needs at least 3 letters.');
    if (!RegExp(r'^[A-Za-z0-9._]{3,}$').hasMatch(_url.text.trim())) return Native.say(context, 'The web address needs at least 3 letters or numbers, with no spaces.');
    if (g['privacy'] == 'public' && g['privacy_was'] != 'public' && !await sure(context, 'Make this group public?', 'Make public', text: 'Anyone can see its posts and join right away.${asks == 0 ? '' : asks == 1 ? ' The 1 person waiting to join becomes a member.' : ' The $asks people waiting to join become members.'}')) return;
    if (!mounted) return;
    if (g['approve'] != true && waits > 0 && !await sure(context, 'Turn off post approval?', 'Turn off', text: waits == 1 ? 'The post that is waiting will show in the group.' : 'The $waits posts that are waiting will show in the group.')) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final r = await GkApi.post('/includes/ajax/modules/create.php?type=group&do=edit&edit=settings&id=${g['id']}', {
        'title': _title.text.trim(), 'username': _url.text.trim(), 'description': _about.text.trim(),
        for (final k in ['privacy', 'category', 'country', 'language']) k: '${g[k]}',
        if (g['chat'] == true) 'chatbox_enabled': 'on', if (g['publish'] == true) 'group_publish_enabled': 'on', if (g['approve'] == true) 'group_publish_approval_enabled': 'on',
      });
      final to = Uri.tryParse('${r['go'] ?? ''}')?.pathSegments ?? const <String>[];
      _name = to.length > 1 ? to.last : _url.text.trim();
      _was = _now;
      if (mounted) { Native.say(context, 'The settings of your group have been saved'); Navigator.pop(context, _name); }
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    if (!await sure(context, 'Delete ${_g!['title']}?', 'Delete group', text: 'The group and its list of members will be deleted for everyone. This cannot be undone.') || !mounted) return;
    setState(() => _busy = true);
    try {
      await GkApi.post('/includes/ajax/modules/delete.php', {'handle': 'group', 'id': '${_g!['id']}'});
      if (mounted) { Native.say(context, 'The group was deleted'); Navigator.pop(context, ''); }
    } catch (e) {
      if (mounted) { Native.say(context, e); setState(() => _busy = false); }
    }
  }

  Future<void> _choose(String key, String title, String list) async {
    final v = await chooseOne(context, title, [for (final o in _g![list] as List? ?? []) if (o is List && o.length > 1) o], '${_g![key]}');
    if (v != null && mounted) setState(() => _g![key] = v);
  }

  String _label(String key, String list) {
    for (final o in _g![list] as List? ?? []) { if (o is List && o.length > 1 && '${o[0]}' == '${_g![key]}') return '${o[1]}'; }
    return 'Choose';
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (done, _) async {
          if (done || _busy) return;
          if (_g != null && _now != _was && !await sure(context, 'Leave without saving?', 'Leave', text: 'Your changes will be lost.')) return;
          if (context.mounted) Navigator.pop(context);
        },
        child: Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: const Text('Group settings')),
          body: _g == null
              ? Center(child: _error.isEmpty ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: _load, child: const Text('Try again'))])))
              : _form(context, _g!),
          bottomNavigationBar: _g == null ? null : SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom), child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Please wait…' : 'Save')))),
        ),
      );

  Widget _box(BuildContext context, String title, List<Widget> l) => Container(
        decoration: Look.card(context),
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.only(bottom: 10),
        child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 8), child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))), ...l, const SizedBox(height: 6)])),
      );

  Widget _photo(String title, Widget pic, bool cover, bool own) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
        child: Row(children: [
          pic,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 4, children: [
                TextButton(onPressed: _busy ? null : () => _picture(cover, false), child: const Text('Change')),
                if (own) TextButton(onPressed: _busy ? null : () => _picture(cover, true), child: const Text('Remove')),
              ]),
            ]),
          ),
        ]),
      );

  Widget _field(TextEditingController t, String label, {String? help, int lines = 1, int? max}) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        child: TextField(controller: t, enabled: !_busy, minLines: lines, maxLines: lines == 1 ? 1 : 8, maxLength: max, textCapitalization: identical(t, _url) ? TextCapitalization.none : TextCapitalization.sentences, autocorrect: !identical(t, _url), decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3, counterText: '')),
      );

  Widget _form(BuildContext context, Json g) {
    final c = Theme.of(context).colorScheme;
    Widget pick(String title, String key, String list) => ListTile(title: Text(title), subtitle: Text(_label(key, list)), trailing: const Icon(Icons.expand_more), onTap: _busy ? null : () => _choose(key, title, list));
    Widget onOff(String title, String text, String key) => SwitchListTile(title: Text(title), subtitle: Text(text), value: g[key] == true, onChanged: _busy ? null : (v) => setState(() => g[key] = v));
    return ListView(padding: const EdgeInsets.all(10), children: [
      _box(context, 'Pictures', [
        _photo('Group picture', Avatar('${g['avatar']}', 32), false, g['own_avatar'] == true),
        _photo('Cover photo', ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 96, height: 54, child: '${g['cover']}'.isEmpty ? const DecoratedBox(decoration: BoxDecoration(gradient: Look.fade)) : Pic('${g['cover']}', height: 54))), true, g['own_cover'] == true),
      ]),
      _box(context, 'About the group', [
        _field(_title, 'Group name', max: 100),
        _field(_about, 'Description', lines: 3),
        _field(_url, 'Web address', help: 'gokonek.com/groups/${g['name']}. Old links stop working when you change it.'),
        pick('Category', 'category', 'categories'),
        pick('Country', 'country', 'countries'),
        pick('Language', 'language', 'languages'),
      ]),
      _box(context, 'Who can see and join', [
        for (final (k, icon, title, text) in _privacy)
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(text),
            trailing: Icon(g['privacy'] == k ? Icons.radio_button_checked : Icons.radio_button_off, color: g['privacy'] == k ? c.primary : null),
            selected: g['privacy'] == k,
            onTap: _busy ? null : () => setState(() => g['privacy'] = k),
          ),
      ]),
      _box(context, 'Posts and chat', [
        onOff('Members can post', 'When off, only the admins post.', 'publish'),
        onOff('Approve posts first', 'Posts of members show after an admin or moderator approves them.', 'approve'),
        if (g['can_chat'] == true) onOff('Group chat', 'A chat box for the members of this group.', 'chat'),
      ]),
      if (g['can_earn'] == true) _box(context, 'Paid group', [ListTile(leading: const Icon(Icons.payments_outlined), title: const Text('Plans and coupons'), subtitle: const Text('Members pay to see the posts.'), trailing: const Icon(Icons.chevron_right), onTap: _busy ? null : () => Native.open('/groups/$_name/settings/monetization'))]),
      if (g['owner'] == true) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: OutlinedButton.icon(onPressed: _busy ? null : _delete, style: OutlinedButton.styleFrom(foregroundColor: c.error), icon: const Icon(Icons.delete_outline), label: const Text('Delete group'))),
    ]);
  }
}

/// Groups where this member was removed as admin: appeal to GoKonek within 30 days.
class GroupAppealsPage extends StatefulWidget {
  const GroupAppealsPage({super.key});
  @override
  State<GroupAppealsPage> createState() => _GroupAppealsPageState();
}

class _GroupAppealsPageState extends State<GroupAppealsPage> {
  late final _d = Paged('group_appeals')..start();

  @override
  void dispose() {
    _d.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Appeals')),
        body: PagedList(_d, empty: 'Nothing to appeal', item: (_, x, __) => Padding(key: ValueKey(x['id']), padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: AppealCard(x, email: '${_d.first['email'] ?? ''}', done: _d.refresh))),
      );
}

/// "You were removed as admin of ...", with a button to appeal while it is still possible.
class AppealCard extends StatelessWidget {
  final Json x;
  final String? email;
  final Future<void> Function() done;
  const AppealCard(this.x, {this.email, required this.done, super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, open = x['open'] == true;
    return Container(
      decoration: Look.card(context),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(open ? Icons.hourglass_top : Icons.balance, color: c.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(open ? 'Your appeal about ${x['title']} is with GoKonek. You get a notification when it is answered.' : 'You were removed as admin of ${x['title']}. Not right? You have ${x['days'] == 1 ? '1 day' : '${x['days']} days'} left to appeal.')),
        ]),
        if (!open) Padding(padding: const EdgeInsets.only(top: 12), child: FilledButton(onPressed: () async { if (await Native.push<bool>(AppealPage(x, email: email)) == true) await done(); }, child: const Text('Appeal to GoKonek'))),
      ]),
    );
  }
}

/// The reason, and the proof: a code sent to the first email of the account, or a mobile number for a call.
class AppealPage extends StatefulWidget {
  final Json x;
  final String? email;
  final bool page; // about a page, not a group
  const AppealPage(this.x, {this.email, this.page = false, super.key});
  @override
  State<AppealPage> createState() => _AppealPageState();
}

class _AppealPageState extends State<AppealPage> {
  final _reason = TextEditingController(), _code = TextEditingController(), _phone = TextEditingController();
  late String? _email = widget.email;
  bool _busy = false, _sending = false, _byPhone = false;
  String _sent = '', _error = '';

  @override
  void initState() {
    super.initState();
    if (_email == null) _load();
  }

  @override
  void dispose() {
    for (final t in [_reason, _code, _phone]) { t.dispose(); }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await GkApi.get('group_appeals', {'id': '0'});
      if (mounted) setState(() => _email = '${r['email'] ?? ''}');
    } catch (_) {
      if (mounted) setState(() => _email = '');
    }
  }

  Future<void> _ask() async {
    setState(() { _sending = true; _error = ''; });
    try {
      final r = await GkApi.post('/includes/ajax/modules/gk-${widget.page ? 'page' : 'group'}.php?do=appeal_code&id=${widget.x['id']}', {'app': '1'});
      if (widget.page && r['ok'] != true) throw GkError('${r['message'] ?? 'No connection. Please try again.'}');
      if (mounted) setState(() => _sent = '${r['message'] ?? 'We sent you a code'}');
    } catch (e) {
      if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Please try again.');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _send() async {
    final phone = _byPhone || _email == '';
    if (_reason.text.trim().length < 10) return setState(() => _error = 'Tell GoKonek why you should ${widget.page ? 'run this page' : 'be the admin'} again.');
    if (!phone && _code.text.trim().isEmpty) return setState(() => _error = 'Write the code from your email.');
    if (phone && _phone.text.replaceAll(RegExp(r'\D'), '').length < 10) return setState(() => _error = 'Write your mobile number.');
    setState(() { _busy = true; _error = ''; });
    try {
      await GkApi.post('/includes/ajax/modules/gk-${widget.page ? 'page.php?do=appeal_send' : 'group.php?do=appeal'}&id=${widget.x['id']}', {'app': '1', 'reason': _reason.text.trim(), if (phone) 'phone': _phone.text.trim() else 'code': _code.text.trim()});
      if (!mounted) return;
      Native.say(context, 'Your appeal was sent to GoKonek');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is GkError ? e.message : 'No connection. Please try again.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, phone = _byPhone || _email == '', small = TextStyle(fontSize: 13.5, color: c.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Appeal to GoKonek')),
      body: _email == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${widget.x['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              TextField(controller: _reason, enabled: !_busy, minLines: 4, maxLines: 8, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: widget.page ? 'Why should you run this page again?' : 'Why should you be the admin again?', alignLabelWithHint: true, counterText: '')),
              const SizedBox(height: 18),
              const Text('Prove it is your account', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              if (phone) ...[
                Text('GoKonek will call you and ask for proof.', style: small),
                const SizedBox(height: 10),
                TextField(controller: _phone, enabled: !_busy, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number')),
              ] else ...[
                Text(_sent.isEmpty ? 'We send a code to your first email here: $_email' : _sent, style: small),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: _code, enabled: !_busy, keyboardType: TextInputType.number, maxLength: 6, autofillHints: const [AutofillHints.oneTimeCode], decoration: const InputDecoration(labelText: '6-digit code', counterText: ''))),
                  const SizedBox(width: 10),
                  OutlinedButton(onPressed: _sending || _busy ? null : _ask, child: Text(_sent.isEmpty ? 'Send code' : 'Send again')),
                ]),
              ],
              if (_email != '') Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _busy ? null : () => setState(() { _byPhone = !_byPhone; _error = ''; }), child: Text(phone ? 'Use my email instead' : 'I can\'t open that email'))),
              if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error, style: TextStyle(color: c.error))),
              const SizedBox(height: 14),
              FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending…' : 'Send appeal')),
            ]),
    );
  }
}
