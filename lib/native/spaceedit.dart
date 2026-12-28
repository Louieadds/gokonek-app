import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'ask.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'widgets.dart';

/// The last part of the address the website answers with: the name of the group or page.
String _nameIn(Json r, String other) { final p = Uri.tryParse('${r['go'] ?? ''}')?.pathSegments ?? const <String>[]; return p.length > 1 ? p.last : other; }
final _address = RegExp(r'^[A-Za-z0-9._]{3,64}$');
/// People often leave out the https://.
String _link(String s) => s.isEmpty || s.contains('://') ? s : 'https://$s';

/// A new group or page: a name and a category are enough, and for a group who can join. Answers the address of what was made.
class SpaceNewPage extends StatefulWidget {
  final String kind; // group or page
  final int category;
  const SpaceNewPage(this.kind, {super.key, this.category = 0});
  @override
  State<SpaceNewPage> createState() => _SpaceNewPageState();
}

class _SpaceNewPageState extends State<SpaceNewPage> with Asks, Loads {
  static const _privacy = [
    ('public', Icons.public, 'Public', 'Anyone can see the posts and join right away.'),
    ('closed', Icons.lock_outline, 'Closed', 'Anyone can find it. People ask to join, and only members see the posts.'),
    ('secret', Icons.visibility_off_outlined, 'Secret', 'Only members and invited people can find it.'),
  ];
  late final bool _group = widget.kind == 'group';
  late final String _word = _group ? 'group' : 'page', _make = _group ? 'Create Group' : 'Create Page';
  String _who = 'public';
  bool _own = false, _more = false; // writes the address, sees country and language

  @override
  Future<Json> read() => _ready(const {});
  Future<Json> _ready(Map<String, String> q) => _group ? GkApi.get('group_new', q) : GkApi.get('page_tools', {'t': 'new', ...q});

  @override
  void got() {
    if (asks.isNotEmpty) return;
    ask('title', 'text', _group ? 'Group name' : 'Page name', max: 100, req: true, more: {'live': true});
    ask('username', 'plain', 'Web address', max: 64, help: 'Letters, numbers and periods only, with no spaces.');
    ask('category', 'pick', 'Category', v: widget.category > 0 ? '${widget.category}' : '', opts: pairs(j!['categories']), req: true);
    ask('description', 'long', 'What is this $_word about?', max: 5000);
    ask('country', 'pick', 'Country', v: '${j!['country']}', opts: pairs(j!['countries']));
    ask('language', 'pick', 'Language', v: '${j!['language']}', opts: pairs(j!['languages']));
    ask('create_post', 'yes', 'Tell everyone with a post', v: true);
  }

  static String _short(String s) => s.toLowerCase().replaceAll('ñ', 'n').replaceAll(RegExp(r'[^a-z0-9]'), '');

  void _go() {
    final title = val('title');
    if (!check({
      'title': title.length < 3 ? 'The $_word name needs at least 3 letters.' : null,
      'category': val('category').isEmpty ? 'Choose a category.' : null,
      if (_own) 'username': _address.hasMatch(val('username')) ? null : 'The web address needs at least 3 letters or numbers, with no spaces.',
    })) return;
    submit(() async {
      var name = val('username');
      if (!_own) name = '${(await _ready({'name': title}))['address'] ?? ''}'; // one that is still free
      final r = await GkApi.post('/includes/ajax/modules/create.php?type=$_word&do=create', {
        'title': title, 'username': name, if (_group) ...{'privacy': _who, 'create_post': _who == 'secret' ? '' : val('create_post')},
        for (final n in const ['category', 'description', 'country', 'language']) n: val(n),
      });
      if (!mounted) return;
      Native.say(context, 'Your $_word is ready. Invite your friends.');
      Navigator.of(context).pop(_nameIn(r, name));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, small = TextStyle(fontSize: 13, color: c.onSurfaceVariant), s = _short(j == null ? '' : val('title'));
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(_make)),
      bottomNavigationBar: j == null ? null : save(_make, _go),
      body: j == null ? wait() : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
        boxed(context, [
          q('title'),
          if (_own) q('username') else if (s.isNotEmpty) Row(children: [Expanded(child: Text('gokonek.com/${_word}s/${s.length > 40 ? s.substring(0, 40) : s}', maxLines: 2, overflow: TextOverflow.ellipsis, style: small)), TextButton(onPressed: () => setState(() { asks['username']!['v'] = s.length > 40 ? s.substring(0, 40) : s; _own = true; }), child: const Text('Change'))]),
          if (!_own && s.isNotEmpty) const SizedBox(height: 6),
          q('category'),
          q('description'),
          Text('Your $_word gets a picture and a cover that fit its category. You can change them later.', style: small),
        ]),
        if (_group) boxed(context, [
          const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 2), child: Text('Who can see and join', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          for (final (k, icon, t, text) in _privacy)
            ListTile(leading: Icon(icon), title: Text(t), subtitle: Text(text), selected: _who == k, trailing: Icon(_who == k ? Icons.radio_button_checked : Icons.radio_button_off, color: _who == k ? c.primary : null), onTap: () => setState(() => _who = k)),
          if (_who != 'secret') Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 0), child: q('create_post')),
        ], pad: const EdgeInsets.symmetric(vertical: 6)),
        boxed(context, [
          if (!_more) ListTile(title: const Text('Country and language'), subtitle: Text([for (final n in const ['country', 'language']) for (final o in pairs(asks[n]!['opts'])) if ('${o[0]}' == val(n)) '${o[1]}'].join(' · ')), trailing: const Icon(Icons.expand_more), onTap: () => setState(() => _more = true))
          else Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: Column(children: [q('country'), q('language')])),
        ], pad: const EdgeInsets.symmetric(vertical: 4)),
      ]),
    );
  }
}

