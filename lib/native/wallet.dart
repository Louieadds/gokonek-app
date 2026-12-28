import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import 'ads.dart' show adMoney;
import 'api.dart';
import 'ask.dart';
import 'extras.dart';
import 'look.dart';
import 'widgets.dart';
import 'files.dart';

Future<Json> _wallet([Map<String, String> q = const {}]) async {
  final j = await GkApi.get('wallet', q);
  if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}');
  return j;
}

/// The amount someone typed: "1,250.50" is 1250.5; 0 when it is not an amount.
double readAmount(String s) {
  final t = s.replaceAll(RegExp(r'[,\s₱]'), '');
  if (!RegExp(r'^\d{1,9}(\.\d{0,2})?$').hasMatch(t)) return 0;
  return double.parse(t.endsWith('.') ? '${t}0' : t);
}

Widget _box(BuildContext c, List<Widget> l) => Container(width: double.infinity, margin: const EdgeInsets.fromLTRB(10, 10, 10, 0), padding: const EdgeInsets.all(16), decoration: Look.card(c), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l)));
Widget _title(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));

class _Balance extends StatelessWidget {
  final Json w;
  final String name;
  const _Balance(this.w, {this.name = 'Your wallet'});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(colors: [Color(0xFF0B3A5B), Color(0xFF1F6FA8)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
          const SizedBox(height: 4),
          Text(adMoney('${w['symbol']}', w['balance'] as num), maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// The amount, big, with a few common ones to tap.
class AmountBox extends StatelessWidget {
  final TextEditingController t;
  final String symbol;
  final String? bad;
  final List<int> quick;
  final VoidCallback changed;
  const AmountBox({super.key, required this.t, required this.symbol, required this.quick, required this.changed, this.bad});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: t,
          onChanged: (_) => changed(),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          decoration: InputDecoration(prefixText: '$symbol ', labelText: 'Amount', hintText: '0.00', errorText: bad, errorMaxLines: 3, border: const OutlineInputBorder()),
        ),
        if (quick.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final n in quick) ActionChip(label: Text(adMoney(symbol, n).replaceAll('.00', '')), onPressed: () { t.text = '$n'; changed(); }),
        ])),
      ]);
}

abstract class _WalletState<T extends StatefulWidget> extends State<T> {
  Json? w;
  Object? bad;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() => bad = null);
    try { final j = await _wallet(); if (mounted) setState(() => w = j); } catch (e) { if (mounted) setState(() => bad = e); }
  }
  Widget waiting() => Center(child: bad == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(bad is GkError ? (bad as GkError).message : 'No connection. Please try again.', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: load, child: const Text('Try again')),
      ])));
}

/// Send Money: who, how much, one clear question, sent.
class SendMoneyPage extends StatefulWidget {
  const SendMoneyPage({super.key});
  @override
  State<SendMoneyPage> createState() => _SendMoneyPageState();
}

class _SendMoneyPageState extends _WalletState<SendMoneyPage> {
  final _t = TextEditingController();
  Json? _to;
  bool _busy = false;
  @override
  void dispose() { _t.dispose(); super.dispose(); }

  String? get _wrong {
    final a = readAmount(_t.text), s = '${w!['symbol']}', max = (w!['max'] as num).toDouble();
    if (_t.text.trim().isEmpty) return null;
    if (a <= 0) return 'Enter an amount, for example 250 or 250.50';
    if (max > 0 && a > max) return 'The most you can send at one time is ${adMoney(s, max)}';
    if (a > (w!['balance'] as num)) return 'You only have ${adMoney(s, w!['balance'] as num)} in your wallet';
    return null;
  }

  Future<void> _pick() async {
    final p = await Navigator.of(context).push<Json>(MaterialPageRoute(builder: (_) => const PickMember()));
    if (p != null && mounted) setState(() => _to = p);
  }

