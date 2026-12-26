import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config.dart';
import 'api.dart';
import 'events.dart';
import 'extras.dart';
import 'look.dart';
import 'people.dart';
import 'widgets.dart';

Map _map(Object? x) => x is Map ? x : const {};
List<Json> _maps(Object? x) => [for (final m in (x as List? ?? [])) if (m is Map) Map<String, dynamic>.from(m)];
const _good = Color(0xFF15803D), _bad = Color(0xFFC62828), _wait = Color(0xFFB45309);
Widget _wrong(String t, VoidCallback again) => Center(child: Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: again, child: Text(t, textAlign: TextAlign.center))));
void _flash(BuildContext c, Json j) { for (final f in (j['flash'] as List? ?? [])) { if (f is List && f.length > 1) Native.say(c, '${f[1]}'); } }

/// Every ticket and entry pass of the member.
class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key});
  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  List<Json>? _l;
  String? _error;
  String _tab = 'upcoming';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final was = _l == null ? await Saved.read('tickets') : null; // shows at the entrance even without a signal
    if (was != null && mounted && _l == null) setState(() => _l = _maps(was['items']));
    try {
      final j = await GkApi.get('tickets', {'t': 'list'});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() => _error = '${j['error'] ?? 'Your tickets could not be loaded.'}');
      setState(() { _l = _maps(j['items']); _error = null; });
      _flash(context, j);
      Saved.write('tickets', j);
    } catch (_) { if (mounted) setState(() => _error = 'No connection. Tap to try again'); }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, l = [for (final x in _l ?? <Json>[]) if (x['tab'] == _tab) x], show = _tab == 'upcoming' ? l : l.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('My tickets')),
      body: Column(children: [
        Pills([for (final (k, t) in const [('upcoming', 'Upcoming'), ('past', 'Past'), ('cancelled', 'Cancelled')]) (t, _tab == k, () => setState(() => _tab = k))]),
        Expanded(child: _l == null
            ? (_error != null ? _wrong(_error!, _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(onRefresh: _load, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(top: 6, bottom: 24), children: [
                if (show.isEmpty) Nothing(icon: Icons.confirmation_number_outlined, title: _tab == 'upcoming' ? 'No upcoming tickets' : 'Nothing here', text: 'Tickets and entry passes of events you join show here.', button: _tab == 'upcoming' ? 'Find events' : null, onTap: () => Native.open('${AppConfig.site}/goevents')),
                for (final x in show) () {
                  final e = _map(x['event']), wait = x['pending'] == true;
                  return Container(decoration: Look.card(context), clipBehavior: Clip.antiAlias, margin: const EdgeInsets.fromLTRB(10, 0, 10, 10), child: Material(type: MaterialType.transparency, child: InkWell(
                    onTap: () { final p = '${x['open']}'.split('/'); Native.push(p[0] == 'order' ? OrderPage(p[1]) : PassPage(p[1])).then((_) { if (mounted) _load(); }); },
                    child: Row(children: [
                      SizedBox(width: 92, height: 108, child: Pic('${e['image'] ?? ''}', height: 108, parts: 4)),
                      Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${e['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        const SizedBox(height: 3),
                        Text('${e['when']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                        Text('${x['text']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                        const SizedBox(height: 5),
                        Text(wait ? 'Finish your order' : '${x['label']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Look.on(context, wait ? _wait : _tab == 'cancelled' ? _bad : _good))),
                      ]))),
                      Padding(padding: const EdgeInsets.only(right: 8), child: Icon(Icons.chevron_right, color: c.onSurfaceVariant)),
                    ]),
                  )));
                }(),
              ]))),
      ]),
    );
  }
}

