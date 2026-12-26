import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'place.dart';

/// A question whose answer is a place on the map: tap the map, or use where the phone is.
class PointPick extends StatefulWidget {
  final String label;
  final String? bad;
  final List? at;
  final ValueChanged<dynamic> set;
  const PointPick(this.label, this.at, this.set, {super.key, this.bad});
  @override
  State<PointPick> createState() => _PointPickState();
}

class _PointPickState extends State<PointPick> {
  final _map = MapController();
  late LatLng? _p = widget.at == null ? null : LatLng((widget.at![0] as num).toDouble(), (widget.at![1] as num).toDouble());
  bool _busy = false;
  @override
  void dispose() { _map.dispose(); super.dispose(); }
  void _put(LatLng p) { setState(() => _p = p); widget.set([p.latitude, p.longitude]); }
  Future<void> _here() async {
    setState(() => _busy = true);
    final w = await whereAmI();
    if (!mounted) return;
    setState(() => _busy = false);
    if (w == null) return Native.say(context, 'We could not get your location. Tap your place on the map.');
    final p = LatLng(w.$1, w.$2);
    _put(p);
    _map.move(p, 13);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600)),
      Text('Tap your town on the map. Tap again to be more exact.', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
      const SizedBox(height: 8),
      ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(height: 320, child: FlutterMap(
        mapController: _map,
        options: MapOptions(initialCenter: _p ?? const LatLng(12.4, 122.4), initialZoom: _p == null ? 5.4 : 12, minZoom: 4, maxZoom: 18, backgroundColor: c.surfaceContainerHighest, onTap: (_, p) => _put(p)),
        children: [
          if (GkApi.sample == null) TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.gokonek.app'),
          if (_p != null) MarkerLayer(markers: [Marker(point: _p!, width: 46, height: 46, alignment: Alignment.topCenter, child: Icon(Icons.location_on, size: 46, color: c.error))]),
          if (GkApi.sample == null) const SimpleAttributionWidget(source: Text('OpenStreetMap contributors', style: TextStyle(fontSize: 11))),
        ],
      ))),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _busy ? null : _here, icon: const Icon(Icons.my_location), label: Text(_busy ? 'Looking…' : 'Use my location')),
      if (widget.bad != null) Text(widget.bad!, style: TextStyle(color: c.error, fontSize: 12)),
    ]);
  }
}
