import 'dart:convert';

import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'form.dart';
import 'look.dart';
import 'site.dart';

/// What the website's own sign-in pages answered: signed in, a window it wants to open next, or what went wrong.
({bool ok, String next, Map<String, String> data, String error}) signAnswer(String raw) {
  dynamic j;
  try { j = jsonDecode(raw); } catch (_) {}
  if (j is! Map) return (ok: false, next: '', data: const {}, error: 'No connection. Please try again.');
  final cb = '${j['callback'] ?? ''}';
  final box = RegExp(r"""modal\(\s*["']#([\w-]+)["']\s*,?\s*(\{[\s\S]*\})?""").firstMatch(cb);
  final data = {for (final m in RegExp(r"""["']?(\w+)["']?\s*:\s*'((?:\\.|[^'\\])*)'""").allMatches(box?.group(2) ?? '')) m[1]!: m[2]!.replaceAll(r"\'", "'")};
  String plain(String s) => s.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&amp;', '&').replaceAll('&#039;', "'").replaceAll('&quot;', '"').trim();
  if (box != null) {
    final n = box.group(1)!;
    if (n == 'modal-message' || n == 'modal-error') return (ok: false, next: '', data: const {}, error: plain(data['message'] ?? 'This could not be done. Please try again.'));
    return (ok: false, next: n, data: data, error: '');
  }
  if (j['error'] == true || j['error'] is String) return (ok: false, next: '', data: const {}, error: plain('${j['message'] ?? j['error']}'));
  return (ok: cb.contains('window.location'), next: '', data: const {}, error: cb.contains('window.location') ? '' : 'This could not be done. Please try again.');
}

/// Sign in, sign up and a forgotten password, sent to the website's own addresses with the website's own rules.
/// The password goes only to gokonek.com and is not kept on the phone.
class SignPage extends StatefulWidget {
  /// Sends to one of the site's sign-in addresses, from the page of the site itself, so the member is signed in everywhere at once.
  final Future<String> Function(String path, Map<String, String> body) send;
  /// The questions of the sign-up page: {fields: [...], social: [...], web: true when it has to be the website}.
  final Future<Json> Function() ask;
  final void Function(String provider) social;
  final VoidCallback web, done;
  const SignPage({super.key, required this.send, required this.ask, required this.social, required this.web, required this.done});
  @override
  State<SignPage> createState() => _SignPageState();
}

class _SignPageState extends State<SignPage> {
  final _who = TextEditingController(), _pass = TextEditingController(), _code = TextEditingController(), _new = TextEditingController(), _again = TextEditingController();
  String _at = 'in', _bad = '', _good = ''; // in, up, two, forgot, code, reset
  Map<String, String> _data = {};
  List<Json> _fields = [];
  List<String> _social = [];
  bool _busy = false, _hide = true, _asked = false, _webUp = false;
  int _round = 0;

  @override
  void initState() { super.initState(); _questions(); }
  @override
  void dispose() { for (final t in [_who, _pass, _code, _new, _again]) { t.dispose(); } super.dispose(); }

  Future<void> _questions() async {
    try {
      final j = await widget.ask();
      if (!mounted) return;
      setState(() { _asked = true; _webUp = j['web'] == true; _social = [for (final x in (j['social'] as List? ?? [])) '$x']; _fields = [for (final x in (j['fields'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)]; });
    } catch (_) {/* asked again when Sign up is opened */}
  }

  void _go(String at) => setState(() { _at = at; _bad = ''; _good = ''; _code.clear(); if (at == 'up' && !_asked) _questions(); });

  Future<void> _send(String path, Map<String, String> body, {String good = ''}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _bad = ''; _good = ''; });
    try {
      final a = signAnswer(await widget.send(path, body));
      if (!mounted) return;
      if (a.ok) { widget.done(); return; } // stays busy until the site shows the member
      setState(() {
        _busy = false;
        _bad = a.error;
        switch (a.next) {
          case 'two-factor-authentication': _data = a.data; _at = 'two'; _code.clear();
          case 'forget-password-confirm': _data = a.data; _at = 'code'; _code.clear();
          case 'forget-password-reset': _data = a.data; _at = 'reset';
          case 'modal-success': _at = 'in'; _pass.clear(); _good = good;
          case '': break;
          default: _bad = 'Please continue on the website.'; widget.web();
        }
      });
    } catch (_) {
      if (mounted) setState(() { _busy = false; _bad = 'No connection. Please try again.'; });
    }
  }

  void _in() {
    if (_who.text.trim().isEmpty || _pass.text.isEmpty) return setState(() => _bad = 'Type your email or username, and your password.');
    _send('signin.php', {'username_email': _who.text.trim(), 'password': _pass.text, 'remember': 'on'});
  }