/// One ticket the way it is shown at the entrance. The code stays black on white in dark mode too, so it can be read.
class _Pass extends StatelessWidget {
  final Map p, e;
  const _Pass(this.p, this.e);
  @override
  Widget build(BuildContext context) {
    final good = p['good'] == true;
    const soft = TextStyle(color: Color(0xFF4B5563), fontSize: 14);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFD8DEEA))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(color: good ? Look.blue : const Color(0xFF6B7280), padding: const EdgeInsets.fromLTRB(18, 14, 18, 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${e['title']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${e['when_long'] ?? e['when']}', style: const TextStyle(color: Colors.white, fontSize: 14)),
        ])),
        Padding(padding: const EdgeInsets.all(18), child: Column(children: [
          if (good) Semantics(label: 'QR code of the ticket', child: QrImageView(data: '${p['qr']}', size: 216, backgroundColor: Colors.white, padding: const EdgeInsets.all(6)))
          else const Padding(padding: EdgeInsets.all(26), child: Icon(Icons.block, size: 60, color: Color(0xFF9CA3AF))),
          if ('${p['code']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: FittedBox(child: Text('${p['code']}', style: const TextStyle(color: Colors.black, fontSize: 19, letterSpacing: 2, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])))),
          const Divider(height: 28, color: Color(0xFFE5E7EB)),
          Text('${p['name']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black, fontSize: 17, fontWeight: FontWeight.w700)),
          Text('${p['what']}', textAlign: TextAlign.center, style: soft),
          if ('${e['address'] ?? e['place'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${e['address'] ?? e['place']}', textAlign: TextAlign.center, style: soft)),
          const SizedBox(height: 10),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: (good ? _good : _bad).withValues(alpha: .1), borderRadius: BorderRadius.circular(14)), child: Text('${p['label']}', style: TextStyle(color: good ? _good : _bad, fontWeight: FontWeight.w700, fontSize: 13))),
        ])),
      ]),
    );
  }
}

/// The entry pass of an event without paid tickets, or one single ticket.
class PassPage extends StatefulWidget {
  final String code;
  const PassPage(this.code, {super.key});
  @override
  State<PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<PassPage> {
  Json? _j;
  String? _error;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final was = await Saved.read('pass_${widget.code}');
    if (was != null && mounted && _j == null) setState(() => _j = was);
    try {
      final j = await GkApi.get('tickets', {'t': 'pass', 'c': widget.code});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() { _j = null; _error = '${j['error'] ?? 'This ticket is not available.'}'; });
      setState(() { _j = j; _error = null; });
      Saved.write('pass_${widget.code}', j);
    } catch (_) { if (mounted && _j == null) setState(() => _error = 'No connection. Tap to try again'); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Entry pass')),
        body: _j == null ? (_error != null ? _wrong(_error!, _load) : const Center(child: CircularProgressIndicator())) : ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
          for (final p in _maps(_j!['passes'])) _Pass(p, _map(_j!['event'])),
          _Hint(_map(_j!['event'])),
        ]),
      );
}

class _Hint extends StatelessWidget {
  final Map e;
  const _Hint(this.e);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: Column(children: [
        Text('Show this code at the entrance. Do not post it online: whoever shows it first gets in.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        TextButton(onPressed: () => Native.push(EventPage(e['id'] as int)), child: const Text('See the event')),
      ]));
}

/// An order: who is coming, then its tickets.
class OrderPage extends StatefulWidget {
  final String code;
  const OrderPage(this.code, {super.key});
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  Json? _j;
  String? _error;
  bool _busy = false;
  final _names = <TextEditingController>[], _phone = TextEditingController(), _note = TextEditingController();
  Map get _o => _map(_j?['order']);
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { for (final t in [..._names, _phone, _note]) { t.dispose(); } super.dispose(); }

  Future<void> _load() async {
    final was = _j == null ? await Saved.read('order_${widget.code}') : null;
    if (was != null && mounted && _j == null) setState(() => _j = was);
    try {
      final j = await GkApi.get('tickets', {'t': 'order', 'c': widget.code});
      if (!mounted) return;
      if (j['ok'] != true) return setState(() { _j = null; _error = '${j['error'] ?? 'This order is not available.'}'; });
      final n = _maps(_map(j['order'])['items']).fold<int>(0, (a, i) => a + (i['qty'] as int? ?? 0));
      while (_names.length < n && _names.length < 50) { _names.add(TextEditingController(text: _names.isEmpty ? '${j['me'] ?? ''}' : '')); }
      setState(() { _j = j; _error = null; });
      _flash(context, j);
      if (_o['status'] == 'paid') Saved.write('order_${widget.code}', {...j, 'flash': []});
    } catch (_) { if (mounted && _j == null) setState(() => _error = 'No connection. Tap to try again'); }
  }

