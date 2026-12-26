import 'package:flutter/material.dart';

import 'api.dart';
import 'widgets.dart';

/// Joins a group the way the website does: the rules first, then the admin's questions, then the tick to agree.
/// Answers the new state ('in' or 'asked'), or null when the member changed their mind.
Future<String?> joinGroup(BuildContext context, int id) async {
  final r = await GkApi.get('group_rules', {'id': '$id'});
  if (r['ok'] != true) throw GkError('${r['error'] ?? 'This group is not available.'}');
  final open = r['privacy'] == 'public';
  if (r['join'] != true) { // already in, or one of its admins: nothing to agree to
    await GkApi.connect('group-join', id);
    return open ? 'in' : 'asked';
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(context: context, useRootNavigator: true, isScrollControlled: true, showDragHandle: true, useSafeArea: true, builder: (_) => JoinSheet(id, r));
}

class JoinSheet extends StatefulWidget {
  final int id;
  final Json group;
  const JoinSheet(this.id, this.group, {super.key});
  @override
  State<JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<JoinSheet> {
  late final _rules = [for (final x in widget.group['rules'] as List? ?? []) '$x'];
  late final _asks = [for (final x in widget.group['questions'] as List? ?? []) '$x'];
  late final _t = [for (final _ in _asks) TextEditingController()];
  bool _agree = false, _busy = false;
  String _error = '';

  bool get _open => widget.group['privacy'] == 'public';

  @override
  void dispose() {
    for (final t in _t) { t.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    if (_t.any((t) => t.text.trim().length < 2)) { setState(() => _error = 'Please answer all the questions.'); return; }
    setState(() { _busy = true; _error = ''; });
    try {
      final r = await GkApi.post('/includes/ajax/modules/gk-group.php?do=agree&id=${widget.id}', {'agree': '1', 'app': '1', for (final (i, t) in _t.indexed) 'answers[$i]': t.text.trim()});
      if (mounted) Navigator.pop(context, '${r['state'] ?? (_open ? 'in' : 'asked')}');
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = e is GkError ? e.message : 'No connection. Please try again.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    const head = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Join ${widget.group['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                const Text('Please read the group rules first', style: head),
                const SizedBox(height: 10),
                for (final (i, x) in _rules.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 11),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(radius: 13, backgroundColor: c.primary.withValues(alpha: .14), child: Text('${i + 1}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.primary))),
                      const SizedBox(width: 11),
                      Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(x))),
                    ]),
                  ),
                if (_asks.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Questions from the group admin', style: head),
                  Text('Only the group admins see your answers.', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  for (final (i, x) in _asks.indexed) ...[
                    const SizedBox(height: 14),
                    Text(x, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(controller: _t[i], enabled: !_busy, minLines: 2, maxLines: 5, maxLength: 500, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Your answer', counterText: '')),
                  ],
                ],
              ]),
            ),
          ),
          CheckboxListTile(value: _agree, onChanged: _busy ? null : (v) => setState(() => _agree = v == true), controlAffinity: ListTileControlAffinity.leading, contentPadding: const EdgeInsets.symmetric(horizontal: 12), title: const Text('I agree to follow these rules', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(_error, style: TextStyle(color: c.error))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: _agree && !_busy ? _send : null, child: Text(_open ? 'Join group' : 'Send request'))),
            ]),
          ),
        ]),
      ),
    );
  }
}
