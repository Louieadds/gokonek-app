import 'package:flutter/material.dart';

import 'api.dart';
import 'ask.dart';
import 'extras.dart';
import 'form.dart';
import 'groupadmin.dart' show AppealPage;
import 'look.dart';
import 'people.dart';
import 'widgets.dart';

/// Everything a page changes goes to the website's own address, which checks who may do what.
Future<Json> tellPage(String act, int id, [Map<String, String> body = const {}]) => GkApi.post('/includes/ajax/modules/gk-page.php?do=$act&id=$id', body);

const pageRoles = {'admin': 'Admin', 'owner': 'Owner', 'editor': 'Editor', 'moderator': 'Moderator'};

/// How long ago, for a time the website gives in UTC.
String _since(dynamic t) {
  final d = DateTime.tryParse('${'$t'.replaceFirst(' ', 'T')}Z');
  final s = d == null ? 0 : DateTime.now().toUtc().difference(d).inSeconds;
  return d == null ? '' : ago(s < 0 ? 0 : s);
}

/// Mutes, blocks or lets someone back. True when it was done.
Future<bool> carePerson(BuildContext context, int page, int uid, int days) async {
  if (days == 0 && !await sure(context, 'Block this person from the page?', 'Block', text: 'They can no longer comment, message, review or ask for a quote on this page.')) return false;
  if (!context.mounted) return false;
  try {
    await tellPage('block', page, {'user': '$uid', 'days': '$days'});
    if (context.mounted) Native.say(context, days == 0 ? 'Blocked' : days < 0 ? 'They can write on the page again' : 'Muted for $days day${days == 1 ? '' : 's'}');
    return true;
  } catch (e) {
    if (context.mounted) Native.say(context, e);
    return false;
  }
}

/// What the team of a page may do with a comment, for the menu of that comment.
List<PopupMenuEntry<String>> careMenu(Json x) {
  final t = mapOf(x['care']);
  if (t.isEmpty) return const [];
  return [
    PopupMenuItem(value: 'care_hide', child: Text(x['hidden'] == true ? 'Show comment' : 'Hide comment')),
    if (t['team'] != true) const PopupMenuItem(value: 'care_mute', child: Text('Mute 7 days on this page')),
    if (t['team'] != true && t['admin'] == true) const PopupMenuItem(value: 'care_block', child: Text('Block from this page')),
  ];
}

Future<void> careComment(BuildContext context, Json x, String pick) async {
  final t = mapOf(x['care']), page = whole(t['page']);
  if (pick != 'care_hide') { await carePerson(context, page, whole(t['user']), pick == 'care_block' ? 0 : 7); return; }
  final hide = x['hidden'] != true;
  try {
    await tellPage('comment', page, {'comment': '${x['id']}', 'hide': hide ? '1' : ''});
    x['hidden'] = hide;
    if (context.mounted) Native.say(context, hide ? 'Hidden. Only the writer and your team see it.' : 'Everyone can see it again');
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}

/// For one member on a page: an invitation to its team, or an appeal after the role was taken.
class PageNotes extends StatelessWidget {
  final Json s, invite, appeal;
  final Future<void> Function() done;
  const PageNotes(this.s, {super.key, required this.invite, required this.appeal, required this.done});

  Future<void> _answer(BuildContext context, bool yes) async {
    final owner = invite['role'] == 'owner';
    if (yes && owner && !await sure(context, 'Become the owner of ${s['title']}?', 'Accept', text: 'You alone will choose the Admins and can delete the page.')) return;
    if (!yes && context.mounted && !await sure(context, 'Decline this invitation?', 'Decline')) return;
    try {
      await tellPage('invite_answer', whole(s['id']), {if (yes) 'yes': '1'});
      if (context.mounted) Native.say(context, yes ? 'You are now ${invite['title']} of ${s['title']}' : 'Declined');
    } catch (e) { if (context.mounted) Native.say(context, e); }
    await done();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, small = TextStyle(fontSize: 13.5, height: 1.4, color: c.onSurfaceVariant), days = whole(appeal['days']);
    Widget line(IconData i, String t, String sub) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, color: c.primary), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text(sub, style: small)]))]);
    return Column(children: [
      if (invite.isNotEmpty) boxed(context, [
        line(Icons.group_add_outlined, invite['role'] == 'owner' ? '${invite['name']} wants to give you this page' : '${invite['name']} invited you to be ${invite['title']}', switch ('${invite['role']}') {
          'owner' => 'You become the owner: you alone choose the Admins and can delete the page.',
          'admin' => 'You can post, change the page, and invite Editors and Moderators.',
          'editor' => 'You can post, answer messages and reviews, manage comments and work on requests.',
          _ => 'You can answer messages and reviews, manage comments and work on requests.',
        }),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: OutlinedButton(onPressed: () => _answer(context, false), child: const Text('Decline'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () => _answer(context, true), child: const Text('Accept')))]),
      ]),
      if (appeal.isNotEmpty) boxed(context, [
        if (appeal['open'] == true) line(Icons.hourglass_top, 'Your appeal is with GoKonek', 'You get a notification when it is answered.')
        else ...[
          line(Icons.balance, appeal['kind'] == 'owner' ? 'You gave this page to a new owner' : 'You were removed as Admin of this page', 'Not right? You have $days day${days == 1 ? '' : 's'} left to appeal.'),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () async { if (await Native.push<bool>(AppealPage({'id': s['id'], 'title': s['title']}, email: '${appeal['email'] ?? ''}', page: true)) == true) await done(); }, child: const Text('Appeal to GoKonek'))),
        ],
      ]),
    ]);
  }
}