  Future<void> _send() async {
    final a = readAmount(_t.text), sum = adMoney('${w!['symbol']}', a), to = _to!;
    FocusScope.of(context).unfocus();
    if (!await sure(context, 'Send $sum to ${to['name']}?', 'Send', text: '@${to['user']}\n\nThe money leaves your wallet right away and cannot be taken back.') || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await GkApi.post('/includes/ajax/payments/wallet.php?do=wallet_transfer', {'amount': a.toStringAsFixed(2), 'send_to_id': '${to['id']}', 'send_to': '${to['user']}'});
      if (!mounted) return;
      Native.money.value++;
      Native.say(context, '$sum sent to ${to['name']}');
      Navigator.of(context).pop(true);
      return;
    } on GkError catch (e) {
      if (mounted) Native.say(context, e.message.replaceAll('Recharge Now', '').trim());
    } catch (_) {
      // no answer came back: it may have been sent, so never invite a second try blindly
      if (mounted) {
        Native.money.value++;
        await showDialog<void>(context: context, builder: (d) => AlertDialog(title: const Text('No answer from GoKonek'), content: const Text('The money may already be sent. Check your wallet history before you try again.'), actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));
        await load();
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Send Money')),
      body: w == null ? waiting() : w!['send'] != true ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('Sending money is turned off right now.', textAlign: TextAlign.center))) : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        _Balance(w!),
        _box(context, [
          _title('Send to'),
          if (_to == null) OutlinedButton.icon(onPressed: _pick, icon: const Icon(Icons.person_search_outlined), label: const Text('Choose a member'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)))
          else ListTile(contentPadding: EdgeInsets.zero, leading: Avatar('${_to!['pic']}', 22), title: Text('${_to!['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('@${_to!['user']}', maxLines: 1, overflow: TextOverflow.ellipsis), trailing: TextButton(onPressed: _pick, child: const Text('Change'))),
        ]),
        _box(context, [
          _title('How much'),
          AmountBox(t: _t, symbol: '${w!['symbol']}', bad: _wrong, quick: [for (final n in const [50, 100, 500, 1000]) if (n <= (w!['balance'] as num)) n], changed: () => setState(() {})),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 0), child: FilledButton(
          onPressed: _busy || _to == null || readAmount(_t.text) <= 0 || _wrong != null ? null : _send,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Send'),
        )),
        Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 0), child: Text('Only send money to people you know. GoKonek never asks you to send money to get a prize, a job or a refund.', style: TextStyle(fontSize: 13, height: 1.4, color: c.onSurfaceVariant))),
      ]),
    );
  }
}

