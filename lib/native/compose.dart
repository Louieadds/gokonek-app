import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import 'api.dart';
import 'day.dart' show dayTime, pickTime;
import 'extras.dart';
import 'form.dart';
import 'import.dart';
import 'many.dart';
import 'post.dart';
import 'widgets.dart';

/// What this member may post. Kept on the phone, so the post screen opens at once.
class Setup {
  static Json now = {};
  static Future<Json> load() async {
    if (now.isEmpty) now = await Saved.read('setup') ?? {};
    if (now.isNotEmpty) { _fresh().ignore(); return now; }
    return _fresh();
  }

  static Future<Json> _fresh() async {
    final j = await GkApi.get('setup');
    if (j['ok'] != true) throw GkError('${j['error'] ?? 'No connection. Please try again.'}');
    now = j;
    Saved.write('setup', j);
    return j;
  }
}

/// Write a post: words, photos, a video or a Reel, a poll, a place. Also into a group or as a page.
class ComposePage extends StatefulWidget {
  final String handle, where;
  final int id;
  final List<String> photos;
  final String text;
  final bool pick; // opens the photos at once
  final bool video; // asks for a video at once (Watch)
  const ComposePage({super.key, this.pick = false, this.video = false, this.handle = 'me', this.id = 0, this.where = '', this.photos = const [], this.text = ''});
  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  late final _text = TextEditingController(text: widget.text);
  final _place = TextEditingController();
  late final List<String> _photos = [...widget.photos];
  List<TextEditingController>? _poll;
  String? _video;
  bool _reel = false, _withPlace = false, _busy = false;
  String _privacy = 'public', _doing = '';
  double _done = 0;
  Json _s = Setup.now;
  List<String>? _feel; // [action, value]
  final _title = TextEditingController(); // of a video, for Watch
  int _videoCat = 1;
  Map? _colour;
  DateTime? _at;
  bool _hide = false;

  /// Using GoKonek as a page: a post of your own is then from the page.
  late final Json _as = widget.handle == 'me' ? Native.as.value : const {};
  String get _handle => _as.isEmpty ? widget.handle : 'page';
  int get _where => _as.isEmpty ? widget.id : _as['id'] as int;

  static const _names = {'public': 'Everyone', 'friends': 'Friends', 'me': 'Only me'};
  static const _icons = {'public': Icons.public, 'friends': Icons.group, 'me': Icons.lock};

  @override
  void initState() {
    super.initState();
    if (widget.pick) WidgetsBinding.instance.addPostFrameCallback((_) => _addPhotos());
    Setup.load().then((s) {
      if (!mounted) return;
      final p = [for (final x in (s['privacy'] as List? ?? ['public'])) '$x'];
      setState(() { _s = s; _privacy = p.contains(s['privacy_now']) ? '${s['privacy_now']}' : p.first; });
      if (widget.video) _askVideo();
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _text.dispose();
    _title.dispose();
    _place.dispose();
    for (final t in _poll ?? <TextEditingController>[]) { t.dispose(); }
    super.dispose();
  }

  bool get _empty => _text.text.trim().isEmpty && _feel == null && _photos.isEmpty && _video == null && _place.text.trim().isEmpty;

  Future<void> _addPhotos({bool camera = false}) async {
    final l = camera ? [await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2048, maxHeight: 2048, imageQuality: 88)] : await ImagePicker().pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 88);
    if (mounted) setState(() { _photos.addAll([for (final x in l) if (x != null) x.path]); if (_photos.length > 30) _photos.length = 30; if (_photos.isNotEmpty) { _video = null; _poll = null; } });
  }