/// Hidden comments, blocked people, replies and hidden words, and what the team did.
class PageManagePage extends StatefulWidget {
  final String name, show;
  const PageManagePage(this.name, {super.key, this.show = 'comments'});
  @override
  State<PageManagePage> createState() => _PageManagePageState();
}

class _PageManagePageState extends State<PageManagePage> with Asks, Loads {
  late String _at = widget.show;
  int _id = 0;
  final _replies = <TextEditingController>[];
  static const _tabs = {'comments': 'Hidden comments', 'people': 'Blocked and muted', 'replies': 'Replies and words', 'history': 'History'};

  @override
  Future<Json> read() async {
    if (_id == 0) {
      final p = await GkApi.get('page_tools', {'t': 'quotes', 'u': widget.name});
      if (p['ok'] != true) throw GkError('${p['error'] ?? 'No connection. Please try again.'}');
      _id = whole(p['id']);
    }
    return tellPage('manage', _id);
  }

  @override
  void got() {
    if (j!['admin'] != true && (_at == 'replies' || _at == 'history')) _at = 'comments';
    if (asks.isNotEmpty) return;
    final k = mapOf(j!['care']);
    ask('auto', 'pick', 'Auto-reply', v: '${k['auto'] ?? ''}', opts: const [['', 'Off'], ['closed', 'When the page is closed'], ['always', 'Always']]);
    ask('text', 'long', 'Message', v: '${k['text'] ?? ''}', max: 600, hint: 'Hi {name}, thank you for your message. We will answer when we open.', help: '{name} becomes the first name of the customer. It is sent once, when nobody answered in the last 12 hours.');
    ask('words', 'long', 'Words that hide a comment', v: (k['words'] as List? ?? const []).join('\n'), max: 3000, hint: 'One word or phrase on each line', help: 'A comment with one of these words waits in Hidden comments. Others do not see it.');
    for (final x in (k['replies'] as List? ?? const [])) { _replies.add(TextEditingController(text: '$x')); }
  }

  @override
  void dispose() { for (final t in _replies) { t.dispose(); } super.dispose(); }

  Future<void> _comment(Json x, String hide) async {
    if (hide.isNotEmpty && !await sure(context, 'Delete this comment?', 'Delete')) return;
    try { await tellPage('comment', _id, {'comment': '${x['id']}', 'hide': hide}); await load(); } catch (e) { if (mounted) Native.say(context, e); }
  }
  Future<void> _person(int uid, int days) async { if (await carePerson(context, _id, uid, days)) await load(); }

  void _save() {
    if (!check({'text': val('auto').isNotEmpty && val('text').length < 5 ? 'Write the message of the auto-reply' : null})) return;
    submit(() async {
      final l = [for (final t in _replies) if (t.text.trim().isNotEmpty) t.text.trim()];
      await tellPage('care', _id, {'auto': val('auto'), 'text': val('text'), 'words': val('words'), if (l.isEmpty) 'replies[0]': '', for (final (i, t) in l.indexed) 'replies[$i]': t});
      if (mounted) Native.say(context, 'Saved');
    });
  }