  void _up() {
    final body = <String, String>{'field1': ''};
    var ok = true;
    for (final f in _fields) {
      final v = f['v'];
      f['bad'] = f['req'] == true && (v == null || v == false || '$v'.trim().isEmpty || '$v' == 'none') ? 'This is needed' : null;
      if (f['bad'] != null) ok = false;
      if (f['type'] == 'yes') { if (v == true) body['${f['n']}'] = '${f['on'] ?? 'on'}'; } else { body['${f['n']}'] = '${v ?? ''}'; }
    }
    if (!ok) return setState(() { _round++; _bad = 'Please check the parts marked in red.'; });
    _send('signup.php', body);
  }

  Widget _box(TextEditingController t, String label, {bool secret = false, VoidCallback? go, TextInputType? keys, Iterable<String>? fill, bool next = false}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(
        controller: t,
        obscureText: secret && _hide,
        autocorrect: false,
        enableSuggestions: !secret,
        keyboardType: keys,
        autofillHints: fill,
        textInputAction: next ? TextInputAction.next : TextInputAction.done,
        onSubmitted: go == null ? null : (_) => go(),
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: secret ? IconButton(tooltip: _hide ? 'Show password' : 'Hide password', icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _hide = !_hide)) : null),
      ));

  Widget _main(String t, VoidCallback f) => FilledButton(onPressed: _busy ? null : f, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(t, style: const TextStyle(fontSize: 16)));

  static const _names = {'google': 'Google', 'facebook': 'Facebook', 'apple': 'Apple', 'twitter': 'X', 'linkedin': 'LinkedIn', 'vkontakte': 'VK', 'instagram': 'Instagram'};

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final (title, text) = switch (_at) {
      'up' => ('Create your account', 'It only takes a minute.'),
      'two' => ('One more step', 'Type the code from your ${_data['method'] ?? 'phone'}.'),
      'forgot' => ('Forgot your password?', 'Type the email of your account. We will send you a code.'),
      'code' => ('Check your email', 'Type the code we sent to ${_data['email'] ?? 'your email'}.'),
      'reset' => ('Make a new password', 'Use at least 6 letters and numbers.'),
      _ => ('Welcome to GoKonek', 'Sign in to see your friends, messages and shops.'),
    };
    final body = <Widget>[
      ...switch (_at) {
        'up' => [
            if (_webUp) FilledButton(onPressed: widget.web, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: const Text('Continue to sign up'))
            else if (_fields.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else ...[
              for (final f in _fields) Question(f, key: ValueKey('${f['n']}$_round')),
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('Read our ', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                InkWell(onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SitePage('/static/terms', title: 'Terms'))), child: Text('Terms', style: TextStyle(fontSize: 13, color: c.primary, fontWeight: FontWeight.w700))),
                Text(' and ', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                InkWell(onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SitePage('/static/privacy', title: 'Privacy Policy'))), child: Text('Privacy Policy', style: TextStyle(fontSize: 13, color: c.primary, fontWeight: FontWeight.w700))),
              ])),
              _main('Sign up', _up),
            ],
          ],
        'two' => [_box(_code, 'Code', keys: TextInputType.number, fill: const [AutofillHints.oneTimeCode]), _main('Continue', () => _send('two_factor_authentication.php', {'user_id': _data['user_id'] ?? '', 'remember': _data['remember'] ?? '1', 'two_factor_key': _code.text.trim()}))],
        'forgot' => [_box(_who, 'Email', keys: TextInputType.emailAddress, fill: const [AutofillHints.email]), _main('Send the code', () => _send('forget_password.php', {'email': _who.text.trim()}))],
        'code' => [_box(_code, 'Code', fill: const [AutofillHints.oneTimeCode]), _main('Continue', () => _send('forget_password_confirm.php', {'email': _data['email'] ?? _who.text.trim(), 'reset_key': _code.text.trim()}))],
        'reset' => [
            _box(_new, 'New password', secret: true, next: true, fill: const [AutofillHints.newPassword]), _box(_again, 'New password again', secret: true, fill: const [AutofillHints.newPassword]),
            _main('Save the new password', () => _send('forget_password_reset.php', {'email': _data['email'] ?? '', 'reset_key': _data['reset_key'] ?? '', 'password': _new.text, 'confirm': _again.text}, good: 'Your password was changed. You can sign in now.')),
          ],
        _ => [
            AutofillGroup(child: Column(children: [
              _box(_who, 'Email or username', keys: TextInputType.emailAddress, next: true, fill: const [AutofillHints.username, AutofillHints.email]),
              _box(_pass, 'Password', secret: true, go: _in, fill: const [AutofillHints.password]),
            ])),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _go('forgot'), child: const Text('Forgot password?'))),
            _main('Sign in', _in),
          ],
      },
      if (_at == 'in' || _at == 'up') ...[
        if (_social.any(_names.containsKey)) Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: [const Expanded(child: Divider()), Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: c.onSurfaceVariant))), const Expanded(child: Divider())])),
        for (final s in _social) if (_names.containsKey(s)) Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(onPressed: _busy ? null : () => widget.social(s), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)), child: Text('Continue with ${_names[s]}'))),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_at == 'in' ? 'New to GoKonek?' : 'Already have an account?', style: TextStyle(color: c.onSurfaceVariant)),
          TextButton(onPressed: _busy ? null : () => _go(_at == 'in' ? 'up' : 'in'), child: Text(_at == 'in' ? 'Create an account' : 'Sign in')),
        ]),
      ] else Center(child: TextButton(onPressed: _busy ? null : () => _go('in'), child: const Text('Back to sign in'))),
      Center(child: TextButton(onPressed: widget.web, child: Text('Use the website instead', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)))),
    ];
    return PopScope(
      canPop: _at == 'in',
      onPopInvokedWithResult: (did, _) { if (!did && !_busy) _go('in'); },
      child: Scaffold(
        backgroundColor: c.surface,
        body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 24, 24, 24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: Logo()),
          const SizedBox(height: 22),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.4, color: c.onSurfaceVariant)),
          const SizedBox(height: 20),
          if (_good.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_good, textAlign: TextAlign.center, style: TextStyle(color: Look.on(context, const Color(0xFF15803D)), fontWeight: FontWeight.w600))),
          if (_bad.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Semantics(liveRegion: true, child: Text(_bad, textAlign: TextAlign.center, style: TextStyle(color: c.error, fontWeight: FontWeight.w600)))),
          ...body,
        ]))))),
      ),
    );
  }

  bool back() { if (_at == 'in' || _busy) return false; _go('in'); return true; }
}