/// Settings of a page: pictures, name, about, its button, social links, delete. Only what changed is sent.
/// Answers the new address of the page when it changed, or '' when the page was deleted.
class PageEditPage extends StatefulWidget {
  final String name;
  const PageEditPage(this.name, {super.key});
  @override
  State<PageEditPage> createState() => _PageEditPageState();
}

class _PageEditPageState extends State<PageEditPage> with Asks, Loads {
  static const _colors = {'primary': ('Blue', Color(0xFF1D4ED8)), 'success': ('Green', Color(0xFF15803D)), 'danger': ('Red', Color(0xFFB91C1C)), 'warning': ('Yellow', Color(0xFFCA8A04)), 'info': ('Light blue', Color(0xFF0E7490)), 'light': ('White', Color(0xFFE5E7EB))};
  static const _social = {'facebook': 'Facebook', 'instagram': 'Instagram', 'youtube': 'YouTube', 'twitter': 'X (Twitter)', 'linkedin': 'LinkedIn', 'vkontakte': 'VK'};
  static const _parts = {'settings': ['title', 'username', 'category', 'tips'], 'info': ['description', 'company', 'website', 'country', 'language'], 'action': ['action_text', 'action_url', 'action_color'], 'social': ['facebook', 'instagram', 'youtube', 'twitter', 'linkedin', 'vkontakte']};
  late String _name = widget.name;
  final _was = <String, String>{};

  bool _changed(String part) => _parts[part]!.any((n) => val(n) != _was[n]);
  bool get _dirty => asks.isNotEmpty && _parts.keys.any(_changed);
  void _keep(String part) { for (final n in _parts[part]!) { _was[n] = val(n); } }

  @override
  Future<Json> read() => GkApi.get('page_tools', {'t': 'edit', 'u': _name});

  @override
  void got() {
    if (asks.isNotEmpty) return;
    String v(String n) => '${j![n] ?? ''}';
    ask('title', 'text', 'Page name', v: v('title'), max: 100);
    ask('username', 'plain', 'Web address', v: v('username'), max: 64, help: 'gokonek.com/pages/${v('username')}. Old links stop working when you change it.');
    ask('category', 'pick', 'Category', v: v('category'), opts: pairs(j!['categories']));
    ask('tips', 'yes', 'People can send tips', v: j!['tips'] == true);
    ask('description', 'long', 'About', v: v('description'), max: 10000);
    ask('company', 'text', 'Company', v: v('company'), max: 200);
    ask('website', 'url', 'Website', v: v('website'), max: 250);
    ask('country', 'pick', 'Country', v: v('country'), opts: pairs(j!['countries']));
    ask('language', 'pick', 'Language', v: v('language'), opts: pairs(j!['languages']));
    ask('action_text', 'text', 'Text on the button', v: v('action_text'), max: 30, hint: 'Order now');
    ask('action_url', 'url', 'Link it opens', v: v('action_url'), max: 250);
    ask('action_color', 'hidden', '', v: _colors.containsKey(v('action_color')) ? v('action_color') : 'primary');
    for (final e in _social.entries) { ask(e.key, 'url', e.value, v: v(e.key), max: 250); }
    _parts.keys.forEach(_keep);
  }

  /// Changes one picture; what is typed and not saved yet stays.
  Future<void> _picture(bool cover, bool remove) async {
    final id = whole(j!['id']), handle = cover ? 'cover-page' : 'picture-page';
    XFile? x;
    if (remove) {
      if (!await sure(context, cover ? 'Remove the cover photo?' : 'Remove the page picture?', 'Remove', text: 'A picture that fits the category will be used.')) return;
    } else {
      x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
      if (x == null) return;
    }
    if (!mounted) return;
    submit(() async {
      x == null ? await GkApi.post('/includes/ajax/users/image_delete.php', {'handle': handle, 'id': '$id'}) : await GkApi.upload(x.path, x.name, handle: handle, more: {'id': '$id'});
      final g = await read();
      for (final k in const ['avatar', 'cover', 'own_avatar', 'own_cover']) { if (g['ok'] == true) j![k] = g[k]; }
      if (mounted) Native.say(context, x == null ? 'Removed' : 'Changed');
    });
  }

