import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import 'api.dart';
import 'widgets.dart';

/// A picture that is still on the phone.
Widget localPic(String path, {double? width, double? height, BoxFit fit = BoxFit.cover}) => kIsWeb
    ? Image.network(path, width: width, height: height, fit: fit, errorBuilder: (_, __, ___) => SizedBox(width: width, height: height))
    : Image.file(File(path), width: width, height: height, fit: fit, cacheWidth: width == null ? 1080 : (width * 3).round());

Future<bool> sure(BuildContext context, String title, String yes, {String? text}) async =>
    await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: Text(title), content: text == null ? null : Text(text), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(yes))])) == true;

Future<String?> askText(BuildContext context, String title, {String text = '', String button = 'Save', int lines = 3, int? max, String? hint}) {
  final t = TextEditingController(text: text);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(controller: t, autofocus: true, minLines: lines > 1 ? 2 : 1, maxLines: lines > 1 ? 8 : 1, maxLength: max, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: hint)),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: Text(button))],
    ),
  );
}

const _emojis = '😀 😁 😂 🤣 😊 😇 🙂 😉 😍 🥰 😘 😋 😜 🤪 🤗 🤭 🤔 😐 🙄 😏 😴 😷 🤒 🥵 🥶 🤯 😎 🥳 😮 😢 😭 😱 😡 🤬 😈 💀 🤡 👻 👍 👎 👏 🙌 🙏 🤝 💪 👌 ✌️ 🤞 🤙 👋 👀 ❤️ 🧡 💛 💚 💙 💜 🖤 💔 💕 💯 🔥 ✨ 🎉 🎂 🎁 🎶 ⭐ ☀️ 🌧️ 🌈 🌹 🌱 🐶 🐱 🐔 ☕ 🍺 🍕 🍔 🍚 🍗 🍎 ⚽ 🏀 🎮 🚗 🏍️ ✈️ 🏠 💻 📱 💰 🛒 📍 ⏰ ✅ ❌ ❓ ❗';

/// Emoji put into the text where the cursor is. Stays open for more than one.
Future<void> pickEmoji(BuildContext context, TextEditingController t) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: 270,
          child: GridView.extent(
            maxCrossAxisExtent: 52,
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            children: [
              for (final e in _emojis.split(' '))
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    final s = t.text, at = t.selection.isValid ? t.selection : TextSelection.collapsed(offset: s.length);
                    t.value = TextEditingValue(text: s.replaceRange(at.start, at.end, e), selection: TextSelection.collapsed(offset: at.start + e.length));
                  },
                  child: Center(child: Text(e, style: const TextStyle(fontSize: 27))),
                ),
            ],
          ),
        ),
      ),
    );

/// Records a voice message. Answers the file, or null when it was thrown away.
Future<String?> recordVoice(BuildContext context) => showModalBottomSheet<String>(context: context, useRootNavigator: true, isDismissible: false, enableDrag: false, builder: (_) => const _Voice());

class _Voice extends StatefulWidget {
  const _Voice();
  @override
  State<_Voice> createState() => _VoiceState();
}

class _VoiceState extends State<_Voice> {
  static const _max = 120;
  AudioRecorder? _r;
  Timer? _tick;
  int _s = 0;
  String? _error, _path;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (GkApi.sample == null) {
      try {
        final r = _r = AudioRecorder();
        if (!await r.hasPermission()) { if (mounted) setState(() => _error = 'Allow the microphone for this app in the phone settings, then try again.'); return; }
        if (!mounted) return;
        _path = kIsWeb ? 'voice.wav' : '${Directory.systemTemp.path}/voice${DateTime.now().millisecondsSinceEpoch}.wav';
        await r.start(const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1), path: _path!);
      } catch (_) {
        if (mounted) setState(() => _error = 'The microphone could not start.');
        return;
      }
    }
    _tick = Timer.periodic(const Duration(seconds: 1), (_) { if (!mounted) return; setState(() => _s++); if (_s >= _max) _finish(true); });
    if (mounted) setState(() {});
  }

  Future<void> _finish(bool send) async {
    if (_done) return;
    _done = true;
    _tick?.cancel();
    String? p;
    try { p = GkApi.sample != null ? 'voice.wav' : await _r?.stop(); } catch (_) {}
    if (mounted) Navigator.of(context).pop(send ? p : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _r?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _error != null
              ? Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))])
              : Row(children: [
                  IconButton(tooltip: 'Delete recording', icon: const Icon(Icons.delete_outline), onPressed: () => _finish(false)),
                  const SizedBox(width: 6),
                  const Icon(Icons.fiber_manual_record, color: Colors.red, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Recording  ${_s ~/ 60}:${'${_s % 60}'.padLeft(2, '0')}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  FilledButton.icon(onPressed: _s < 1 ? null : () => _finish(true), icon: const Icon(Icons.send), label: const Text('Send')),
                ]),
        ),
      );
}