  Widget _who(Json x, String sub, {Widget? end}) => InkWell(onTap: () => openPerson({'uid': x['uid'] ?? x['id']}), child: Row(children: [Avatar('${x['picture']}', 20), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), Text(sub, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant))])), if (end != null) end]));

  List<Widget> _body(BuildContext context) {
    final admin = j!['admin'] == true, c = Theme.of(context).colorScheme;
    switch (_at) {
      case 'people':
        final l = maps(j!['people']);
        if (l.isEmpty) return const [Nothing(icon: Icons.how_to_reg_outlined, title: 'Nobody is blocked or muted', text: 'To mute or block someone, open the menu of their comment, or their chat with the page.')];
        return [for (final x in l) boxed(context, [
          _who(x, '${x['blocked'] == true ? 'Blocked' : 'Muted until ${x['until']}'}${'${x['by'] ?? ''}'.isEmpty ? '' : ', by ${x['by']}'}', end: x['blocked'] == true && !admin ? null : OutlinedButton(onPressed: () => _person(whole(x['id']), -1), child: Text(x['blocked'] == true ? 'Unblock' : 'Unmute'))),
        ], pad: const EdgeInsets.all(12))];
      case 'history':
        final l = maps(j!['history']);
        if (l.isEmpty) return const [Nothing(icon: Icons.history, title: 'Nothing yet', text: 'What your team does from now on shows here.')];
        return [boxed(context, [
          for (final x in l) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar('${x['picture']}', 17), const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [TextSpan(text: '${x['name']} ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: '${x['text']}${'${x['note'] ?? ''}'.isEmpty ? '' : ': ${x['note']}'}')]), style: const TextStyle(fontSize: 14, height: 1.4)),
              Text(_since(x['time']), style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
            ])),
          ])),
        ])];
      case 'replies':
        return [
          boxed(context, [boxTitle('Auto-reply'), q('auto'), if (val('auto').isNotEmpty) q('text'), if (val('auto') == 'closed') const Text('Set your opening hours in Business Details, so the page knows when it is closed.', style: TextStyle(fontSize: 13, height: 1.4))]),
          boxed(context, [
            boxTitle('Saved replies'),
            const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Your team can send these with one tap in the chats of the page.', style: TextStyle(fontSize: 13.5, height: 1.4))),
            for (final t in _replies) Row(key: ObjectKey(t), crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: t, minLines: 1, maxLines: 5, maxLength: 600, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Reply', isDense: true, filled: true, counterText: '')))),
              IconButton(tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () { setState(() => _replies.remove(t)); WidgetsBinding.instance.addPostFrameCallback((_) => t.dispose()); }),
            ]),
            if (_replies.length < 20) OutlinedButton.icon(onPressed: () => setState(() => _replies.add(TextEditingController())), icon: const Icon(Icons.add, size: 20), label: const Text('Add a reply')),
          ]),
          boxed(context, [boxTitle('Hidden words'), q('words')]),
        ];
    }
    final l = maps(j!['hidden']);
    if (l.isEmpty) return const [Nothing(icon: Icons.check_circle_outline, title: 'No hidden comments', text: 'Only the writer and your team see hidden comments.')];
    return [for (final x in l) boxed(context, [
      _who(x, _since(x['time'])),
      Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('${x['text']}', style: const TextStyle(fontSize: 14.5, height: 1.45))),
      Wrap(spacing: 8, runSpacing: 6, children: [
        FilledButton(onPressed: () => _comment(x, ''), child: const Text('Show')),
        OutlinedButton(onPressed: () => _comment(x, 'delete'), child: const Text('Delete')),
        OutlinedButton(onPressed: () => _person(whole(x['uid']), 7), child: const Text('Mute 7 days')),
        TextButton(onPressed: () => Native.open('${x['url']}'), child: const Text('Open the post')),
      ]),
    ])];
  }

  @override
  Widget build(BuildContext context) {
    int n(String k) => k == 'comments' ? maps(j?['hidden']).length : k == 'people' ? maps(j?['people']).length : 0;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Manage')),
      bottomNavigationBar: j == null || _at != 'replies' ? null : save('Save Changes', _save),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        Pills([for (final e in _tabs.entries) if (j!['admin'] == true || e.key == 'comments' || e.key == 'people') (n(e.key) > 0 ? '${e.value} (${n(e.key)})' : e.value, _at == e.key, () => setState(() => _at = e.key))]),
        ..._body(context),
      ])),
    );
  }
}