  void _go() {
    for (final n in ['website', 'action_url', ..._social.keys]) { final v = _link(val(n)); if (v != val(n)) { asks[n]!['v'] = v; round++; } }
    final text = val('action_text').isNotEmpty, link = val('action_url').isNotEmpty;
    if (!check({
      'title': val('title').length < 3 ? 'The page name needs at least 3 letters.' : null,
      'username': _address.hasMatch(val('username')) ? null : 'The web address needs at least 3 letters or numbers, with no spaces.',
      'action_text': link && !text ? 'Write the text of the button, or remove its link.' : null,
      'action_url': text && !link ? 'Write the link the button opens, or remove its text.' : null,
    })) return;
    submit(() async {
      final id = whole(j!['id']);
      Future<Json> send(String part, Map<String, String> body) async { final r = await GkApi.post('/includes/ajax/modules/create.php?type=page&do=edit&edit=$part&id=$id', body); _keep(part); return r; }
      if (_changed('info')) {
        final now = await read(); // phone and address belong to Business Details; sent back as they are now
        if (now['ok'] != true) throw GkError('${now['error'] ?? 'No connection. Please try again.'}');
        await send('info', {for (final n in _parts['info']!) n: val(n), 'phone': '${now['phone'] ?? ''}', 'location': '${now['location'] ?? ''}'});
      }
      if (_changed('action')) await send('action', {for (final n in _parts['action']!) n: val(n)});
      if (_changed('social')) await send('social', {for (final n in _parts['social']!) n: val(n)});
      if (_changed('settings')) _name = _nameIn(await send('settings', {for (final n in const ['title', 'username', 'category']) n: val(n), if (val('tips') == '1') 'page_tips_enabled': 'on'}), val('username'));
      if (!mounted) return;
      Native.say(context, 'Saved. Your page is updated.');
      Navigator.of(context).pop(_name);
    });
  }

  Future<void> _delete() async {
    if (!await sure(context, 'Delete ${j!['title']}?', 'Delete page', text: 'The page, its likes, its team and its events will be deleted for everyone. This cannot be undone.') || !mounted) return;
    submit(() async {
      await GkApi.post('/includes/ajax/modules/delete.php', {'handle': 'page', 'id': '${j!['id']}'});
      if (Native.as.value['id'] == j!['id']) Native.as.value = {};
      if (!mounted) return;
      Native.say(context, 'The page was deleted');
      Navigator.of(context).pop('');
    });
  }

  Widget _photo(String title, Widget pic, bool cover, bool own) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          pic,
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Wrap(spacing: 4, children: [
              TextButton(onPressed: sending ? null : () => _picture(cover, false), child: const Text('Change')),
              if (own) TextButton(onPressed: sending ? null : () => _picture(cover, true), child: const Text('Remove')),
            ]),
          ])),
        ]),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (done, _) async {
          if (done || sending) return;
          if (_dirty && !await sure(context, 'Leave without saving?', 'Leave', text: 'Your changes will be lost.')) return;
          if (context.mounted) Navigator.pop(context, _name == widget.name ? null : _name);
        },
        child: Scaffold(
          backgroundColor: pageGrey(context),
          appBar: AppBar(title: const Text('Page settings')),
          bottomNavigationBar: j == null ? null : save('Save Changes', _go),
          body: j == null ? wait() : _form(context),
        ),
      );

  Widget _form(BuildContext context) {
    final c = Theme.of(context).colorScheme, small = TextStyle(fontSize: 13, color: c.onSurfaceVariant), color = val('action_color');
    Widget link(IconData i, String t, String sub, String path) => ListTile(leading: Icon(i, color: c.primary), title: Text(t), subtitle: Text(sub), trailing: const Icon(Icons.chevron_right), onTap: sending ? null : () => Native.open('/pages/$_name/settings/$path'));
    return ListView(padding: const EdgeInsets.only(bottom: 20), children: [
      boxed(context, [
        boxTitle('Pictures'),
        _photo('Page picture', Avatar('${j!['avatar']}', 32), false, j!['own_avatar'] == true),
        _photo('Cover photo', ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 96, height: 54, child: '${j!['cover']}'.isEmpty ? const DecoratedBox(decoration: BoxDecoration(gradient: Look.fade)) : Pic('${j!['cover']}', height: 54))), true, j!['own_cover'] == true),
      ]),
      boxed(context, [
        boxTitle('About the page'),
        for (final n in const ['title', 'description', 'category', 'company', 'website', 'username', 'country', 'language']) q(n),
        if (j!['can_tips'] == true) q('tips'),
        Text('Phone, address and opening hours are in Business Details.', style: small),
      ]),
      boxed(context, [
        boxTitle('Button on the page'),
        Text('For example Order now, Book or Sign up. Leave both blank for no button.', style: small),
        const SizedBox(height: 12),
        q('action_text'),
        q('action_url'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final e in _colors.entries) ChoiceChip(avatar: CircleAvatar(backgroundColor: e.value.$2), showCheckmark: false, label: Text(e.value.$1), selected: color == e.key, onSelected: (_) => setState(() => asks['action_color']!['v'] = e.key)),
        ]),
      ]),
      boxed(context, [boxTitle('Social links'), for (final n in _social.keys) if (n != 'vkontakte' || _was[n]!.isNotEmpty) q(n)]),
      if (j!['can_verify'] == true || j!['can_earn'] == true) boxed(context, [
        if (j!['can_verify'] == true) link(Icons.verified_outlined, 'Verification', 'Get the blue check for your page', 'verification'),
        if (j!['can_earn'] == true) link(Icons.payments_outlined, 'Plans and coupons', 'Members pay to see the posts.', 'monetization'),
      ], pad: const EdgeInsets.symmetric(vertical: 4)),
      if (j!['owner'] == true) Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 0), child: OutlinedButton.icon(onPressed: sending ? null : _delete, style: OutlinedButton.styleFrom(foregroundColor: c.error), icon: const Icon(Icons.delete_outline), label: const Text('Delete page'))),
    ]);
  }
}

