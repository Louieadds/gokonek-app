import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'compose.dart' show SellPage;
import 'extras.dart';

/// Import Many: screenshots or one long text become drafts, one for each product. The seller opens a draft, adds photos and publishes.
/// The website reads them and keeps the drafts (content/plugins/gk-market/many.php), so they are the same in the browser.
class ManyPage extends StatefulWidget {
  /// Shared from another app: screenshots (a long one in parts) and text.
  final List<List<String>> shots;
  final String text;
  const ManyPage({super.key, this.shots = const [], this.text = ''});
  @override
  State<ManyPage> createState() => _ManyPageState();
}

class _ManyPageState extends State<ManyPage> {
  static const _max = 10, _parts = 20;
  static const _guide = {
    'en': ['Add screenshots of your products from Facebook, Carousell or anywhere, or paste their text. A long listing can have more than one screenshot.', 'Tap Find my products. Each product becomes a draft below.', 'Open a draft, add your photos, check everything, then publish.'],
    'tl': ['Maglagay ng mga screenshot ng produkto mo mula sa Facebook, Carousell o kahit saan, o i-paste ang text. Puwedeng ilang screenshot para sa isang mahabang listing.', 'Pindutin ang Find my products. Magiging draft sa ibaba ang bawat produkto.', 'Buksan ang draft, ilagay ang mga picture, i-check ang lahat, saka i-publish.'],
  };
  late final _t = TextEditingController(text: widget.text);
  late final List<List<String>> _shots = [...widget.shots.take(_max)];
  List<Json> _drafts = [];
  List<String> _fails = []; // texts of products that could not be read
  int _left = -1; // -1 = still asking
  String _lang = 'en', _say = '';
  String? _off;
  bool _busy = false, _good = false, _verify = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _off = null; _verify = false; });
    try {
      final i = await GkApi.importInfo();
      if (i['on'] != true) { if (mounted) setState(() { _off = 'Get the Verified Seller badge first, then you can import your products.'; _verify = true; }); return; }
      final l = await GkApi.drafts();
      if (mounted) setState(() { _left = i['left'] as int? ?? 0; _drafts = l; });
    } catch (_) {
      if (mounted) setState(() => _off = 'No connection. Tap to try again');
    }
  }

  void _tell(String text, {bool good = false}) { if (mounted) setState(() { _say = text; _good = good; }); }

  Future<void> _addShots() async {
    final small = Native.shots, pick = ImagePicker();
    final got = small == null ? await pick.pickMultiImage(maxWidth: 1568, maxHeight: 1568, imageQuality: 90) : await pick.pickMultiImage();
    if (!mounted || got.isEmpty) return;
    final room = _max - _shots.length, paths = [for (final x in got) x.path];
    final l = small == null ? [for (final p in paths) [p]] : await small(paths.take(room).toList());
    if (!mounted) return;
    _tell(paths.length > room ? 'You can add up to $_max screenshots at a time. The extra ones were left out.' : '');
    setState(() => _shots.addAll(l.take(room)));
  }

  Future<void> _go() async {
    final text = _t.text.trim();
    if (text.isEmpty && _shots.isEmpty) return _tell('Add screenshots, or paste the text of your products.');
    final all = [for (final s in _shots) ...s];
    if (all.length > _parts) return _tell('These screenshots are very long. Please remove some and add them after.');
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    _tell('Looking for your products. This can take a minute.', good: true);
    try {
      final a = await GkApi.importSplit(text, all);
      if (a['left'] is int) _left = a['left'] as int;
      if (a['ok'] != 1) throw GkError('${a['message'] ?? 'It did not work this time. Please try again.'}');
      if (mounted) setState(() { _shots.clear(); _t.clear(); });
      await _read([for (final x in (a['items'] as List? ?? []).whereType<Map>()) '${x['text']}'], a['cut'] as int? ?? 0);
    } catch (e) {
      _tell(e is GkError ? e.message : 'No answer. Check your internet, then try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  /// One by one. The drafts are kept on the website, so nothing is lost when the seller leaves this page.
  Future<void> _read(List<String> items, int cut) async {
    var good = 0;
    _fails = [];
    for (final (i, x) in items.indexed) {
      _tell('Found ${items.length} ${items.length == 1 ? 'product' : 'products'}. Reading ${i + 1} of ${items.length}.', good: true);
      try {
        final a = await GkApi.importDraft(x);
        if (a['left'] is int) _left = a['left'] as int;
        final d = a['draft'];
        if (a['ok'] == 1 && d is Map) { good++; _drafts = [Map<String, dynamic>.from(d), ..._drafts]; } else { _fails.add(x); }
      } catch (_) {
        _fails.add(x);
      }
      if (mounted) setState(() {});
    }
    _tell([
      good > 0 ? '$good ${good == 1 ? 'draft is' : 'drafts are'} ready below. Add photos, check, then publish.' : 'It did not work this time.',
      if (cut > 0) '$cut more ${cut == 1 ? 'was' : 'were'} left out, because your imports for this month are used.',
      if (_fails.isNotEmpty) '${_fails.length} could not be read.',
    ].join(' '), good: good > 0);
  }

  Future<void> _again() async {
    setState(() => _busy = true);
    await _read([..._fails], 0);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(Json d) async {
    final ok = await Native.push<bool>(SellPage(draft: d));
    if (ok == true && mounted) setState(() => _drafts.removeWhere((x) => x['id'] == d['id']));
  }

  Future<void> _remove(Json d) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Remove this draft?'), content: Text('${d['name']}'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove'))]));
    if (ok != true || !mounted) return;
    try {
      await GkApi.draftOff(d['id'] as int);
      if (mounted) setState(() => _drafts.removeWhere((x) => x['id'] == d['id']));
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  static String _price(Object? p) => p is! num ? 'No price yet' : p == 0 ? 'Free' : '₱${p.toStringAsFixed(p == p.roundToDouble() ? 0 : 2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

  Widget _card(Json d, ColorScheme c) {
    final away = d['else'] is Map ? d['else'] as Map : null, cat = '${d['cat_name'] ?? ''}', place = '${d['location'] ?? ''}';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${d['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text([_price(d['price']), if (cat.isNotEmpty) cat else if (away == null) 'No category yet', if (place.isNotEmpty) place].join('  •  '), style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
          if ('${d['text'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${d['text']}', maxLines: 2, overflow: TextOverflow.ellipsis)),
          if (away != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${away['t']} are posted in ${away['n']}, not in the Marketplace.', style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (away != null) FilledButton(onPressed: () => Native.open('${away['u']}'), child: Text('Open ${away['n']}')) else FilledButton(onPressed: _busy ? null : () => _open(d), child: const Text('Add photos and publish')),
            TextButton(onPressed: _busy ? null : () => _remove(d), style: TextButton.styleFrom(foregroundColor: c.error), child: const Text('Remove')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, soft = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Import Many')),
      body: _left < 0
          ? Center(
              child: _off == null
                  ? const CircularProgressIndicator()
                  : _verify
                      ? Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.verified_outlined, size: 48, color: c.primary),
                            const SizedBox(height: 12),
                            Text(_off!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                            const SizedBox(height: 16),
                            FilledButton(onPressed: () => Native.open('${AppConfig.site}/settings/verification'), child: const Text('Get verified')),
                          ]),
                        )
                      : TextButton(onPressed: _load, child: Text(_off!)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              AbsorbPointer(
                absorbing: _busy,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 6, children: [
                    const Text('How it works', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    Wrap(spacing: 6, children: [for (final (k, n) in [('en', 'English'), ('tl', 'Tagalog')]) ChoiceChip(label: Text(n), selected: _lang == k, onSelected: (_) => setState(() => _lang = k))]),
                  ]),
                  const SizedBox(height: 8),
                  for (final (i, text) in _guide[_lang]!.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        CircleAvatar(radius: 13, backgroundColor: c.primaryContainer, child: Text('${i + 1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.onPrimaryContainer))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(text)),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (i, p) in _shots.indexed)
                      Stack(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: localPic(p.first, width: 84, height: 112)),
                        Positioned(right: 0, top: 0, child: IconButton.filled(tooltip: 'Remove screenshot', visualDensity: VisualDensity.compact, iconSize: 16, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setState(() => _shots.removeAt(i)), icon: const Icon(Icons.close))),
                      ]),
                    if (_shots.length < _max) OutlinedButton.icon(onPressed: _addShots, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Add screenshots')),
                  ]),
                  const SizedBox(height: 4),
                  Text('Up to $_max at a time. Screenshots are only read, not posted.', style: soft),
                  const SizedBox(height: 14),
                  TextField(controller: _t, minLines: 3, maxLines: 8, maxLength: 12000, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, decoration: const InputDecoration(labelText: 'Or paste the text of your products', alignLabelWithHint: true, border: OutlineInputBorder())),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _busy || _left < 1 ? null : _go,
                    child: Padding(padding: const EdgeInsets.all(12), child: _busy ? const Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)), SizedBox(width: 12), Text('Reading...')]) : const Text('Find my products')),
                  ),
                  const SizedBox(height: 8),
                  Text('By continuing, you confirm that these products and their photos are yours.', textAlign: TextAlign.center, style: soft),
                  const SizedBox(height: 4),
                  Text(_left < 1 ? 'No imports left this month' : '$_left ${_left == 1 ? 'import' : 'imports'} left this month', textAlign: TextAlign.center, style: soft),
                  if (_say.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Semantics(liveRegion: true, child: Text(_say, style: TextStyle(color: _good ? c.primary : c.error, fontWeight: FontWeight.w600)))),
                  if (_fails.isNotEmpty && !_busy) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _again, child: const Text('Try again'))),
                ]),
              ),
              const SizedBox(height: 20),
              Text(_drafts.isEmpty ? 'My drafts' : 'My drafts (${_drafts.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (_drafts.isEmpty) Text('No drafts yet. Your products will show here, and only you can see them. Drafts are kept for 60 days.', style: soft),
              for (final d in _drafts) _card(d, c),
            ]),
    );
  }
}