/// Withdraw money: from the wallet, from donations or from earnings. The team sends it by hand, so the history says how each request stands.
class WithdrawPage extends StatefulWidget {
  final String type; // wallet, funding, monetization
  const WithdrawPage(this.type, {super.key});
  @override
  State<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends State<WithdrawPage> with Asks, Loads {
  final _t = TextEditingController();
  String _way = '';
  static const _states = {'pending': ('Pending', Color(0xFFB45309)), 'paid': ('Paid', Color(0xFF15803D)), 'declined': ('Declined', Color(0xFFB91C1C))};
  @override
  Future<Json> read() => GkApi.get('wallet', {'t': 'withdraw', 'type': widget.type});
  @override
  void got() {
    final ways = pairs(j!['ways']);
    if (!ways.any((w) => '${w[0]}' == _way)) _way = ways.isEmpty ? '' : '${ways.first[0]}';
    ask('gcash_number', 'tel', 'GCash number', req: true, max: 20, hint: '0917 123 4567');
    ask('gcash_name', 'text', 'GCash account name', req: true, max: 80, help: 'Use the full name on the GCash account. The money goes to this number, so check it carefully.');
    ask('method_value', 'text', 'Send to', req: true, max: 200);
  }
  @override
  void dispose() { _t.dispose(); super.dispose(); }

  num get _have => j!['balance'] as num;
  bool get _gcash => _way == 'custom' && j!['gcash'] == true;
  String _m(num n) => adMoney('${j!['symbol']}', n);
  String? get _wrong {
    final a = readAmount(_t.text);
    if (_t.text.trim().isEmpty) return null;
    if (a <= 0) return 'Enter an amount, for example 250 or 250.50';
    if (a < (j!['min'] as num)) return 'The least you can withdraw is ${_m(j!['min'] as num)}';
    return a > _have ? 'You only have ${_m(_have)}' : null;
  }

  void _go() {
    final a = readAmount(_t.text), mail = _way == 'paypal' || _way == 'skrill';
    if (!check(_gcash ? {
      'gcash_number': RegExp(r'^(0063|63|0)?9\d{9}$').hasMatch(val('gcash_number').replaceAll(RegExp(r'\D'), '')) ? null : 'Enter a valid GCash number, for example 0917 123 4567',
      'gcash_name': val('gcash_name').length < 4 ? 'Enter the full name on the GCash account' : null,
    } : {'method_value': mail && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(val('method_value')) ? 'Enter a valid email address' : val('method_value').isEmpty ? 'Enter where to send the money' : null})) return;
    submit(() async {
      final to = _gcash ? '${val('gcash_number')}\n${val('gcash_name')}' : val('method_value');
      if (!await sure(context, 'Withdraw ${_m(a)}?', 'Withdraw', text: '${pairs(j!['ways']).firstWhere((w) => '${w[0]}' == _way)[1]}\n$to\n\nThe amount is taken from your balance now. An admin checks the request and sends the money.')) return;
      try {
        final r = await GkApi.post('/includes/ajax/users/withdraw.php?type=${widget.type}', {'amount': a.toStringAsFixed(2), 'method': _way, if (_gcash) ...{'gcash_number': val('gcash_number'), 'gcash_name': val('gcash_name')} else 'method_value': val('method_value')});
        if (!mounted) return;
        _t.clear();
        Native.say(context, '${r['message'] ?? 'Your withdrawal request has been sent'}');
      } on GkError {
        rethrow;
      } catch (_) {
        // no answer came back: it may have been sent, so never invite a second try blindly
        if (mounted) await showDialog<void>(context: context, builder: (d) => AlertDialog(title: const Text('No answer from GoKonek'), content: const Text('Your request may already be sent. Check the history below before you try again.'), actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));
      }
      Native.money.value++;
      if (mounted) await load();
    });
  }

  Widget _row(BuildContext context, Json x) {
    final c = Theme.of(context).colorScheme;
    final (name, color) = _states['${x['state']}'] ?? _states['pending']!;
    final proof = '${AppConfig.site}/includes/ajax/users/withdraw-proof.php?type=${widget.type}&id=${x['id']}', small = TextStyle(fontSize: 13, height: 1.45, color: c.onSurfaceVariant);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(_m(x['amount'] as num), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))), Badge2(name, color)]),
      Text('${x['way']} · ${x['to']}', style: small),
      Text('${x['no']} · ${ago(x['ago'])}', style: small),
      if ('${x['ref']}'.isNotEmpty) SelectableText('Ref. No. ${x['ref']}', style: small.copyWith(fontWeight: FontWeight.w700)),
      if (x['state'] == 'declined') Text('${'${x['note']}'.isEmpty ? '' : '${x['note']}. '}The money is back in your balance.', style: small),
      if (x['state'] == 'paid') Row(children: [
        if (x['receipt'] == true) TextButton.icon(onPressed: () => openFile(context, proof), icon: const Icon(Icons.image_outlined, size: 18), label: const Text('Receipt')),
        TextButton.icon(onPressed: () => openFile(context, '${AppConfig.site}/gkapp/files.php?do=voucher&type=${widget.type}&id=${x['id']}'), icon: const Icon(Icons.receipt_long_outlined, size: 18), label: const Text('Voucher')),
      ]),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final l = maps(j?['history']), hold = '${j?['hold'] ?? ''}', can = j != null && j!['on'] == true && hold.isEmpty;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: Text(const {'funding': 'Withdraw donations', 'monetization': 'Withdraw earnings'}[widget.type] ?? 'Withdraw')),
      bottomNavigationBar: !can ? null : save('Withdraw', readAmount(_t.text) <= 0 || _wrong != null || _way.isEmpty ? null : _go),
      body: j == null ? wait() : RefreshIndicator(onRefresh: load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 30), children: [
        _Balance(j!, name: const {'funding': 'Donations you received', 'monetization': 'Your earnings'}[widget.type] ?? 'Your wallet'),
        if (hold.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 0), child: SayLine(Icons.pause_circle_outline, hold, const Color(0xFFB91C1C))),
        if (j!['on'] != true) boxed(context, const [Text('Withdrawals are not open for your account right now.')]),
        if (can) ...[
          boxed(context, [
            boxTitle('How much'),
            AmountBox(t: _t, symbol: '${j!['symbol']}', bad: _wrong, quick: [for (final n in const [100, 500, 1000, 5000]) if (n <= _have && n >= (j!['min'] as num)) n], changed: () => setState(() {})),
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('The least you can withdraw is ${_m(j!['min'] as num)}.', style: const TextStyle(fontSize: 13))),
          ]),
          boxed(context, [
            boxTitle('Send it to'),
            Wrap(spacing: 8, children: [for (final w in pairs(j!['ways'])) ChoiceChip(label: Text('${w[1]}'), selected: _way == '${w[0]}', onSelected: (_) => setState(() => _way = '${w[0]}'))]),
            const SizedBox(height: 14),
            if (_gcash) ...[q('gcash_number'), q('gcash_name')] else q('method_value'),
          ]),
        ],
        boxed(context, [
          boxTitle('Withdrawal history'),
          if (l.isEmpty) const Text('Nothing here yet.'),
          for (final (i, x) in l.indexed) ...[if (i > 0) const Divider(height: 1), _row(context, x)],
        ]),
      ])),
    );
  }
}