/// Above a chat of a page, for its team: who answers, the saved replies, mute and block.
class PageChatBar extends StatelessWidget {
  final Json t;
  final void Function(String text) put;
  final Future<void> Function() done;
  const PageChatBar(this.t, {super.key, required this.put, required this.done});

  Future<void> _assign(BuildContext context, List<Json> team) async {
    final v = await chooseOne(context, 'Who answers this chat?', [['0', 'Nobody assigned'], for (final x in team) ['${x['id']}', '${x['name']}']], '${whole(t['assigned'])}');
    if (v == null || !context.mounted) return;
    try { await tellPage('assign', whole(t['page']), {'cid': '${t['cid']}', 'user': v}); await done(); } catch (e) { if (context.mounted) Native.say(context, e); }
  }

  Future<void> _stop(BuildContext context) async {
    final now = '${t['blocked'] ?? ''}', admin = t['admin'] == true;
    final v = await chooseOne(context, 'Mute or block', [
      if (now == 'muted' || (now == 'blocked' && admin)) ['-1', now == 'blocked' ? 'Unblock' : 'Unmute'],
      if (now.isEmpty) ...const [['1', 'Mute 1 day'], ['7', 'Mute 7 days'], ['30', 'Mute 30 days']],
      if (admin && now != 'blocked') const ['0', 'Block'],
    ], '');
    if (v == null || !context.mounted) return;
    if (await carePerson(context, whole(t['page']), whole(t['user']), int.parse(v))) await done();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, team = maps(t['team']), who = team.where((x) => x['id'] == t['assigned']).firstOrNull, l = t['replies'] as List? ?? const [], now = '${t['blocked'] ?? ''}';
    Widget chip(IconData i, String s, VoidCallback f) => Padding(padding: const EdgeInsets.only(right: 8), child: ActionChip(avatar: Icon(i, size: 18, color: c.primary), label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis)), onPressed: f));
    return Material(color: c.surface, child: SizedBox(height: 52, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), children: [
      chip(Icons.support_agent, who == null ? 'Nobody assigned' : '${who['name']}', () => _assign(context, team)),
      if (l.isNotEmpty) chip(Icons.quickreply_outlined, 'Saved replies', () async { final v = await chooseOne(context, 'Saved replies', [for (final x in l) ['$x', '$x']], ''); if (v != null) put(v); }),
      if (now != 'blocked' || t['admin'] == true) chip(Icons.block, now == 'blocked' ? 'Blocked' : now == 'muted' ? 'Muted' : 'Mute or block', () => _stop(context)),
    ])));
  }
}

/// Offers the page to one of its Admins. The password goes to the website and is not kept.
class PageOwnerPage extends StatefulWidget {
  final int id;
  final String title;
  final List<Json> admins;
  const PageOwnerPage(this.id, this.title, this.admins, {super.key});
  @override
  State<PageOwnerPage> createState() => _PageOwnerPageState();
}

class _PageOwnerPageState extends State<PageOwnerPage> with Asks {
  @override
  void initState() {
    super.initState();
    ask('user', 'pick', 'New owner', req: true, opts: [for (final x in widget.admins) ['${x['id']}', '${x['name']}']]);
    ask('password', 'password', 'Your GoKonek password', req: true);
  }

  Future<void> _go() async {
    if (!check({'user': val('user').isEmpty ? 'Choose an Admin' : null, 'password': '${asks['password']!['v']}'.isEmpty ? 'Enter your password' : null})) return;
    final to = widget.admins.firstWhere((x) => '${x['id']}' == val('user'))['name'];
    if (!await sure(context, 'Offer ${widget.title} to $to?', 'Offer the page', text: 'When they accept, they become the owner and you stay as an Admin.') || !mounted) return;
    submit(() async {
      await tellPage('owner_offer', widget.id, {'user': val('user'), 'password': '${asks['password']!['v']}'});
      asks['password']!['v'] = '';
      if (!mounted) return;
      Native.say(context, 'Offer sent. You are the owner until they accept.');
      Navigator.of(context).pop(true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('New owner')),
        bottomNavigationBar: save('Offer the page', _go),
        body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          boxed(context, [
            Text(widget.title, style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('They become the owner when they accept, and you stay as an Admin. Only a verified member can be an owner.', style: TextStyle(height: 1.45)),
            const SizedBox(height: 16),
            q('user'),
            q('password'),
          ]),
        ]),
      );
}
