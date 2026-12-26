import 'package:flutter/material.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'extras.dart';
import 'look.dart';
import 'widgets.dart';

/// Making pictures with GK AI: describe it, choose the size of the job, and keep what was made.
class AiImagePage extends StatefulWidget {
  const AiImagePage({super.key});
  @override
  State<AiImagePage> createState() => _AiImagePageState();
}

class _AiImagePageState extends State<AiImagePage> {
  final _t = TextEditingController();
  Json? _s;
  List<Json> _l = [];
  String? _error;
  bool _hd = false, _busy = false;

  static List<Json> _maps(Object? x) => [for (final m in (x as List? ?? [])) if (m is Map) Map<String, dynamic>.from(m)];
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _t.dispose(); super.dispose(); }

  void _status(Json j) { if (j['status'] is Map) _s = Map<String, dynamic>.from(j['status'] as Map); }
  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.aiImage('status');
      if (mounted) setState(() { _status(j); _l = _maps(j['images']); });
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  int get _cost => _hd ? (_s?['hd_credits'] as int? ?? 4) : 1;
  bool get _enough => _s?['staff'] == true || (!_hd && (_s?['free_left'] as int? ?? 0) > 0) || (_s?['credits'] as int? ?? 0) >= _cost;

  Future<void> _make() async {
    if (_busy) return;
    if (_t.text.trim().length < 3) return Native.say(context, 'Describe the image you want first.');
    if (!_enough) return StoreRules.sellsCredits ? _packs() : Native.say(context, 'You do not have enough image credits.');
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final j = await GkApi.aiImage('generate', {'prompt': _t.text.trim(), if (_hd) 'hd': '1'});
      if (!mounted) return;
      final i = Map<String, dynamic>.from(j['image'] as Map? ?? {});
      setState(() { _status(j); _l = [{'prompt': _t.text.trim(), ...i}, ..._l]; });
    } catch (e) { if (mounted) { Native.say(context, e); _load(); } }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _packs() async {
    final id = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (d) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Load credits', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
      Text('GoKonek Wallet: ₱${((_s?['wallet'] as num?) ?? 0).toStringAsFixed(2)}', style: const TextStyle(fontSize: 13.5)),
      for (final p in _maps(_s?['packs'])) ListTile(title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${p['credits']} credits'), trailing: FilledButton(onPressed: () => Navigator.pop(d, '${p['id']}'), child: Text('₱${p['price']}'))),
      const SizedBox(height: 12),
    ]))));
    if (id == null || !mounted) return;
    final p = _maps(_s?['packs']).firstWhere((x) => '${x['id']}' == id);
    if (!await sure(context, 'Buy ${p['name']}?', 'Pay ₱${p['price']}', text: 'It comes from your GoKonek Wallet.')) return;
    try {
      final j = await GkApi.aiImage('buy', {'pack': id});
      if (mounted) { setState(() => _status(j)); Native.say(context, 'Credits added'); }
    } catch (e) {
      if (!mounted) return;
      Native.say(context, e);
      if (e is GkError && e.message.contains('Kulang')) Native.open('${AppConfig.site}/wallet');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, s = _s, free = s?['free_left'] as int? ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Create an image')),
      body: s == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center))))
          : ListView(padding: const EdgeInsets.all(14), children: [
              TextField(controller: _t, minLines: 3, maxLines: 6, maxLength: 1000, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Describe the image. Example: Laptop repair shop in Tagaytay, sunny, watercolor', counterText: '')),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Standard'), selected: !_hd, onSelected: (_) => setState(() => _hd = false)),
                ChoiceChip(label: Text('HD (${s['hd_credits']} credits)'), selected: _hd, onSelected: (_) => setState(() => _hd = true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(free > 0 ? '$free free this week · ${s['credits']} credits' : '${s['credits']} credits', style: TextStyle(color: c.onSurfaceVariant))),
                if (StoreRules.sellsCredits && _maps(s['packs']).isNotEmpty) TextButton(onPressed: _packs, child: const Text('Load credits')),
              ]),
              FilledButton.icon(style: FilledButton.styleFrom(padding: const EdgeInsets.all(14)), onPressed: _busy ? null : _make, icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Icon(Icons.auto_awesome), label: Text(_busy ? 'Creating the image, up to 2 minutes…' : _enough ? 'Create the image' : StoreRules.sellsCredits ? 'Load credits first' : 'Not enough credits')),
              const SizedBox(height: 18),
              if (_l.isNotEmpty) const Text('My images', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              for (final x in _l) Container(
                margin: const EdgeInsets.only(top: 10), clipBehavior: Clip.antiAlias, decoration: Look.card(context),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [PhotoGrid(['${x['url']}']), Padding(padding: const EdgeInsets.all(12), child: Text('${x['prompt'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis))]),
              ),
            ]),
    );
  }
}