  Future<void> _do(String what, [Map<String, List<String>> v = const {}]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await GkApi.submit({'kind': 'post', 'url': '${_o['url']}'}, {'_ge': ['${_j!['token']}'], 'do': [what], ...v}, {});
      if (what == 'cancel') { if (mounted) { Native.say(context, 'Order cancelled.'); Navigator.pop(context); } return; }
      await _load();
    } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final j = _j, o = _o, e = _map(j?['event']), c = Theme.of(context).colorScheme, wait = o['status'] == 'pending', free = o['free'] == true;
    Widget box(List<Widget> l) => Container(width: double.infinity, decoration: Look.card(context), margin: const EdgeInsets.fromLTRB(12, 0, 12, 12), padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l));
    Widget line(String a, String b, {bool bold = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null))), const SizedBox(width: 12), Text(b, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null))]));
    return Scaffold(
      appBar: AppBar(title: Text(wait ? 'Check your order' : 'Your tickets')),
      body: j == null ? (_error != null ? _wrong(_error!, _load) : const Center(child: CircularProgressIndicator())) : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.symmetric(vertical: 10), children: [
        for (final p in _maps(j['passes'])) _Pass(p, e),
        if (_maps(j['passes']).isNotEmpty) _Hint(e) else box([Text('${e['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text('${e['when_long'] ?? e['when']}'), Text('${e['address'] ?? e['place']}', style: TextStyle(color: c.onSurfaceVariant))]),
        box([
          Text('Order ${o['code']}', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 6),
          for (final i in _maps(o['items'])) line('${i['qty']} × ${i['name']}', '${i['price']}'),
          if ('${o['fee']}'.isNotEmpty) line('Booking fee', '${o['fee']}'),
          const Divider(),
          line('Total', '${o['total']}', bold: true),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(['${o['label']}', if ('${o['note']}'.isNotEmpty) '${o['note']}'].join(' · '), style: TextStyle(fontWeight: FontWeight.w600, color: Look.on(context, wait ? _wait : o['status'] == 'paid' ? _good : _bad)))),
        ]),
        if (wait) box([
          const Text('Who is coming', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          for (var i = 0; i < _names.length; i++) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _names[i], maxLength: 120, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Name on ticket ${i + 1}', counterText: '', hintText: i == 0 ? null : 'Same as ticket 1', border: const OutlineInputBorder()))),
          Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _phone, keyboardType: TextInputType.phone, maxLength: 40, decoration: const InputDecoration(labelText: 'Mobile number (optional)', helperText: 'Only the organizer sees it, in case plans change.', helperMaxLines: 2, counterText: '', border: OutlineInputBorder()))),
          Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _note, maxLength: 500, minLines: 1, maxLines: 4, decoration: const InputDecoration(labelText: 'Message to the organizer (optional)', counterText: '', border: OutlineInputBorder()))),
        ]),
        if (wait) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton(style: FilledButton.styleFrom(padding: const EdgeInsets.all(14)), onPressed: _busy ? null : () async { if (!free && !await sure(context, 'Pay ${o['total']}?', 'Pay', text: 'It comes from your GoKonek Wallet.')) return; _do('pay', {'names[]': [for (final t in _names) t.text.trim()], 'phone': [_phone.text.trim()], 'buyer_note': [_note.text.trim()]}); }, child: Text(_busy ? 'Please wait…' : free ? 'Confirm' : 'Pay ${o['total']}')),
          TextButton(onPressed: _busy ? null : () async { if (await sure(context, 'Cancel this order?', 'Cancel order')) _do('cancel'); }, child: const Text('Cancel order')),
          if ('${o['until']}'.isNotEmpty) Text('These tickets are kept for you until ${o['until']}.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
        ])),
        if (o['can_cancel'] == true) Center(child: TextButton(onPressed: _busy ? null : () async { if (await sure(context, free ? 'Cancel your tickets?' : 'Cancel and get a refund?', 'Yes', text: 'This cancels all tickets of this order.')) _do('refund'); }, child: Text(free ? 'Cancel my tickets' : 'Cancel and get a refund'))),
      ])),
    );
  }
}

