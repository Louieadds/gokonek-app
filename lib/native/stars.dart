import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'api.dart';

/// Superlikes this phone has already celebrated: what was given one => how many it had then.
class StarSeen {
  static Map<String, int> _l = {};
  static bool _read = false;

  static Future<void> load() async {
    if (_read) return;
    final j = await Saved.read('stars');
    if (_read) return;
    _read = true;
    _l = {for (final e in ((j?['l'] as Map?) ?? {}).entries) '${e.key}': (e.value as num?)?.toInt() ?? 0, ..._l};
  }

  static bool has(String k, int n) => n <= (_l[k] ?? 0);

  static void put(String k, int n) {
    _l..remove(k)..[k] = n;
    while (_l.length > 400) { _l.remove(_l.keys.first); }
    load().then((_) => Saved.write('stars', {'l': _l}));
  }

  /// For tests.
  static void reset() { _l = {}; _read = false; StarPop._now = 0; }
}

/// Stars burst out, small to big: from [at], or from the middle of what [context] draws.
void starBurst(BuildContext context, {Offset? at}) {
  final over = Overlay.maybeOf(context, rootOverlay: true), m = MediaQuery.maybeOf(context);
  if (over == null || m == null || m.disableAnimations) return;
  final box = context.findRenderObject();
  var p = at ?? (box is RenderBox && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero)) : m.size.center(Offset.zero));
  p = Offset(p.dx.clamp(30, math.max(30, m.size.width - 30)).toDouble(), p.dy.clamp(80, math.max(80, m.size.height - 100)).toDouble());
  late final OverlayEntry e;
  e = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: _Burst(p, () => e.remove())))));
  over.insert(e);
}

class _Burst extends StatefulWidget {
  final Offset at;
  final VoidCallback done;
  const _Burst(this.at, this.done);
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  final _stars = [for (var i = 0; i < 28; i++) _Star(i, math.Random())];

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) { if (s == AnimationStatus.completed) widget.done(); });
    _c.forward();
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _Paint(widget.at, _stars, _c)));
}

class _Star {
  final double turn, far, size, spin, late;
  final Color color;
  _Star(int i, math.Random r)
      : turn = math.pi * 2 * i / 28 + r.nextDouble() * .5,
        far = .4 + r.nextDouble() * .6,
        size = 9 + r.nextDouble() * 15,
        spin = (r.nextDouble() - .5) * 5,
        late = (i % 3) * .08,
        color = const [Color(0xFFFFC83D), Color(0xFFF5A800), Color(0xFFFFE08A), Color(0xFFFF9F1C)][i % 4];
}

class _Paint extends CustomPainter {
  final Offset at;
  final List<_Star> stars;
  final Animation<double> t;
  _Paint(this.at, this.stars, this.t) : super(repaint: t);

  static final Path _shape = () {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + math.pi * i / 5, r = i.isEven ? 1.0 : .48;
      i == 0 ? p.moveTo(math.cos(a) * r, math.sin(a) * r) : p.lineTo(math.cos(a) * r, math.sin(a) * r);
    }
    return p..close();
  }();

  void _draw(Canvas c, Offset o, double r, double spin, Color color, double see) {
    if (see <= 0 || r <= 0) return;
    c..save()..translate(o.dx, o.dy)..rotate(spin)..scale(r);
    c.drawPath(_shape, Paint()..color = color.withValues(alpha: see));
    c.drawPath(_shape, Paint()..color = Colors.white.withValues(alpha: see * .5)..style = PaintingStyle.stroke..strokeWidth = .07..strokeJoin = StrokeJoin.round);
    c.restore();
  }

  @override
  void paint(Canvas c, Size s) {
    final reach = math.min(s.width, s.height) * .44;
    for (final x in stars) {
      final v = ((t.value - x.late) / (1 - .16)).clamp(0.0, 1.0);
      if (v == 0) continue;
      final go = Curves.easeOutCubic.transform(v), o = Offset(math.cos(x.turn), math.sin(x.turn)) * reach * x.far * go;
      _draw(c, at + o + Offset(0, 26 * v * v), x.size * (.12 + 1.3 * go), x.spin * go, x.color, v < .55 ? 1 : (1 - v) / .45);
    }
    final v = (t.value / .7).clamp(0.0, 1.0), go = Curves.easeOutBack.transform(v);
    _draw(c, at - Offset(0, 14 * v), 6 + 46 * go, 0, const Color(0xFFFFC83D), v < .6 ? 1 : (1 - v) / .4);
  }

  @override
  bool shouldRepaint(_Paint old) => old.at != at;
}

/// Around the mark of something that was given a Superlike: the stars burst once when it is opened, and again when it gets another one.
class StarPop extends StatefulWidget {
  final String id;
  final int count; // how many Superlikes it has
  final Widget child;
  const StarPop(this.id, this.count, {super.key, required this.child});
  static int _now = 0;
  @override
  State<StarPop> createState() => _StarPopState();
}

class _StarPopState extends State<StarPop> {
  final _key = UniqueKey();

  Future<void> _seen(VisibilityInfo v) async {
    if (v.visibleFraction < .6) return;
    await StarSeen.load();
    if (!mounted || StarSeen.has(widget.id, widget.count)) return;
    StarSeen.put(widget.id, widget.count);
    if (StarPop._now > 2) return; // a long list does not turn into fireworks
    final late = 200 + StarPop._now++ * 500;
    await Future.delayed(Duration(milliseconds: late));
    StarPop._now = math.max(0, StarPop._now - 1);
    if (mounted) starBurst(context);
  }

  @override
  Widget build(BuildContext context) => widget.count < 1 ? widget.child : VisibilityDetector(key: _key, onVisibilityChanged: _seen, child: widget.child);
}

/// How many Superlikes there are in the marks of a chat message: [[emoji, how many], ...].
int starsIn(dynamic marks) {
  for (final x in (marks as List? ?? [])) { if (x is List && x.isNotEmpty && x[0] == '🌟') return x.length > 1 ? (x[1] as num? ?? 1).toInt() : 1; }
  return 0;
}