  /// From Watch: a video from the phone, a new one, or a Reel.
  Future<void> _askVideo() async {
    if (_s['video'] != true && _s['reel'] != true) return Native.say(context, 'Your account cannot upload videos yet.');
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (_s['video'] == true) ListTile(leading: const Icon(Icons.video_library_outlined), title: const Text('Choose a video'), onTap: () => Navigator.pop(c, 'file')),
      if (_s['video'] == true) ListTile(leading: const Icon(Icons.videocam_outlined), title: const Text('Record a video'), onTap: () => Navigator.pop(c, 'new')),
      if (_s['reel'] == true) ListTile(leading: const Icon(Icons.slow_motion_video), title: const Text('Upload a Reel'), onTap: () => Navigator.pop(c, 'reel')),
      const SizedBox(height: 10),
    ])));
    if (v != null && mounted) await _addVideo(v == 'reel', camera: v == 'new');
  }

  Future<void> _addVideo(bool reel, {bool camera = false}) async {
    final x = await ImagePicker().pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery, maxDuration: reel && (_s['reel_max'] as int? ?? 0) > 0 ? Duration(seconds: _s['reel_max'] as int) : null);
    if (x != null && mounted) setState(() { _video = x.path; _reel = reel; _photos.clear(); _poll = null; });
  }

  static List<Map> _pairsOf(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) x];
  static List<List> _pairs(dynamic l) => [for (final x in (l as List? ?? [])) if (x is List) x];

  Future<void> _feeling() async {
    final all = _pairs(_s['feelings']);
    final a = await chooseOne(context, 'What are you doing?', [for (final x in all) [x[0], x[1]]], _feel?[0] ?? '');
    if (a == null || !mounted) return;
    final v = a == 'Feeling' ? await chooseOne(context, 'How are you feeling?', _pairs(_s['moods']), '') : await askText(context, '${all.firstWhere((x) => x[0] == a)[2]}', lines: 1, max: 80, button: 'Add');
    if (v != null && v.isNotEmpty && mounted) setState(() => _feel = [a, v]);
  }

  Future<void> _tag() async {
    final l = await Native.push<List<Json>>(const PickPeople(title: 'Tag people', button: 'Tag'));
    if (l == null || !mounted) return;
    setState(() => _text.text = '${_text.text.trimRight()} ${[for (final p in l) if ('${p['user'] ?? ''}'.isNotEmpty) '[${p['user']}]'].join(' ')}'.trim());
  }

  Future<void> _publish() async {
    if (_busy || (_empty && _poll == null)) return;
    final poll = [for (final t in _poll ?? <TextEditingController>[]) if (t.text.trim().isNotEmpty) t.text.trim()];
    if (_poll != null && (poll.length < 2 || _text.text.trim().isEmpty)) return Native.say(context, 'A poll needs a question and at least two answers.');
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _done = 0; });
    try {
      final photos = <String, dynamic>{};
      for (final (i, p) in _photos.indexed) {
        setState(() => _doing = 'Sending photo ${i + 1} of ${_photos.length}…');
        final src = await GkApi.upload(p, p.split('/').last, handle: 'publisher', onProgress: (d) { if (mounted) setState(() => _done = (i + d) / _photos.length); });
        photos['$i'] = {'source': src, 'blur': '0'};
      }
      String? video;
      if (_video != null) {
        setState(() => _doing = 'Sending the video…');
        video = await GkApi.upload(_video!, _video!.split('/').last, type: _reel ? 'reel' : 'video', handle: 'publisher', onProgress: (d) { if (mounted) setState(() => _done = d); });
      }
      if (mounted) setState(() { _doing = 'Publishing…'; _done = 0; });
      const no = 'false';
      final a = await GkApi.post('/includes/ajax/posts/post.php', {
        'handle': _handle, if (_where > 0) 'id': '$_where',
        'message': _text.text.trim(), 'privacy': _handle == 'page' ? 'public' : _privacy, 'album': '', 'feeling_action': _feel?[0] ?? '', 'feeling_value': _feel?[1] ?? '', if (_colour != null && photos.isEmpty && video == null && poll.isEmpty) 'colored_pattern': '${_colour!['id']}', 'location': _withPlace ? _place.text.trim() : '',
        if (photos.isNotEmpty) 'photos': jsonEncode(photos),
        if (video != null) (_reel ? 'reel' : 'video'): jsonEncode({'source': video}),
        if (video != null) (_reel ? 'reel_thumbnail' : 'video_thumbnail'): '',
        if (video != null && !_reel) ...{'video_category': '$_videoCat', 'video_title': _title.text.trim()},
        if (poll.isNotEmpty) 'poll_options': jsonEncode(poll),
        'is_anonymous': _hide ? 'true' : no, 'is_schedule': _at == null ? no : 'true', 'schedule_date': _at == null ? '' : _at!.toUtc().toIso8601String().substring(0, 19).replaceFirst('T', ' '), 'for_adult': no, 'tips_enabled': no, 'for_subscriptions': no, 'subscriptions_image': '',
        'is_paid': no, 'is_paid_locked': no, 'post_price': '', 'paid_text': '', 'paid_image': '', 'is_collaborative': no, 'collaborative_users': '', 'collaborative_percent': '',
      });
      if (!mounted) return;
      Native.say(context, _at != null ? 'Scheduled for ${dayTime(_at!)}' : a['approval'] == true ? 'Sent. It shows after it is approved.' : a['processing'] == true ? 'Posted. The video shows when it is ready.' : 'Posted');
      Navigator.of(context).pop(true);
      return;
    } catch (e) {
      if (mounted) Native.say(context, e); // everything stays on the screen, so it can be sent again
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final allowed = [for (final x in (_s['privacy'] as List? ?? ['public'])) '$x'];
    Widget tool(IconData i, String l, VoidCallback f) => ListTile(dense: true, leading: Icon(i, color: c.primary), title: Text(l, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), onTap: _busy ? null : f);
    return PopScope(
      canPop: _empty && !_busy,
      onPopInvokedWithResult: (did, _) async {
        if (did || _busy) return;
        final yes = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Discard this post?'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep writing')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Discard'))]));
        if (yes == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.where.isNotEmpty ? widget.where : _as.isNotEmpty ? 'Post as ${_as['name']}' : 'New post', maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [Padding(padding: const EdgeInsets.only(right: 10), child: ListenableBuilder(listenable: _text, builder: (_, __) => FilledButton(onPressed: _busy || (_empty && _poll == null) ? null : _publish, child: Text(_at == null ? 'Post' : 'Schedule'))))],
        ),
        body: Column(children: [
          if (_busy) ...[LinearProgressIndicator(value: _done > 0 && _done < 1 ? _done : null), Padding(padding: const EdgeInsets.all(8), child: Text(_doing))],
          Expanded(
            child: AbsorbPointer(
              absorbing: _busy,
              child: ListView(padding: const EdgeInsets.all(14), children: [
                Row(children: [
                  Avatar('${_s['avatar'] ?? ''}', 22),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_s['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                    if (_handle == 'me')
                      InkWell(
                        onTap: allowed.length < 2 ? null : () async { final v = await chooseOne(context, 'Who can see this?', [for (final p in allowed) [p, _names[p] ?? p]], _privacy); if (v != null) setState(() => _privacy = v); },
                        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(_icons[_privacy] ?? Icons.public, size: 15), const SizedBox(width: 4), Text(_names[_privacy] ?? _privacy), if (allowed.length > 1) const Icon(Icons.arrow_drop_down, size: 18)])),
                      ),
                  ])),
                ]),
                if (_feel != null) Align(alignment: Alignment.centerLeft, child: InputChip(label: Text('${_feel![0]} ${_feel![1]}'), onDeleted: () => setState(() => _feel = null))),
                if (_colour != null && _photos.isEmpty && _video == null && _poll == null) ListenableBuilder(listenable: _text, builder: (_, __) => Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(14), child: ColorCard(_colour!, _text.text.trim().isEmpty ? 'Type something' : _text.text.trim())))),
                TextField(controller: _text, autofocus: widget.photos.isEmpty && !widget.pick, minLines: 4, maxLines: null, textCapitalization: TextCapitalization.sentences, style: const TextStyle(fontSize: 18, height: 1.35), decoration: InputDecoration(border: InputBorder.none, hintText: _poll != null ? 'Ask a question…' : "What's on your mind?")),
                if (_pairsOf(_s['colors']).isNotEmpty && _photos.isEmpty && _video == null && _poll == null)
                  SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal, children: [
                    IconButton(tooltip: 'No background', icon: Icon(Icons.format_color_reset_outlined, color: _colour == null ? c.primary : null), onPressed: () => setState(() => _colour = null)),
                    for (final k in _pairsOf(_s['colors'])) Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4), child: InkWell(onTap: () => setState(() => _colour = k), child: Semantics(label: 'Background', button: true, child: Container(width: 36, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(width: 2.5, color: _colour?['id'] == k['id'] ? c.primary : Colors.transparent)), child: OverflowBox(minHeight: 36, maxHeight: 36, child: ColorDot(k)))))),
                  ])),
                if (_photos.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (i, p) in _photos.indexed)
                      Stack(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: localPic(p, width: 104, height: 104)),
                        Positioned(right: 2, top: 2, child: IconButton.filled(tooltip: 'Remove photo', visualDensity: VisualDensity.compact, iconSize: 16, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setState(() => _photos.removeAt(i)), icon: const Icon(Icons.close))),
                      ]),
                  ]),
                if (_video != null) ListTile(shape: RoundedRectangleBorder(side: BorderSide(color: c.outlineVariant), borderRadius: BorderRadius.circular(12)), leading: Icon(_reel ? Icons.slow_motion_video : Icons.videocam), title: Text(_reel ? 'Reel ready' : 'Video ready'), trailing: IconButton(tooltip: 'Remove video', icon: const Icon(Icons.close), onPressed: () => setState(() => _video = null))),
                if (_video != null && !_reel) ...[
                  Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _title, maxLength: 120, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Title of the video (optional)', counterText: ''))),
                  if (_pairsOf(_s['video_cats']).isNotEmpty) ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.category_outlined), title: const Text('Category'), subtitle: Text('${_pairsOf(_s['video_cats']).where((x) => x['id'] == _videoCat).firstOrNull?['name'] ?? 'General'}'), trailing: const Icon(Icons.expand_more), onTap: () async {
                    final v = await chooseOne(context, 'Category', [for (final x in _pairsOf(_s['video_cats'])) ['${x['id']}', '${x['name']}']], '$_videoCat');
                    if (v != null && mounted) setState(() => _videoCat = int.tryParse(v) ?? 1);
                  }),
                ],
                if (_poll != null) ...[
                  for (final (i, t) in _poll!.indexed) Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: t, maxLength: 200, decoration: InputDecoration(counterText: '', border: const OutlineInputBorder(), labelText: 'Answer ${i + 1}'))),
                  Row(children: [if (_poll!.length < 10) TextButton.icon(onPressed: () => setState(() => _poll!.add(TextEditingController())), icon: const Icon(Icons.add), label: const Text('Add an answer')), TextButton(onPressed: () => setState(() => _poll = null), child: const Text('Remove poll'))]),
                ],
                if (_withPlace) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: _place, decoration: InputDecoration(border: const OutlineInputBorder(), labelText: 'Place', prefixIcon: const Icon(Icons.place_outlined), suffixIcon: IconButton(tooltip: 'Remove place', icon: const Icon(Icons.close), onPressed: () => setState(() { _withPlace = false; _place.clear(); }))))),
                const Divider(height: 28),
                if (_s['photos'] != false) tool(Icons.photo_library_outlined, 'Photos', _addPhotos),
                if (_s['photos'] != false) tool(Icons.photo_camera_outlined, 'Take a photo', () => _addPhotos(camera: true)),
                if (_s['video'] == true) tool(Icons.videocam_outlined, 'Video', () => _addVideo(false)),
                if (_s['reel'] == true) tool(Icons.slow_motion_video, 'Reel${(_s['reel_max'] as int? ?? 0) > 0 ? ' (up to ${_s['reel_max']} seconds)' : ''}', () => _addVideo(true)),
                if (_s['poll'] == true && _poll == null && _photos.isEmpty && _video == null) tool(Icons.poll_outlined, 'Poll', () => setState(() => _poll = [TextEditingController(), TextEditingController()])),
                tool(Icons.emoji_emotions_outlined, 'Emoji', () => pickEmoji(context, _text)),
                if (_pairs(_s['feelings']).isNotEmpty) tool(Icons.mood, 'Feeling or activity', _feeling),
                tool(Icons.person_add_alt, 'Tag people', _tag),
                if (_s['schedule'] == true) tool(Icons.schedule, _at == null ? 'Post it later' : 'Scheduled: ${dayTime(_at!)} (tap to post now)', () async { if (_at != null) return setState(() => _at = null); final t = await pickTime(context, days: 60); if (t != null && mounted) setState(() => _at = t); }),
                if (_s['anonymous'] == true && _handle == 'me') SwitchListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16), secondary: Icon(Icons.visibility_off_outlined, color: c.primary), title: const Text('Hide my name', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), value: _hide, onChanged: (v) => setState(() => _hide = v)),
                if (_s['place'] == true && !_withPlace) tool(Icons.place_outlined, 'Place', () => setState(() => _withPlace = true)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Sell something in the Marketplace. The category decides which details are asked, like on the website.
class SellPage extends StatefulWidget {
  final Json? draft; // from Import Many
  const SellPage({super.key, this.draft});
  @override
  State<SellPage> createState() => _SellPageState();
}

class _SellPageState extends State<SellPage> {
  Json _s = {}, _guide = {};
  int _cat = 0;
  String? _error;
  bool _busy = false;
  final List<String> _photos = [];
  List<Json> _specs = [];
  int _round = 0, _left = -1; // imports left today, -1 = no import for this member
  List<String>? _note; // what to do after an import
  late final List<Json> _main = [
    {'n': 'name', 'type': 'text', 'label': 'What are you selling?', 'req': true, 'max': 120, 'v': ''},
    {'n': 'price', 'type': 'number', 'label': 'Price (₱)', 'req': true, 'v': ''},
    {'n': 'quantity', 'type': 'number', 'label': 'How many do you have?', 'req': true, 'v': '1'},
    {'n': 'status', 'type': 'pick', 'label': 'Condition', 'req': true, 'v': '', 'opts': [['new', 'New'], ['old', 'Used']]},
    {'n': 'location', 'type': 'text', 'label': 'Location', 'v': ''},
    {'n': 'message', 'type': 'long', 'label': 'Description', 'v': ''},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await Setup.load();
      if (!mounted) return;
      if (s['sell'] != true) { setState(() => _error = 'Your account cannot sell yet. Get verified in Settings, then try again.'); return; }
      setState(() => _s = s);
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Tap to try again');
      return;
    }
    try {
      final i = await GkApi.importInfo();
      if (mounted && i['on'] == true) setState(() => _left = i['left'] as int? ?? 0);
    } catch (_) {} // the form works without it
    if (widget.draft != null && _cat == 0 && _note == null && mounted) await _fill(widget.draft!);
  }

  Future<void> _import() async {
    final d = await Native.push<Json>(ImportPage(left: _left));
    if (d == null || !mounted) return;
    if (_left > 0) _left--;
    await _fill(d);
  }

  Future<void> _fill(Json d) async {
    String v(String k) => '${d[k] ?? ''}'.trim();
    final set = {'name': v('name'), 'price': v('price'), 'quantity': d['quantity'] is int && (d['quantity'] as int) > 0 ? v('quantity') : '1', 'status': v('status'), 'location': v('location'), 'message': v('text')};
    setState(() {
      for (final f in _main) { f['v'] = set[f['n']]; f.remove('bad'); }
      _cat = 0; _guide = {}; _specs = []; _note = null; _round++;
    });
    final cat = d['cat'] is int ? d['cat'] as int : 0, specs = d['specs'] is Map ? d['specs'] as Map : const {};
    if (cat > 0) await _setCat(cat, specs);
    if (!mounted) return;
    final tags = _tags(specs), m = _main.firstWhere((f) => f['n'] == 'message');
    final need = [if (_cat == 0) 'Category', for (final f in [..._main, ..._specs]) if (f['req'] == true && (f['n'] != 'status' || _guide['cond'] != false) && (f['v'] is List ? (f['v'] as List).isEmpty : '${f['v']}'.trim().isEmpty)) '${f['label']}'];
    final urls = [for (final u in (d['photos'] as List? ?? [])) '$u'];
    setState(() {
      if (tags.isNotEmpty) m['v'] = '${m['v']}\n\n$tags'.trim();
      _note = [
        if (d['several'] == true) 'This post has several products. Only the first one was filled in. For the others, use Import Many.',
        if (need.isNotEmpty) 'Not in your post, please fill in: ${need.join(', ')}.',
        if (urls.isEmpty && _photos.isEmpty) 'Add your photos.',
        'Check everything before you publish.',
      ];
      _round++;
    });
    var got = 0;
    for (final u in urls) {
      final p = await GkApi.importPhoto(u);
      if (!mounted) return;
      if (p != null && _photos.length < (_s['max_photos'] as int? ?? 10)) { got++; setState(() => _photos.add(p)); }
    }
    if (urls.isNotEmpty && got == 0) setState(() => _note = ['The photos could not be copied from the link. Please add them yourself.', ...?_note]);
  }

  /// A few hashtags so buyers can find it, like the website's own form: the product, its category, the town.
  String _tags(Map specs) {
    final o = <String>[];
    void add(String s) { final t = s.replaceAll(RegExp(r'\(.*?\)'), ' ').split(RegExp(r'[^A-Za-z0-9]+')).where((w) => w.isNotEmpty).take(3).map((w) => w[0].toUpperCase() + w.substring(1)).join(); if (t.length > 2 && t.length <= 28 && !RegExp(r'^\d+$').hasMatch(t) && !o.any((x) => x.toLowerCase() == t.toLowerCase())) o.add(t); }
    for (final e in specs.entries) { if (o.length < 3 && RegExp(r'item|brand|species|variety|plant name|animal|product|crop|food name|tool|machine', caseSensitive: false).hasMatch('${e.key}') && !RegExp('^(no brand|none|other)', caseSensitive: false).hasMatch('${e.value}')) add('${e.value}'); }
    if (_cat > 0) add('${_cats.where((x) => x['id'] == _cat).firstOrNull?['name'] ?? ''}'.split(RegExp(r' & |, ')).first);
    add('${_main.firstWhere((f) => f['n'] == 'location')['v']}'.split(',').first.replaceAll(RegExp(r'\b(city|municipality|of)\b', caseSensitive: false), ' '));
    add('ForSalePH');
    return o.map((t) => '#$t').join(' ');
  }

  List<Json> get _cats => [for (final x in (_s['cats'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
  String _path(int id) { final m = {for (final x in _cats) x['id']: x}; final o = <String>[]; for (var k = 0; k < 6 && m[id] != null; k++) { o.insert(0, '${m[id]!['name']}'); id = m[id]!['up'] as int; } return o.join(' › '); }

  Future<void> _pickCat() async {
    final id = await Native.push<int>(_CategoryPage(_cats));
    if (id == null || !mounted) return;
    await _setCat(id);
  }

  /// The category decides the questions. [answers] (label: answer) come from an import.
  Future<void> _setCat(int id, [Map answers = const {}]) async {
    setState(() { _cat = id; _guide = {}; _specs = []; });
    try {
      final g = await GkApi.get('guide', {'cat': '$id'});
      if (!mounted || _cat != id || g['ok'] != true) return;
      setState(() {
        _guide = g;
        _specs = [for (final f in (g['fields'] as List? ?? []).whereType<Map>()) {'n': f['k'], 'label': f['label'], 'req': f['req'], 'unit': '${f['unit']}'.isEmpty ? null : f['unit'], 'help': '${f['hint']}'.isEmpty ? null : f['hint'], 'type': switch (f['type']) { 'select' || 'suggest' => 'suggest', 'multi' => 'many', 'number' => 'number', _ => 'text' }, 'v': f['type'] == 'multi' ? <dynamic>[] : '', 'opts': [for (final o in (f['opts'] as List? ?? [])) ['$o', '$o']]}];
        for (final f in _specs) {
          final a = '${answers[f['label']] ?? ''}'.trim();
          if (a.isEmpty) continue;
          if (f['type'] == 'many') {
            final l = a.split('; ');
            f['v'] = <dynamic>[...l];
            for (final x in l) { if (!(f['opts'] as List).any((o) => (o as List)[0] == x)) (f['opts'] as List).add([x, x]); }
          } else {
            f['v'] = f['type'] == 'number' ? a.replaceAll(RegExp(r'[^0-9.]'), '') : a;
          }
        }
      });
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
  }

  Future<void> _publish() async {
    final all = [..._main.where((f) => f['n'] != 'status' || _guide['cond'] != false), ..._specs];
    var bad = false;
    for (final f in all) { f.remove('bad'); final v = f['v']; if (f['req'] == true && (v is List ? v.isEmpty : '$v'.trim().isEmpty)) { f['bad'] = 'Please fill this in'; bad = true; } }
    if (bad) { setState(() => _round++); return Native.say(context, 'Some answers are missing.'); }
    setState(() => _busy = true);
    try {
      final photos = <String, dynamic>{};
      for (final (i, p) in _photos.indexed) { photos['$i'] = {'source': await GkApi.upload(p, p.split('/').last, handle: 'publisher-mini'), 'blur': '0'}; }
      final m = {for (final f in _main) '${f['n']}': '${f['v']}'.trim()};
      final specs = [for (final f in _specs) if (f['v'] is List ? (f['v'] as List).isNotEmpty : '${f['v']}'.trim().isNotEmpty) {'label': f['label'], 'value': f['v'] is List ? (f['v'] as List).join('; ') : '${f['v']}'.trim()}];
      final a = await GkApi.post('/includes/ajax/posts/product.php', {
        'do': 'publish', 'message': m['message']!, if (photos.isNotEmpty) 'photos': jsonEncode(photos),
        'product': jsonEncode({'name': m['name'], 'price': m['price'], 'quantity': m['quantity'], 'status': _guide['cond'] == false ? 'new' : m['status'], 'location': m['location'], 'message': m['message'], 'category': '$_cat', 'custom_fields_json': jsonEncode(specs), 'gkm': '1', 'is_digital': 0, 'product_url': '', 'product_file': ''}),
      });
      if (!mounted) return;
      Native.say(context, 'Your product is posted');
      final id = int.tryParse(RegExp(r'/posts/(\d+)').firstMatch('${a['go'] ?? ''}')?.group(1) ?? '');
      Navigator.of(context).pop(true);
      if (widget.draft?['id'] is int) { GkApi.draftOff(widget.draft!['id'] as int).catchError((_) {}); return; } // back to the other drafts
      if (id != null) Native.push(PostPage(id: id));
      return;
    } catch (e) {
      if (mounted) Native.say(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, max = _s['max_photos'] as int? ?? 10;
    return Scaffold(
      appBar: AppBar(title: const Text('Sell something')),
      body: _s.isEmpty
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!)))
          : AbsorbPointer(
              absorbing: _busy,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if ('${_s['fee'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Posting a product costs ₱${_s['fee']} from your wallet.', style: TextStyle(color: c.error, fontWeight: FontWeight.w600))),
                if (_left >= 0)
                  Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    clipBehavior: Clip.antiAlias,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ListTile(leading: Icon(Icons.auto_fix_high, color: c.primary), title: const Text('Import Listing', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Already posted it on Facebook, Carousell or your website? Copy it here.'), trailing: const Icon(Icons.chevron_right), onTap: _import),
                      if (widget.draft == null) ListTile(leading: Icon(Icons.library_add_outlined, color: c.primary), title: const Text('Import Many', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Turn screenshots or a long text into many drafts.'), trailing: const Icon(Icons.chevron_right), onTap: () => Native.push(const ManyPage())),
                      if (_note != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Icon(Icons.check_circle, size: 18, color: c.primary), const SizedBox(width: 8), const Expanded(child: Text('Your form is filled in.', style: TextStyle(fontWeight: FontWeight.w700)))]),
                            for (final n in _note!) Padding(padding: const EdgeInsets.only(top: 4), child: Text(n)),
                          ]),
                        ),
                    ]),
                  ),
                SizedBox(
                  height: 104,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    if (_photos.length < max)
                      Padding(padding: const EdgeInsets.only(right: 8), child: OutlinedButton(onPressed: () async {
                        final l = await ImagePicker().pickMultiImage(maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
                        if (mounted) setState(() { _photos.addAll(l.map((x) => x.path)); if (_photos.length > max) _photos.length = max; });
                      }, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.add_a_photo_outlined), Text('${_photos.length}/$max')]))),
                    for (final (i, p) in _photos.indexed)
                      Padding(padding: const EdgeInsets.only(right: 8), child: Stack(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: localPic(p, width: 104, height: 104)),
                        Positioned(right: 2, top: 2, child: IconButton.filled(tooltip: 'Remove photo', visualDensity: VisualDensity.compact, iconSize: 16, style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white), onPressed: () => setState(() => _photos.removeAt(i)), icon: const Icon(Icons.close))),
                      ])),
                  ]),
                ),
                if ('${_guide['photos'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Good photos: ${_guide['photos']}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))),
                const SizedBox(height: 14),
                InkWell(onTap: _pickCat, child: InputDecorator(decoration: const InputDecoration(labelText: 'Category *', border: OutlineInputBorder(), suffixIcon: Icon(Icons.chevron_right)), isEmpty: _cat == 0, child: Text(_cat == 0 ? '' : _path(_cat)))),
                const SizedBox(height: 14),
                if (_cat > 0) ...[
                  if ('${_guide['note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('${_guide['note']}')),
                  for (final f in _main) if (f['n'] != 'status' || _guide['cond'] != false) Question(f, key: ValueKey('${f['n']}$_round')),
                  if (_specs.isNotEmpty) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Details', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                  for (final f in _specs) Question(f, key: ValueKey('$_cat${f['n']}$_round')),
                  FilledButton(onPressed: _busy ? null : _publish, child: Padding(padding: const EdgeInsets.all(12), child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Text('Publish'))),
                ],
              ]),
            ),
    );
  }
}

