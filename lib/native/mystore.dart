import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'extras.dart';
import 'files.dart';
import 'look.dart';
import 'widgets.dart';
import 'people.dart';

const _ajax = '/content/plugins/gk-market/ajax.php';
Future<void> _save(Map<String, String> b) async {
  final j = await GkApi.post(_ajax, b, headers: const {'X-GKM': '1'});
  if (j['ok'] != true && j['ok'] != 1) throw GkError('${j['message'] ?? 'It was not saved. Please try again.'}');
}

Future<Json> _mine() async {
  if (GkApi.sample != null) return GkApi.sample!('mystore', const {});
  return GkApi.own('/gkapp/files.php', const {'do': 'arrange'});
}

/// Seller Dashboard > Store cover and export.
class MyStorePage extends StatefulWidget {
  const MyStorePage({super.key});
  @override
  State<MyStorePage> createState() => _MyStorePageState();
}

class _MyStorePageState extends State<MyStorePage> {
  Json? _j;
  String? _error;
  bool _busy = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _error = null);
    try { final j = await _mine(); if (mounted) setState(() => _j = j); } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  Future<void> _go(Future<void> Function() f, String said) async {
    if (_busy) return;
    setState(() => _busy = true);
    try { await f(); if (mounted) Native.say(context, said); await _load(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _change() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, imageQuality: 86);
    if (x == null || !mounted) return;
    await _go(() async => _save({'do': 'cover', 'src': await GkApi.upload(x.path, x.name, handle: 'x-image')}), 'Your store cover is changed');
  }

  @override
  Widget build(BuildContext context) {
    final cover = '${_j?['cover'] ?? ''}', n = (_j?['items'] as List? ?? []).length;
    Widget box(List<Widget> l) => Container(margin: const EdgeInsets.only(bottom: 12), clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)));
    const head = TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800);
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('My store'), bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null),
      body: _j == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 40), children: [
              box([
                if (cover.isNotEmpty) Pic(cover, height: 150) else Container(height: 110, color: Theme.of(context).colorScheme.surfaceContainerHighest, child: Icon(Icons.storefront_outlined, size: 44, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Store cover', style: head),
                  const SizedBox(height: 4),
                  Text(cover.isEmpty ? 'Buyers see this on top of your store. A wide photo looks best.' : 'This is on top of your store. A wide photo looks best.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(onPressed: _busy ? null : _change, icon: const Icon(Icons.photo_camera_outlined), label: Text(cover.isEmpty ? 'Add a cover' : 'Change cover')),
                    if (cover.isNotEmpty) OutlinedButton(onPressed: _busy ? null : () async { if (await sure(context, 'Remove your store cover?', 'Remove')) await _go(() => _save({'do': 'cover', 'src': ''}), 'Removed'); }, child: const Text('Remove')),
                  ]),
                ])),
              ]),
              box([ListTile(leading: const Icon(Icons.swap_vert), title: const Text('Arrange my items', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(n == 0 ? 'You have no items for sale' : 'Choose what buyers see first ($n for sale)'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(const ArrangePage()))]),
              box([
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text('Save my list of items', style: head)),
                for (final (k, i, t) in const [('pdf', Icons.picture_as_pdf_outlined, 'PDF'), ('docx', Icons.description_outlined, 'Word'), ('xlsx', Icons.table_chart_outlined, 'Excel')])
                  ListTile(leading: Icon(i), title: Text(t), trailing: const Icon(Icons.download_outlined), onTap: () => openDoc(context, '${AppConfig.site}/gkapp/files.php?do=market&as=$k')),
              ]),
            ]),
    );
  }
}

/// Seller Dashboard > Arrange items: the item on top is the first one buyers see in the store.
class ArrangePage extends StatefulWidget {
  const ArrangePage({super.key});
  @override
  State<ArrangePage> createState() => _ArrangePageState();
}

class _ArrangePageState extends State<ArrangePage> {
  List<Json>? _l;
  String? _error;
  bool _busy = false, _dirty = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _error = null);
    try { final j = await _mine(); if (mounted) setState(() => _l = [for (final x in (j['items'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)]); } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  void _move(int from, int to) => setState(() { _l!.insert(to, _l!.removeAt(from)); _dirty = true; });

  Future<void> _keep() async {
    setState(() => _busy = true);
    try {
      await _save({'do': 'order', 'ids': _l!.map((x) => '${x['id']}').join(',')});
      if (!mounted) return;
      Native.say(context, 'Your store is arranged');
      setState(() { _busy = false; _dirty = false; });
    } catch (e) {
      if (mounted) { setState(() => _busy = false); Native.say(context, e); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (did, _) async { if (did) return; final nav = Navigator.of(context); if (await sure(context, 'Leave without saving?', 'Leave')) { setState(() => _dirty = false); nav.pop(); } },
      child: Scaffold(
        backgroundColor: pageGrey(context),
        appBar: AppBar(title: const Text('Arrange my items'), actions: [TextButton(onPressed: _busy || !_dirty ? null : _keep, child: Text(_busy ? 'Saving…' : 'Save'))]),
        body: l == null
            ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
            : l.isEmpty
                ? const Nothing(icon: Icons.storefront_outlined, title: 'You have no items for sale to arrange')
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                    header: const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Hold and drag an item. The one on top is the first one buyers see in your store.')),
                    itemCount: l.length,
                    onReorder: (a, b) => _move(a, b > a ? b - 1 : b),
                    itemBuilder: (_, i) => Container(
                      key: ValueKey(l[i]['id']),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: Look.card(context),
                      child: ListTile(
                        leading: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 46, height: 46, child: Pic('${l[i]['image']}', height: 46, parts: 6))),
                        title: Text('${l[i]['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${l[i]['sub']}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (i > 0) IconButton(tooltip: 'Put first', icon: const Icon(Icons.vertical_align_top), onPressed: () => _move(i, 0)), const Icon(Icons.drag_handle)]),
                      ),
                    ),
                  ),
      ),
    );
  }
}
