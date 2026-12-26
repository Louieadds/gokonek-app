import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'extras.dart';

/// Copy a post from Facebook, Carousell or the seller's own website into the posting form.
/// The website reads it (content/plugins/gk-market/import.php). Nothing is posted here: this only gives the answers back to SellPage.
class ImportPage extends StatefulWidget {
  final int left;
  const ImportPage({super.key, required this.left});
  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  static const _max = 3;
  static const _guide = {
    'en': [
      ('Facebook or Carousell', 'Copy the text of your post and paste it below, or add a screenshot.'),
      ('Your own website', 'Paste the link. The photos come with it when the website allows it.'),
      ('Last step', 'Tap Fill in my form, then add your photos and check everything before you publish.'),
    ],
    'tl': [
      ('Facebook o Carousell', 'Kopyahin ang text ng post mo at i-paste sa ibaba, o maglagay ng screenshot.'),
      ('Sarili mong website', 'I-paste ang link. Kasama na ang mga picture kung pinapayagan ng website.'),
      ('Huling hakbang', 'Pindutin ang Fill in my form, saka ilagay ang mga picture at i-check ang lahat bago i-publish.'),
    ],
  };
  final _t = TextEditingController();
  final List<String> _shots = [];
  late int _left = widget.left;
  String _lang = 'en', _error = '';
  Json? _away;
  bool _mine = false, _busy = false;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _addShots() async {
    final l = await ImagePicker().pickMultiImage(maxWidth: 1568, maxHeight: 1568, imageQuality: 90);
    if (!mounted || l.isEmpty) return;
    setState(() {
      _error = _shots.length + l.length > _max ? 'You can add up to $_max screenshots. The extra ones were left out.' : '';
      _shots.addAll(l.map((x) => x.path).take(_max - _shots.length));
    });
  }

  Future<void> _go() async {
    final text = _t.text.trim();
    if (text.isEmpty && _shots.isEmpty) return setState(() => _error = 'Paste a link or the text of your post, or add a screenshot.');
    if (!_mine) return setState(() => _error = 'Please confirm that the product and the photos are yours.');
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = ''; _away = null; });
    try {
      final a = await GkApi.importListing(text, _shots);
      if (!mounted) return;
      if (a['left'] is int) _left = a['left'] as int;
      final item = a['item'];
      if (a['ok'] != 1 || item is! Map) {
        _error = '${a['message'] ?? 'It did not work this time. Please try again.'}';
      } else if (item['else'] is Map) {
        _away = Map<String, dynamic>.from(item['else'] as Map);
      } else {
        return Navigator.of(context).pop(Map<String, dynamic>.from(item));
      }
    } catch (e) {
      if (!mounted) return;
      _error = e is GkError ? e.message : 'No answer. Check your internet, then try again.';
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, soft = TextStyle(fontSize: 13, color: c.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Import Listing')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 6, children: [
            const Text('How it works', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Wrap(spacing: 6, children: [
              for (final (k, n) in [('en', 'English'), ('tl', 'Tagalog')]) ChoiceChip(label: Text(n), selected: _lang == k, onSelected: (_) => setState(() => _lang = k)),
            ]),
          ]),
          const SizedBox(height: 8),
          for (final (i, (title, text)) in _guide[_lang]!.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(radius: 13, backgroundColor: c.primaryContainer, child: Text('${i + 1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.onPrimaryContainer))),
                const SizedBox(width: 12),
                Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '$title: ', style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: text)]))),
              ]),
            ),
          const SizedBox(height: 8),
          TextField(controller: _t, minLines: 4, maxLines: 10, maxLength: 8000, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, decoration: const InputDecoration(labelText: 'Link or text of your post', alignLabelWithHint: true, border: OutlineInputBorder())),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (i, p) in _shots.indexed)
              Stack(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: localPic(p, width: 84, height: 112)),
                Positioned(right: 0, top: 0, child: IconButton.filled(tooltip: 'Remove screenshot', visualDensity: VisualDensity.compact, iconSize: 16, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setState(() => _shots.removeAt(i)), icon: const Icon(Icons.close))),
              ]),
            if (_shots.length < _max) OutlinedButton.icon(onPressed: _addShots, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Add screenshot')),
          ]),
          const SizedBox(height: 4),
          Text('Up to $_max. Screenshots are only read, not posted.', style: soft),
          CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, title: const Text('This product and its photos are mine.'), value: _mine, onChanged: (v) => setState(() => _mine = v == true)),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: c.error, fontWeight: FontWeight.w600)))),
          if (_away != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_away!['t']} are posted in ${_away!['n']}, not in the Marketplace.', style: TextStyle(color: c.error, fontWeight: FontWeight.w600)),
                TextButton(onPressed: () => Native.open('${_away!['u']}'), child: Text('Open ${_away!['n']}')),
              ]),
            ),
          FilledButton(
            onPressed: _busy || _left < 1 ? null : _go,
            child: Padding(padding: const EdgeInsets.all(12), child: _busy ? const Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)), SizedBox(width: 12), Flexible(child: Text('Reading your post...'))]) : const Text('Fill in my form')),
          ),
          const SizedBox(height: 8),
          Text(_left < 1 ? 'No imports left this month' : '$_left ${_left == 1 ? 'import' : 'imports'} left this month', textAlign: TextAlign.center, style: soft),
        ]),
      ),
    );
  }
}