/// The people at the entrance: scan a ticket, type its code, or find the name.
class CheckInPage extends StatefulWidget {
  final int event;
  final String code;
  const CheckInPage(this.event, {super.key, this.code = ''});
  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  late final _code = TextEditingController(text: widget.code), _q = TextEditingController();
  Json? _j, _res;
  String? _error;
  String _only = '', _last = '';
  bool _cam = false, _busy = false;
  DateTime _at = DateTime(2000);
  Timer? _wait;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _wait?.cancel(); _code.dispose(); _q.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final j = await GkApi.get('tickets', {'t': 'door', 'id': '${widget.event}', if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(), if (_only.isNotEmpty) 'only': _only});
      if (!mounted) return;
      setState(() { if (j['ok'] == true) { _j = j; _error = null; } else { _error = '${j['error'] ?? 'Check-in is not available.'}'; } });
    } catch (_) { if (mounted && _j == null) setState(() => _error = 'No connection. Tap to try again'); }
  }

  /// A scanned ticket is an address that ends in its code.
  void _seen(String s) {
    final u = Uri.tryParse(s), c = u != null && u.pathSegments.length > 1 ? u.pathSegments.last : s, now = DateTime.now();
    if (_busy || c == _last && now.difference(_at).inSeconds < 4) return;
    _last = c; _at = now;
    _send({'code': c, 'kind': ''});
  }

  Future<void> _send(Map<String, String> v) async {
    if (_busy || _j == null) return;
    setState(() => _busy = true);
    try {
      final r = await GkApi.post(Uri.parse('${_j!['url']}').path, {'_ge': '${_j!['token']}', ...v});
      if (!mounted) return;
      final ok = r['ok'] == true;
      HapticFeedback.vibrate();
      if (!ok) SystemSound.play(SystemSoundType.alert);
      setState(() { _res = {'ok': ok, 'title': v['undo'] != null ? 'Check-in undone' : '${r['title'] ?? ''}', 'text': '${r['text'] ?? ''}'}; if (r['count'] is Map) _j!['count'] = r['count']; if (ok) _code.clear(); });
      await _load();
    } catch (e) {
      if (mounted) { setState(() => _res = {'ok': false, 'title': e is GkError ? e.message : 'No connection. Please try again.', 'text': ''}); if (e is GkError) await _load(); }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final j = _j, c = Theme.of(context).colorScheme, n = _map(j?['count']), r = _res, col = r == null ? c.surfaceContainerHighest : r['ok'] == true ? _good : _bad;
    return Scaffold(
      appBar: AppBar(title: const Text('Check-in')),
      body: j == null ? (_error != null ? _wrong(_error!, _load) : const Center(child: CircularProgressIndicator())) : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        Row(children: [Expanded(child: Text('${j['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))), const SizedBox(width: 10), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${n['come'] ?? 0} of ${n['total'] ?? 0}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)), Text('have arrived', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))])]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(height: 260, child: _cam && Native.scanner != null
            ? Native.scanner!(_seen)
            : ColoredBox(color: const Color(0xFF15171B), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.qr_code_scanner, size: 54, color: Colors.white70), const SizedBox(height: 12), FilledButton.icon(icon: const Icon(Icons.photo_camera), label: const Text('Scan tickets'), onPressed: () { if (Native.scanner == null) { Native.say(context, 'The camera opens here in the app.'); } else { setState(() => _cam = true); } })]))))),
        const SizedBox(height: 10),
        AnimatedContainer(duration: const Duration(milliseconds: 200), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(14)), child: r == null
            ? Text('The result shows here.', style: TextStyle(color: c.onSurfaceVariant))
            : Row(children: [Icon(r['ok'] == true ? Icons.check_circle : Icons.cancel, color: Colors.white, size: 30), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${r['title']}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)), if ('${r['text']}'.isNotEmpty) Text('${r['text']}', style: const TextStyle(color: Colors.white))]))])),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: TextField(controller: _code, textCapitalization: TextCapitalization.characters, autocorrect: false, onSubmitted: (_) => _send({'code': _code.text.trim(), 'kind': ''}), decoration: const InputDecoration(labelText: 'Type the code', border: OutlineInputBorder(), isDense: true))), const SizedBox(width: 8), FilledButton(onPressed: _busy ? null : () { if (_code.text.trim().isNotEmpty) _send({'code': _code.text.trim(), 'kind': ''}); }, child: const Text('Check in'))]),
        const SizedBox(height: 18),
        TextField(controller: _q, onChanged: (_) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 450), _load); }, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Or find the person', border: OutlineInputBorder(), isDense: true)),
        Pills([for (final (k, t) in const [('', 'Everyone'), ('out', 'Not here yet'), ('in', 'Arrived')]) (t, _only == k, () { setState(() => _only = k); _load(); })]),
        if (_maps(j['list']).isEmpty) const Padding(padding: EdgeInsets.all(18), child: Text('No one here.', textAlign: TextAlign.center)),
        for (final x in _maps(j['list'])) ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: '${x['what']}${x['in']}'.isEmpty ? null : Text([if ('${x['what']}'.isNotEmpty) '${x['what']}', if ('${x['in']}'.isNotEmpty) 'in at ${x['in']}'].join(' · ')),
          trailing: '${x['in']}'.isEmpty
              ? FilledButton.tonal(onPressed: _busy ? null : () => _send({'kind': '${x['kind']}', 'code': '${x['id']}', 'by_id': '1'}), child: const Text('Check in'))
              : TextButton(onPressed: _busy ? null : () async { if (await sure(context, 'Undo this check-in?', 'Undo')) _send({'kind': '${x['kind']}', 'undo': '${x['id']}'}); }, child: const Text('Undo')),
        ),
      ])),
    );
  }
}
