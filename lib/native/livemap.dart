import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'chat.dart';
import 'extras.dart';
import 'form.dart';
import 'look.dart';
import 'people.dart';
import 'place.dart';
import 'profile.dart';
import 'widgets.dart';

List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? [])) if (x is Map) Map<String, dynamic>.from(x)];

/// People who share where they are. The member's own place is sent only while sharing is on and this page is open.
class LiveMapPage extends StatefulWidget {
  const LiveMapPage({super.key});
  @override
  State<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends State<LiveMapPage> {
  final _map = MapController();
  Json _j = {};
  List<Json> _l = [];
  String _filter = 'all', _sees = 'followers';
  bool _on = false, _browse = false, _busy = false, _ready = false;
  Duration _off = Duration.zero;
  LatLng? _me;
  String? _error;
  Timer? _tick;

  @override
  void initState() { super.initState(); _start(); }
  @override
  void dispose() { _tick?.cancel(); _map.dispose(); super.dispose(); }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.get('livemap');
      if (j['ok'] != true) throw GkError('${j['error'] ?? 'Live Map is not available.'}');
      GkApi.roomKey = '${j['key'] ?? ''}';
      final t = DateTime.tryParse('${'${j['now']}'.replaceFirst(' ', 'T')}Z');
      if (t != null) _off = t.difference(DateTime.now().toUtc());
      if (!mounted) return;
      _on = j['on'] == true; _browse = j['browse'] == true; _sees = '${j['see']}';
      if (_on && j['lat'] is num && j['lng'] is num) _me = LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble());
      await _people();
      if (!mounted) return;
      setState(() => _j = j);
      _tick?.cancel();
      _tick = Timer.periodic(Duration(seconds: (j['every'] as int? ?? 30).clamp(15, 300)), (_) => _beat());
      if (_on) _here(false);
    } catch (e) { if (mounted) setState(() => _error = e is GkError ? e.message : 'No connection. Tap to try again'); }
  }

  bool get _front { final s = WidgetsBinding.instance.lifecycleState; return mounted && ModalRoute.of(context)?.isCurrent != false && Native.front.value != -2 && (s == null || s == AppLifecycleState.resumed); }
  Future<void> _beat() async { if (!_front) return; if (_on) { await _here(false); } else { await _people().catchError((_) {}); } }

  Future<void> _people() async {
    final f = _filter, j = await GkApi.map('get_locations', {'filter': f});
    if (!mounted || f != _filter) return;
    setState(() { _l = _maps(j['data']).where((x) => x['latitude'] is num && x['longitude'] is num && !(x['latitude'] == 0 && x['longitude'] == 0)).toList(); _browse = j['can_browse'] == true; });
  }

  /// Sends my place (only when sharing is on). [go]: also moves the map there.
  Future<void> _here(bool go) async {
    if (_busy) return;
    _busy = true;
    try {
      final p = await whereAmI();
      if (!mounted) return;
      if (p == null) { if (go) Native.say(context, 'Turn on location for this app first.'); return; }
      setState(() => _me = LatLng(p.$1, p.$2));
      if (go && _ready) _map.move(_me!, 14);
      if (_on) await GkApi.map('update_location', {'latitude': '${p.$1}', 'longitude': '${p.$2}'});
      await _people();
    } catch (e) { if (mounted && go) Native.say(context, e); } finally { _busy = false; }
  }

  String get _who => '${(_j['sees'] is Map ? _j['sees'] as Map : const {})[_sees] ?? _sees}';

  Future<void> _share(bool on) async {
    if (on && !await sure(context, 'Share my location?', 'Share', text: 'Seen by: $_who. Your place is updated only while you have this page open, and stays on the map until you turn sharing off.')) return;
    await _save(on, _sees);
    if (_on && on) await _here(true);
  }

  Future<void> _save(bool on, String see) async {
    try {
      final j = await GkApi.map('save_preferences', {'sharing_enabled': on ? '1' : '', 'visibility': see});
      if (!mounted) return;
      final d = j['data'] is Map ? j['data'] as Map : const {};
      setState(() { _on = d['sharing_enabled'] == true; _sees = '${d['visibility'] ?? see}'; _browse = d['can_browse'] == true; if (!_on) _l = []; });
      Native.say(context, on == _on && see == _sees ? (_on ? 'You are on the map' : 'You are hidden') : 'Saved');
      await _people();
    } catch (e) { if (mounted) Native.say(context, e); }
  }

  Future<void> _pickSees() async {
    final m = _j['sees'] is Map ? _j['sees'] as Map : const {};
    final v = await chooseOne(context, 'Who can see me', [for (final e in m.entries) ['${e.key}', '${e.value}']], _sees);
    if (v != null && v != _sees && mounted) await _save(_on, v);
  }

  String _ago(Json x) => ago(since(x['updated_at'], now: DateTime.now().toUtc().add(_off).toIso8601String().split('.').first));
  LatLng _at(Json x) => LatLng((x['latitude'] as num).toDouble(), (x['longitude'] as num).toDouble());
  String _far(Json x) { if (_me == null || x['is_self'] == true) return ''; final m = const Distance().as(LengthUnit.Meter, _me!, _at(x)); return m < 1000 ? '${m.round()} m away' : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0)} km away'; }

  void _tap(Json x) {
    final id = x['user_id'] as int, name = '${x['name']}', pic = '${x['picture']}', mine = x['is_self'] == true;
    if (_ready) _map.move(_at(x), math.max(_map.camera.zoom, 13));
    showModalBottomSheet<void>(context: context, useRootNavigator: true, showDragHandle: true, isScrollControlled: true, builder: (c) => StatefulBuilder(builder: (c, set) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: Avatar(pic, 24), title: NameLine(x), subtitle: Text(mine ? 'This is you · ${_ago(x)}' : [_far(x), _ago(x)].where((s) => s.isNotEmpty).join(' · '))),
      if (!mine && _j['directions'] == true) ListTile(leading: const Icon(Icons.near_me), title: Text('Heading to $name’s location'), trailing: FilledButton(onPressed: () { Navigator.pop(c); Native.outside('https://www.google.com/maps/dir/?api=1&destination=${x['latitude']},${x['longitude']}'); }, child: const Text('Continue'))),
      if (!mine) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Row(children: [
        Expanded(child: FilledButton(onPressed: () { Navigator.pop(c); Native.push(ProfilePage(id: id)); }, child: const Text('Profile'))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton(onPressed: () async { final on = x['i_follow'] == true; try { await GkApi.connect(on ? 'unfollow' : 'follow', id); set(() => x['i_follow'] = !on); } catch (e) { if (mounted) Native.say(context, e); } }, child: Text(x['i_follow'] == true ? 'Following' : 'Follow'))),
      ])),
      if (x['can_chat'] == true) ListTile(leading: const Icon(Icons.chat_bubble_outline), title: const Text('Message'), onTap: () { Navigator.pop(c); Native.push(ChatPage(to: id, name: name, avatar: pic)); }),
      if (x['can_chat'] == true) ListTile(leading: const Icon(Icons.call_outlined), title: const Text('Call'), onTap: () { Navigator.pop(c); Native.call(id, name, pic, false); }),
      if (mine) ListTile(leading: const Icon(Icons.visibility_outlined), title: const Text('Who can see me'), subtitle: Text(_who), onTap: () { Navigator.pop(c); _pickSees(); }),
      const SizedBox(height: 8),
    ]))));
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, others = _l.where((x) => x['is_self'] != true).toList()..sort((a, b) => _me == null ? 0 : const Distance().as(LengthUnit.Meter, _me!, _at(a)).compareTo(const Distance().as(LengthUnit.Meter, _me!, _at(b))));
    return Scaffold(
      appBar: AppBar(title: const Text('Live Map'), actions: [IconButton(tooltip: 'Who can see me', icon: const Icon(Icons.visibility_outlined), onPressed: _j.isEmpty ? null : _pickSees)]),
      body: _j.isEmpty
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _start, child: Text(_error!, textAlign: TextAlign.center)))
          : Column(children: [
              SwitchListTile(value: _on, onChanged: _share, secondary: Icon(_on ? Icons.location_on : Icons.location_off_outlined, color: _on ? c.primary : null), title: Text(_on ? 'You are on the map' : 'You are hidden', style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(_on ? 'Seen by: $_who' : _browse ? 'Turn on to show where you are' : 'Turn on to see others too')),
              if (_browse) Pills([for (final e in (_j['filters'] is Map ? _j['filters'] as Map : const {}).entries) ('${e.value}', _filter == '${e.key}', () { setState(() => _filter = '${e.key}'); _people().catchError((Object x) { if (context.mounted) Native.say(context, x); }); })]),
              Expanded(flex: 3, child: Stack(children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(initialCenter: _me ?? (_l.isNotEmpty ? _at(_l.first) : const LatLng(14.35, 121.0)), initialZoom: _me != null || _l.isNotEmpty ? 12 : 8, minZoom: 3, maxZoom: 18, backgroundColor: c.surfaceContainerHighest, onMapReady: () => _ready = true, interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)),
                  children: [
                    if (GkApi.sample == null) TileLayer(urlTemplate: '${_j['tiles']}'.replaceFirst('{s}.tile.openstreetmap.org', 'tile.openstreetmap.org'), userAgentPackageName: 'com.gokonek.app')
                    else const _Paper(),
                    MarkerLayer(markers: [for (final x in _l) Marker(point: _at(x), width: 56, height: 56, child: Semantics(label: '${x['name']}', button: true, child: GestureDetector(onTap: () => _tap(x), child: Container(decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: x['is_self'] == true ? const Color(0xFF15803D) : Look.blue, width: 3), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2))]), child: Avatar('${x['picture']}', 25)))))]),
                    if (GkApi.sample == null) const SimpleAttributionWidget(source: Text('OpenStreetMap contributors', style: TextStyle(fontSize: 11))),
                  ],
                ),
                Positioned(right: 12, bottom: 34, child: FloatingActionButton.small(tooltip: 'Go to where I am', heroTag: null, onPressed: () => _here(true), child: const Icon(Icons.my_location))),
              ])),
              Expanded(flex: 2, child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
                headline(others.isEmpty ? 'Nobody here yet' : '${others.length} ${others.length == 1 ? 'person' : 'people'} on the map'),
                if (others.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(_browse ? 'People who share their location with you will show here.' : 'Share your location to see the people who share theirs with you.', style: TextStyle(color: c.onSurfaceVariant))),
                for (final x in others) ListTile(leading: Avatar('${x['picture']}', 21), title: NameLine(x), subtitle: Text([_far(x), _ago(x)].where((s) => s.isNotEmpty).join(' · ')), onTap: () => _tap(x)),
              ])),
            ]),
    );
  }
}

/// Behind the sample people in the mobile view, which cannot load real map pictures.
class _Paper extends StatelessWidget {
  const _Paper();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Roads(Theme.of(context).colorScheme.outlineVariant, Theme.of(context).colorScheme.surface), size: Size.infinite);
}

class _Roads extends CustomPainter {
  final Color line, road;
  const _Roads(this.line, this.road);
  @override
  void paint(Canvas canvas, Size s) {
    final thin = Paint()..color = line..strokeWidth = 1.5, wide = Paint()..color = road..strokeWidth = 9..strokeCap = StrokeCap.round;
    for (var i = -4; i < 14; i++) { canvas.drawLine(Offset(i * 60, 0), Offset(i * 60 + 90, s.height), thin); canvas.drawLine(Offset(0, i * 55), Offset(s.width, i * 55 + 40), thin); }
    canvas.drawLine(Offset(0, s.height * .3), Offset(s.width, s.height * .55), wide);
    canvas.drawLine(Offset(s.width * .35, 0), Offset(s.width * .6, s.height), wide);
  }
  @override
  bool shouldRepaint(_Roads o) => o.line != line || o.road != road;
}
