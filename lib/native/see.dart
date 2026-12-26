import 'package:flutter/material.dart';

import 'api.dart';
import 'look.dart';
import 'widgets.dart';

/// Who can see a line of my profile: (value, words, what it means, icon).
const _levels = [('public', 'Public', 'Anyone can see it', Icons.public), ('friends', 'Friends', 'Only your friends', Icons.group_outlined), ('me', 'Only me', 'Hidden from everyone else', Icons.lock_outline)];
(String, String, String, IconData) _level(Object? v) => _levels.firstWhere((x) => x.$1 == '$v', orElse: () => _levels.last);

/// Saves one line ("work"), or all of them ("all"), and puts the answer into the same rows.
Future<bool> _save(BuildContext c, String item, String level, List<Json> rows) async {
  try {
    final j = await GkApi.post('/includes/ajax/users/profile_privacy.php', {'do': 'save', 'item': item, 'level': level});
    if (j['ok'] != true) throw GkError('${j['message'] ?? 'This could not be saved. Please try again.'}');
    for (final n in (j['items'] as List? ?? []).whereType<Map>()) { for (final r in rows) { if (r['k'] == n['k']) r['v'] = n['v']; } }
    return true;
  } catch (e) {
    if (c.mounted) Native.say(c, e);
    return false;
  }
}

/// The small button beside a line of my profile: a picture of who sees it; a tap changes it.
class SeeButton extends StatelessWidget {
  final Json row;
  final VoidCallback changed;
  const SeeButton(this.row, this.changed, {super.key});

  Future<void> _pick(BuildContext context) async {
    final v = await showModalBottomSheet<String>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Who can see this?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      Padding(padding: const EdgeInsets.only(top: 2, bottom: 8), child: Text('${row['name']}', style: TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant))),
      for (final (k, t, s, i) in _levels) ListTile(leading: Icon(i), title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(s), trailing: row['v'] == k ? Icon(Icons.check_circle, color: Theme.of(c).colorScheme.primary) : null, onTap: () => Navigator.pop(c, k)),
      const SizedBox(height: 10),
    ]))));
    if (v == null || v == row['v'] || !context.mounted) return;
    if (await _save(context, '${row['k']}', v, [row])) {
      changed();
      if (context.mounted) Native.say(context, '${row['name']}: ${_level(v).$2}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _level(row['v']);
    return IconButton(tooltip: '${row['name']}: ${l.$2}. Change who can see it', onPressed: () => _pick(context), icon: Icon(l.$4, size: 20, color: row['v'] == 'me' ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.primary));
  }
}

/// All of it on one page, saved at once with every tap.
class SeePage extends StatefulWidget {
  final List<Json> rows;
  const SeePage(this.rows, {super.key});
  @override
  State<SeePage> createState() => _SeePageState();
}

class _SeePageState extends State<SeePage> {
  String _wait = '';

  Future<void> _set(String item, String v) async {
    if (_wait.isNotEmpty) return;
    setState(() => _wait = item);
    await _save(context, item, v, widget.rows);
    if (mounted) setState(() => _wait = '');
  }

  Widget _row(BuildContext context, String k, String name, String? v) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              style: const ButtonStyle(visualDensity: VisualDensity.compact, padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4))),
              segments: [for (final (x, t, _, __) in _levels) ButtonSegment(value: x, label: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1)))],
              selected: {if (v != null) v},
              onSelectionChanged: _wait.isNotEmpty ? null : (s) { if (s.isNotEmpty) _set(k, s.first); },
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final vs = {for (final r in widget.rows) '${r['v']}'};
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Who can see my info'), bottom: _wait.isEmpty ? null : const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2))),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 40), children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text('Choose for each one. It is saved right away.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        Container(decoration: Look.card(context), child: _row(context, 'all', 'Set all at once', vs.length == 1 ? vs.first : null)),
        const SizedBox(height: 12),
        Container(
          decoration: Look.card(context),
          child: Column(children: [for (final (i, r) in widget.rows.indexed) ...[if (i > 0) const Divider(height: 1), _row(context, '${r['k']}', '${r['name']}', '${r['v']}')]]),
        ),
      ]),
    );
  }
}