class _CategoryPage extends StatefulWidget {
  final List<Json> all;
  const _CategoryPage(this.all);
  @override
  State<_CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<_CategoryPage> {
  int _in = 0;
  String _q = '';
  late final _names = {for (final x in widget.all) x['id']: '${x['name']}'};
  late final _up = {for (final x in widget.all) x['id']: x['up'] as int};
  late final _parents = widget.all.map((x) => x['up']).toSet();

  @override
  Widget build(BuildContext context) {
    final l = _q.isEmpty ? widget.all.where((x) => x['up'] == _in).toList() : widget.all.where((x) => '${x['name']}'.toLowerCase().contains(_q)).take(80).toList();
    return PopScope(
      canPop: _in == 0,
      onPopInvokedWithResult: (did, _) { if (!did) setState(() => _in = _up[_in] ?? 0); },
      child: Scaffold(
        appBar: AppBar(title: Text(_in == 0 ? 'Category' : _names[_in] ?? '')),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: TextField(onChanged: (v) => setState(() => _q = v.trim().toLowerCase()), decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search categories', border: OutlineInputBorder()))),
          Expanded(
            child: ListView(children: [
              if (_in > 0 && _q.isEmpty) ListTile(title: Text('All in ${_names[_in]}'), onTap: () => Navigator.pop(context, _in)),
              for (final x in l)
                ListTile(
                  title: Text('${x['name']}'),
                  subtitle: _q.isNotEmpty && (x['up'] as int) > 0 ? Text(_names[x['up']] ?? '') : null,
                  trailing: _parents.contains(x['id']) ? const Icon(Icons.chevron_right) : null,
                  onTap: () => _parents.contains(x['id']) ? setState(() { _in = x['id'] as int; _q = ''; }) : Navigator.pop(context, x['id'] as int),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