/// One member: friends first, then anyone the website's own box would find.
class PickMember extends StatefulWidget {
  const PickMember({super.key});
  @override
  State<PickMember> createState() => _PickMemberState();
}

class _PickMemberState extends State<PickMember> {
  List<Json> _l = [];
  bool _busy = true, _failed = false;
  String _q = '';
  int _run = 0;
  Timer? _wait;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _wait?.cancel(); super.dispose(); }

  Future<void> _load() async {
    final run = ++_run;
    setState(() { _busy = true; _failed = false; });
    try {
      final j = _q.length < 2 ? await GkApi.read('/content/plugins/gk-chat-plus/ajax.php', {'do': 'friends', 'q': ''}) : await _wallet({'t': 'find', 'q': _q});
      if (!mounted || run != _run) return;
      _l = [for (final x in (j['list'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
    } catch (_) {
      if (!mounted || run != _run) return;
      _failed = true;
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choose a member')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 8), child: TextField(autofocus: true, decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search a name or username', border: OutlineInputBorder()), onChanged: (v) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 400), () { _q = v.trim(); _load(); }); })),
          Expanded(child: _busy && _l.isEmpty ? const Center(child: CircularProgressIndicator())
              : _failed ? Center(child: TextButton(onPressed: _load, child: const Text('Tap to try again')))
              : _l.isEmpty ? Center(child: Text(_q.length < 2 ? 'Search a name or username' : 'Nobody with that name'))
              : ListView(children: [for (final p in _l) ListTile(leading: Avatar('${p['pic']}', 20), title: NameLine(p), subtitle: Text('@${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => Navigator.of(context).pop(p))])),
        ]),
      );
}

/// Add Funds: the amount and the way to pay. Paying itself happens on the page of GCash, the bank or PayPal.
class AddFundsPage extends StatefulWidget {
  const AddFundsPage({super.key});
  @override
  State<AddFundsPage> createState() => _AddFundsPageState();
}

class _AddFundsPageState extends _WalletState<AddFundsPage> {
  static const _ways = {'qrph': ('QR Ph', 'Any bank or e-wallet', Icons.qr_code_2), 'gcash': ('GCash', 'Opens GCash', Icons.phone_android), 'paymaya': ('Maya', 'Opens Maya', Icons.phone_android), 'card': ('Card', 'Visa or Mastercard', Icons.credit_card), 'paypal': ('PayPal', 'PayPal balance or card', Icons.account_balance_wallet_outlined)};
  final _t = TextEditingController();
  String _way = '';
  double? _total;
  bool _busy = false;
  Timer? _wait;
  @override
  void dispose() { _wait?.cancel(); _t.dispose(); super.dispose(); }

  Json? get _pay => w!['pay'] is Map ? Map<String, dynamic>.from(w!['pay'] as Map) : null;
  List<String> get _list => [if (_pay != null) for (final m in _pay!['methods'] as List) if (_ways.containsKey('$m')) '$m', if (w!['paypal'] == true) 'paypal'];
  String get _now => _way.isEmpty ? (_list.firstOrNull ?? '') : _way;
  String _m(num n) => adMoney('${w!['symbol']}', n);

  String? get _wrong {
    final a = readAmount(_t.text);
    if (_t.text.trim().isEmpty) return null;
    if (a <= 0) return 'Enter an amount, for example 500';
    if (_now != 'paypal' && _pay != null) {
      if (a < (_pay!['min'] as num)) return 'The least you can add is ${_m(_pay!['min'] as num)}';
      if (a > (_pay!['max'] as num)) return 'The most you can add at one time is ${_m(_pay!['max'] as num)}';
    }
    return null;
  }

  /// What the member really pays: the amount with the fee of the way chosen.
  void _count() {
    _wait?.cancel();
    final a = readAmount(_t.text), way = _now;
    if (way != 'paypal') { setState(() => _total = a <= 0 || _pay == null ? null : a + (a * (_pay!['fee'] as num)).roundToDouble() / 100); return; }
    setState(() => _total = null);
    if (a <= 0) return;
    _wait = Timer(const Duration(milliseconds: 450), () async {
      try { final j = await _wallet({'t': 'total', 'amount': a.toStringAsFixed(2)}); if (mounted && readAmount(_t.text) == a && _now == way) setState(() => _total = (j['total'] as num).toDouble()); } catch (_) {/* PayPal's page says it too */}
    });
  }

  Future<void> _go() async {
    if (_busy) return;
    final a = readAmount(_t.text).toStringAsFixed(2);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final j = _now == 'paypal'
          ? await GkApi.post('/includes/ajax/payments/paypal.php', {'handle': 'wallet', 'price': a})
          : await GkApi.post('/gkpay/checkout.php', {'amount': a, 'method': _now, 'token': '${_pay!['token']}'});
      final u = '${j['link'] ?? j['url'] ?? j['go'] ?? ''}';
      if (!mounted) return;
      if (!u.startsWith('https://')) throw const GkError('This way to pay is not available right now. Please choose another one.');
      Native.money.value++;
      Navigator.of(context).pop();
      Native.pay(u);
      return;
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Add Funds')),
      body: w == null ? waiting() : _list.isEmpty ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('Adding funds is not open right now.', textAlign: TextAlign.center))) : ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        _Balance(w!),
        _box(context, [_title('How much'), AmountBox(t: _t, symbol: '${w!['symbol']}', bad: _wrong, quick: const [100, 200, 500, 1000, 2000], changed: _count)]),
        _box(context, [
          _title('Pay with'),
          for (final k in _list) ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(_ways[k]!.$3, color: _now == k ? c.primary : null),
            title: Text(_ways[k]!.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_ways[k]!.$2),
            trailing: Icon(_now == k ? Icons.radio_button_checked : Icons.radio_button_off, color: _now == k ? c.primary : c.outline),
            onTap: () { _way = k; _count(); },
          ),
          if (_pay?['test'] == true && _now != 'paypal') Text('Test mode: no real money moves. Only admins see these.', style: TextStyle(fontSize: 13, color: c.error)),
        ]),
        if (_total != null) Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 0), child: Row(children: [const Expanded(child: Text('You pay')), Text(_m(_total!), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))])),
        Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 0), child: FilledButton(
          onPressed: _busy || readAmount(_t.text) <= 0 || _wrong != null ? null : _go,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text('Continue to ${_ways[_now]!.$1}'),
        )),
      ]),
    );
  }
}

