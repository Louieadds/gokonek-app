import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'look.dart';

/// Small helpers for the values that come from the website.
List<Json> maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];
Json mapOf(dynamic m) => m is Map ? Map<String, dynamic>.from(m) : {};
List<List> pairs(dynamic l) => [for (final x in (l as List? ?? [])) if (x is List) x];
int whole(dynamic v) => v is num ? v.toInt() : 0;

/// A white card with its parts under each other.
Widget boxed(BuildContext c, List<Widget> l, {Key? key, EdgeInsets pad = const EdgeInsets.all(16)}) => Container(
      key: key,
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      decoration: Look.card(c),
      clipBehavior: Clip.antiAlias,
      child: Material(type: MaterialType.transparency, child: Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l))),
    );
Widget boxTitle(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));
Widget ring([double size = 20]) => SizedBox(width: size, height: size, child: const CircularProgressIndicator(strokeWidth: 2.4));

/// A coloured line that says how something stands.
class SayLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const SayLine(this.icon, this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Look.on(context, color).withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, size: 19, color: Look.on(context, color)), const SizedBox(width: 8), Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: Look.on(context, color))))]),
      );
}

/// Loads one page and shows it, or says why not with one tap to try again.
mixin Loads<T extends StatefulWidget> on State<T> {
  Json? j;
  String? error;
  Future<Json> read();
  void got() {}
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    if (error != null) setState(() => error = null);
    try {
      final x = await read();
      if (x['ok'] != true) throw GkError('${x['error'] ?? 'No connection. Please try again.'}');
      if (mounted) setState(() { j = x; got(); });
    } catch (e) {
      if (mounted) setState(() => error = e is GkError ? e.message : 'No connection. Tap to try again');
    }
  }
  Widget wait() => Center(child: error == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: TextButton(onPressed: load, child: Text(error!, textAlign: TextAlign.center))));
}

/// A form of its own: questions kept in a list, sent as one.
mixin Asks<T extends StatefulWidget> on State<T> {
  final Map<String, Json> asks = {};
  bool sending = false;
  int round = 0;
  void ask(String n, String type, String label, {dynamic v = '', bool req = false, List<List>? opts, int? max, String? hint, String? help, Json more = const {}}) =>
      asks.putIfAbsent(n, () => {'n': n, 'type': type, 'label': label, 'v': v, 'req': req, if (opts != null) 'opts': opts, if (max != null) 'max': max, if (hint != null) 'hint': hint, if (help != null) 'help': help, ...more});
  String val(String n) { final v = asks[n]?['v']; return v is bool ? (v ? '1' : '') : v is List ? '' : '${v ?? ''}'.trim(); }
  Widget q(String n) => Question(asks[n]!, key: ValueKey('$n$round'), changed: () => setState(() {}));
  Future<void> submit(Future<void> Function() f) async {
    if (sending) return;
    FocusScope.of(context).unfocus();
    setState(() => sending = true);
    try { await f(); } catch (e) { if (mounted) Native.say(context, e); }
    if (mounted) setState(() => sending = false);
  }
  /// Marks what is missing; true when everything needed is there.
  bool check(Map<String, String?> why) {
    why.forEach((n, w) => w == null ? asks[n]!.remove('bad') : asks[n]!['bad'] = w);
    final bad = why.values.where((w) => w != null).firstOrNull;
    if (bad != null) { setState(() => round++); Native.say(context, bad); }
    return bad == null;
  }
  Widget save(String label, VoidCallback? f) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 10), child: SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: sending ? null : f, child: sending ? ring() : Text(label)))));
}