/// Who reacted, and with what.
class WhoPage extends StatefulWidget {
  final String type; // post | comment
  final int id;
  const WhoPage(this.type, this.id, {super.key});
  @override
  State<WhoPage> createState() => _WhoPageState();
}

class _WhoPageState extends State<WhoPage> {
  late final _data = Paged('who', query: {'t': widget.type, 'id': '${widget.id}'});
  @override
  void initState() { super.initState(); _data.start(); }
  @override
  void dispose() { _data.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reactions')),
        body: PagedList(_data, empty: 'No reactions yet', item: (_, x, __) => ListTile(
          leading: SizedBox(width: 52, child: Stack(children: [Avatar('${x['image']}', 22), Positioned(right: 0, bottom: 0, child: Text(reactions['${x['reaction']}'] ?? '👍', style: const TextStyle(fontSize: 18)))])),
          title: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${x['sub']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => Native.open('${x['url']}'),
        )),
      );
}

/// Choose members from the friends list. Answers [id, name] of each.
class PickPeople extends StatefulWidget {
  final String title, button;
  final int least;
  const PickPeople({super.key, required this.title, required this.button, this.least = 1});
  @override
  State<PickPeople> createState() => _PickPeopleState();
}

class _PickPeopleState extends State<PickPeople> {
  final _on = <int, Json>{};
  List<Json> _list = [];
  bool _busy = true, _failed = false;
  Timer? _wait;
  int _run = 0;

  @override
  void initState() { super.initState(); _load(''); }
  @override
  void dispose() { _wait?.cancel(); super.dispose(); }

  Future<void> _load(String q) async {
    final run = ++_run;
    setState(() { _busy = true; _failed = false; });
    try {
      final j = await GkApi.read('/content/plugins/gk-chat-plus/ajax.php', {'do': 'friends', 'q': q});
      if (!mounted || run != _run) return;
      _list = [for (final x in (j['list'] as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
    } catch (_) {
      if (!mounted || run != _run) return;
      _failed = true;
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: [Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton(onPressed: _on.length < widget.least ? null : () => Navigator.of(context).pop(_on.values.toList()), child: Text(_on.isEmpty ? widget.button : '${widget.button} (${_on.length})')))]),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 8), child: TextField(decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search your friends', border: OutlineInputBorder()), onChanged: (v) { _wait?.cancel(); _wait = Timer(const Duration(milliseconds: 350), () => _load(v.trim())); })),
          if (_on.isNotEmpty) SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [for (final p in _on.values) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: InputChip(label: Text('${p['name']}'), onDeleted: () => setState(() => _on.remove(p['id']))))])),
          Expanded(
            child: _busy && _list.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _failed ? Center(child: TextButton(onPressed: () => _load(''), child: const Text('Tap to try again')))
                : _list.isEmpty ? const Center(child: Text('No friends found'))
                : ListView.builder(itemCount: _list.length, itemBuilder: (_, i) { final p = _list[i], id = p['id'] as int; return CheckboxListTile(value: _on.containsKey(id), secondary: Avatar('${p['pic']}', 20), title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis), onChanged: (v) => setState(() => v == true ? _on[id] = p : _on.remove(id))); }),
          ),
        ]),
      );
}