/// Free up space: the member's stored files, the biggest first, and which posts go with them.
class FreeSpacePage extends StatefulWidget {
  const FreeSpacePage({super.key});
  @override
  State<FreeSpacePage> createState() => _FreeSpacePageState();
}

/// Posts that disappear completely: posts with one file, and posts where every photo was chosen.
List<int> wholePosts(Iterable<Json> l) {
  final n = <int, int>{}, out = <int>{};
  for (final i in l) {
    final p = i['post'] as int? ?? 0;
    if (i['act'] == 'post') out.add(p);
    if (i['act'] == 'photo') { n[p] = (n[p] ?? 0) + 1; if (n[p]! >= (i['n'] as int? ?? 1)) out.add(p); }
  }
  return out.toList();
}

String fileSize(num b) {
  const u = ['B', 'KB', 'MB', 'GB', 'TB'];
  var i = 0;
  while (b >= 1024 && i < 4) { b /= 1024; i++; }
  return '${i < 2 ? b.round() : '${(b * 10).round() / 10}'.replaceFirst(RegExp(r'\.0$'), '')} ${u[i]}';
}

class _FreeSpacePageState extends State<FreeSpacePage> {
  List<Json>? _l;
  Object? _bad;
  int _total = 0, _done = 0, _all = 0;
  String _tab = 'all', _sort = 'big';
  final _on = <int>{};
  bool _busy = false;
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _bad = null);
    try {
      final j = await GkApi.storage('list');
      if (!mounted) return;
      setState(() { _l = [for (final x in j['items'] as List) if (x is Map) Map<String, dynamic>.from(x)]; _total = j['total'] as int? ?? _l!.length; _on.clear(); });
    } catch (e) {
      if (mounted) setState(() => _bad = e);
    }
  }

  List<Json> get _view {
    final l = [for (final i in _l!) if (_tab == 'all' || (_tab == 'unused' ? i['act'] == 'file' : _tab == 'file' ? i['type'] == 'file' || i['type'] == 'audio' : i['type'] == _tab)) i];
    l.sort((a, b) => _sort == 'big' ? (b['bytes'] as num).compareTo(a['bytes'] as num) : _sort == 'old' ? (a['id'] as int).compareTo(b['id'] as int) : (b['id'] as int).compareTo(a['id'] as int));
    return l;
  }

  Iterable<Json> get _picked => _l!.where((i) => _on.contains(i['id']));

  Future<void> _delete() async {
    final p = _picked.toList(), posts = wholePosts(p), st = p.where((i) => i['act'] == 'story').length, size = p.fold<num>(0, (s, i) => s + (i['bytes'] as num));
    if (!await sure(context, 'Delete ${p.length} file${p.length == 1 ? '' : 's'}?', 'Delete forever', text: ['This frees up about ${fileSize(size)}.', if (posts.isNotEmpty) '${posts.length} whole post${posts.length == 1 ? '' : 's'} will also be deleted, with the comments and reactions.', if (st > 0) '$st story item${st == 1 ? '' : 's'} will be deleted.', 'This cannot be undone. Save a copy first if you want to keep them.'].join('\n\n')) || !mounted || _busy) return;
    setState(() { _busy = true; _done = 0; _all = p.length; });
    num freed = 0;
    final bad = <String>[];
    try {
      for (var i = 0; i < p.length; i += 2) {
        final part = p.skip(i).take(2).toList();
        final j = await GkApi.storage('delete', ids: [for (final x in part) x['id'] as int], whole: posts);
        freed += j['freed'] as num? ?? 0;
        for (final f in (j['failed'] as List? ?? []).whereType<Map>()) { bad.add('${f['why']}'); }
        if (!mounted) return;
        setState(() => _done += part.length);
      }
    } catch (e) {
      bad.add(e is GkError ? e.message : 'The connection was cut.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    Native.say(context, [if (freed > 0) 'You freed up ${fileSize(freed)}.', if (bad.isNotEmpty) '${bad.length == 1 ? 'One file was' : '${bad.length} files were'} not deleted. ${bad.first}'].join(' '));
    Native.money.value++;
    await _load();
  }

  Widget _row(Json i) {
    final c = Theme.of(context).colorScheme, can = i['can'] == true, id = i['id'] as int, pic = '${i['pic'] ?? ''}';
    final icon = switch (i['type']) { 'photo' => Icons.image_outlined, 'video' => Icons.movie_outlined, 'audio' => Icons.music_note_outlined, _ => Icons.insert_drive_file_outlined };
    return ListTile(
      enabled: !_busy,
      onTap: can ? () => setState(() => _on.contains(id) ? _on.remove(id) : _on.add(id)) : ('${i['link']}'.isEmpty ? null : () => Native.open('${i['link']}')),
      onLongPress: '${i['link']}'.isEmpty ? null : () => Native.open('${i['link']}'),
      leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 52, height: 52, child: pic.startsWith('http') ? Pic(pic, height: 52, parts: 6) : ColoredBox(color: c.surfaceContainerHighest, child: Icon(icon, color: c.onSurfaceVariant)))),
      title: Text('${i['where']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${i['size']} · ${i['date']}${'${i['note']}'.isEmpty ? '' : '\n${i['note']}'}', maxLines: 3, overflow: TextOverflow.ellipsis),
      trailing: Icon(!can ? Icons.lock_outline : _on.contains(id) ? Icons.check_circle : Icons.radio_button_off, color: can && _on.contains(id) ? c.primary : c.outline),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _l, v = l == null ? const <Json>[] : _view, unused = (l ?? const <Json>[]).where((i) => i['act'] == 'file' && i['can'] == true).toList(), size = l == null ? 0 : _picked.fold<num>(0, (s, i) => s + (i['bytes'] as num));
    return PopScope(canPop: !_busy, child: Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Free up space'), actions: [
        PopupMenuButton<String>(tooltip: 'Sort', icon: const Icon(Icons.sort), initialValue: _sort, onSelected: (s) => setState(() => _sort = s), itemBuilder: (_) => const [PopupMenuItem(value: 'big', child: Text('Largest first')), PopupMenuItem(value: 'old', child: Text('Oldest first')), PopupMenuItem(value: 'new', child: Text('Newest first'))]),
      ]),
      bottomNavigationBar: _busy
          ? SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisSize: MainAxisSize.min, children: [LinearProgressIndicator(value: _all == 0 ? null : _done / _all), const SizedBox(height: 8), Text('Deleting ${(_done + 1).clamp(1, _all)} of $_all. Keep this page open.')])))
          : _on.isEmpty ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: Row(children: [
              Expanded(child: Text('${_on.length} file${_on.length == 1 ? '' : 's'} · about ${fileSize(size)}', style: const TextStyle(fontWeight: FontWeight.w600))),
              TextButton(onPressed: () => setState(_on.clear), child: const Text('Clear')),
              const SizedBox(width: 6),
              FilledButton.icon(onPressed: _delete, icon: const Icon(Icons.delete_outline), label: const Text('Delete')),
            ]))),
      body: l == null
          ? Center(child: _bad == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_bad is GkError ? (_bad as GkError).message : 'No connection. Tap to try again', textAlign: TextAlign.center)))
          : RefreshIndicator(onRefresh: _load, child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 30),
              itemCount: v.length + 2,
              itemBuilder: (_, n) {
                if (n == 0) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (unused.isNotEmpty) _box(context, [
                      Text('${fileSize(unused.fold<num>(0, (s, i) => s + (i['bytes'] as num)))} in files you never posted', style: const TextStyle(fontWeight: FontWeight.w800)),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Uploads that were not finished or posted. Nobody can see them.')),
                      OutlinedButton(onPressed: _busy ? null : () => setState(() { _tab = 'unused'; _on..clear()..addAll([for (final i in unused) i['id'] as int]); }), child: const Text('Select these')),
                    ]),
                    const SizedBox(height: 10),
                    Pills([for (final (k, t) in const [('all', 'All'), ('photo', 'Photos'), ('video', 'Videos'), ('file', 'Files and audio'), ('unused', 'Never posted')]) (t, _tab == k, () => setState(() => _tab = k))]),
                    if (v.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Text(l.isEmpty ? 'You have no stored files.' : 'Nothing here.', textAlign: TextAlign.center)),
                  ]);
                }
                if (n > v.length) return _total > l.length ? Padding(padding: const EdgeInsets.all(18), child: Text('Showing your ${l.length} largest files out of $_total.', textAlign: TextAlign.center)) : const SizedBox(height: 10);
                return ColoredBox(color: Theme.of(context).colorScheme.surface, child: Material(type: MaterialType.transparency, child: _row(v[n - 1])));
              },
            )),
    ));
  }
}