/// The blue check of a page: how the request stands, or the form to send one. The GoKonek team decides.
class PageVerifyPage extends StatefulWidget {
  final String name;
  const PageVerifyPage(this.name, {super.key});
  @override
  State<PageVerifyPage> createState() => _PageVerifyPageState();
}

class _PageVerifyPageState extends State<PageVerifyPage> with Asks, Loads {
  @override
  Future<Json> read() => GkApi.get('page_tools', {'t': 'verify', 'u': widget.name});

  @override
  void got() {
    if (asks.isNotEmpty) return;
    ask('photo', 'upload', 'Business registration', more: const {'handle': 'x-image'});
    ask('passport', 'upload', 'Tax registration', more: const {'handle': 'x-image'});
    ask('business_website', 'url', 'Website or social media link', v: '${j!['website'] ?? ''}', max: 250);
    ask('business_address', 'text', 'Business address', v: '${j!['address'] ?? ''}', max: 250);
    ask('message', 'long', 'Why should this page be verified?', max: 2000, req: true, hint: 'We are the official page of...');
  }

  void _go() {
    final web = _link(val('business_website')), docs = j!['docs'] == true;
    if (!check({
      if (docs) 'photo': val('photo').isEmpty ? 'Add a photo of your business registration.' : null,
      if (docs) 'passport': val('passport').isEmpty ? 'Add a photo of your tax registration.' : null,
      'message': val('message').isEmpty ? 'Tell us why this page should be verified.' : null,
    })) return;
    submit(() async {
      await GkApi.post('/includes/ajax/users/verify.php?node=page&node_id=${j!['id']}', {for (final n in const ['photo', 'passport', 'business_address', 'message']) n: val(n), 'business_website': web});
      if (!mounted) return;
      setState(() => j!['state'] = 'pending');
      Native.say(context, 'Sent. The GoKonek team will check your page.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = '${j?['state'] ?? ''}', form = state == 'request' || state == 'declined', small = TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Page verification')),
      bottomNavigationBar: form ? save('Send', _go) : null,
      body: j == null
          ? wait()
          : !form
              ? Nothing(icon: state == 'verified' ? Icons.verified : Icons.hourglass_top, title: state == 'verified' ? 'This page is verified' : 'Waiting for approval', text: state == 'verified' ? 'People see the blue check beside its name.' : 'The GoKonek team is checking your request. We will tell you when it is done.')
              : ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                  if (state == 'declined') const Padding(padding: EdgeInsets.fromLTRB(10, 10, 10, 0), child: SayLine(Icons.info_outline, 'Your last request was not approved. You can send a new one.', Color(0xFFDC2626))),
                  boxed(context, [
                    boxTitle('${j!['title']}'),
                    Text('The blue check tells people that this is the real page of your business.', style: small),
                  ]),
                  if (j!['docs'] == true) boxed(context, [
                    boxTitle('Papers of the business'),
                    q('photo'),
                    Text('A clear photo of your DTI, SEC or CDA certificate.', style: small),
                    const SizedBox(height: 14),
                    q('passport'),
                    Text('A clear photo of your BIR certificate (Form 2303).', style: small),
                  ]),
                  boxed(context, [q('message'), q('business_website'), q('business_address')]),
                ]),
    );
  }
}