/// Back of the phone goes from "Forgot password" to "Sign in" first.
bool signBack(GlobalKey k) { final s = k.currentState; return s is _SignPageState && s.back(); }

/// Runs inside a page of gokonek.com. The same address, the same headers and the same key as the website's own form.
const signSend = r'''
const b = new URLSearchParams(body);
if (typeof secret === 'string') b.append('secret', secret);
const r = await fetch('/includes/ajax/core/' + path, {method: 'POST', credentials: 'same-origin', headers: {'X-Requested-With': 'XMLHttpRequest'}, body: b});
return await r.text();
''';

/// The questions of the website's sign-up page. A question the app cannot draw (a captcha, an own field of another kind) sends it to the website.
const signAsk = r'''
const d = new DOMParser().parseFromString(await (await fetch('/signup', {credentials: 'same-origin'})).text(), 'text/html');
const social = [...new Set([...d.querySelectorAll('a[href*="/connect/"]')].map(a => a.getAttribute('href').split('/connect/')[1].replace(/[^a-z].*$/, '')))];
const f = d.querySelector('form[data-url="core/signup.php"]');
if (!f) return JSON.stringify({web: true, social});
let web = !!f.querySelector('.g-recaptcha,.cf-turnstile,.h-captcha,textarea,input[type="file"],input[type="radio"]');
const fields = [];
for (const i of f.querySelectorAll('input,select')) {
  const n = i.getAttribute('name') || '', t = i.tagName === 'SELECT' ? 'select' : (i.getAttribute('type') || 'text').toLowerCase();
  if (!n || n === 'field1' || t === 'submit' || t === 'button') continue;
  const l = i.id ? f.querySelector('label[for="' + i.id + '"]') : null;
  const label = (i.getAttribute('placeholder') || (l && l.textContent) || ({gender: 'Gender', birth_month: 'Birth month', birth_day: 'Birth day', birth_year: 'Birth year'})[n] || n).replace(/\s+/g, ' ').trim();
  const q = {n, label, req: i.hasAttribute('required'), v: i.getAttribute('value') || ''};
  if (t === 'hidden') { q.type = 'hidden'; q.req = false; }
  else if (t === 'select') { q.type = 'pick'; q.opts = [...i.options].filter(o => !o.disabled).map(o => [o.value, o.textContent.trim()]); const o = [...i.options].find(o => o.hasAttribute('selected')); q.v = o ? o.value : (q.opts[0] || [''])[0]; }
  else if (t === 'checkbox') { q.type = 'yes'; q.v = i.hasAttribute('checked'); q.on = i.getAttribute('value') || 'on'; if (n === 'privacy_agree') q.req = true; }
  else if (['text', 'email', 'password', 'tel', 'number', 'date'].includes(t)) q.type = t;
  else web = true;
  if (n.endsWith('[]')) web = true;
  if (q.type) fields.push(q);
}
return JSON.stringify({web, social, fields});
''';
