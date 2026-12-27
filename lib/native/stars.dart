import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  static void reset() { _l = {}; _read = false; StarPop._now = 0; _showing = false; _lastSky = DateTime(2000); }
}

/// Where the finger is while [HoldSuper] gives a Superlike: the stars come out of there.
Offset? _held;

/// Many tiny stars burst out and slowly grow: from [at], or from the middle of what [context] draws.
void starBurst(BuildContext context, {Offset? at}) {
  final over = Overlay.maybeOf(context, rootOverlay: true), m = MediaQuery.maybeOf(context);
  if (over == null || m == null || m.disableAnimations) return;
  final p = at ?? _held ?? _from(context, m.size);
  late final OverlayEntry e;
  e = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: _Burst(p, () => e.remove())))));
  over.insert(e);
}

Offset _from(BuildContext context, Size size) {
  final box = context.findRenderObject();
  final p = box is RenderBox && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero)) : size.center(Offset.zero);
  return Offset(p.dx.clamp(30, math.max(30, size.width - 30)).toDouble(), p.dy.clamp(80, math.max(80, size.height - 100)).toDouble());
}

/// The fireworks reaction is here only until January 2, 2027 begins in the Philippines; the website turns every one into a heart then.
DateTime Function() partyClock = DateTime.now;
bool get partyOn => partyClock().toUtc().isBefore(DateTime.utc(2027, 1, 1, 16));

/// The show of a reaction that has one: Superlike or Happy New Year.
void celebrate(BuildContext context, String reaction) {
  if (reaction == 'super') starBurst(context);
  if (reaction == 'newyear') fireworks(context);
}

bool _showing = false;
DateTime _lastSky = DateTime(2000);

/// Japanese fireworks and the greeting, out of the thing that was given them. Nothing behind them, so a picture stays in view: only the light goes down a little. One show at a time; false when there is one already.
bool fireworks(BuildContext context) {
  final over = Overlay.maybeOf(context, rootOverlay: true), m = MediaQuery.maybeOf(context);
  if (_showing || over == null || m == null || m.disableAnimations) return false;
  _showing = true;
  _lastSky = DateTime.now();
  final p = _from(context, m.size);
  late final OverlayEntry e;
  e = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: _Hanabi(p, () { _showing = false; e.remove(); })))));
  over.insert(e);
  return true;
}

class _Burst extends StatefulWidget {
  final Offset at;
  final VoidCallback done;
  const _Burst(this.at, this.done);
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3300));
  final _stars = [for (var i = 0; i < 90; i++) _Star(i, math.Random())];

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
  final double turn, far, size, spin, late, life;
  final Color color;
  _Star(int i, math.Random r)
      : turn = i * 2.39996 + r.nextDouble() * .3,
        far = math.sqrt((i + 1) / 90) * (.75 + r.nextDouble() * .35),
        size = 4 + r.nextDouble() * 8,
        spin = (r.nextDouble() - .5) * 5,
        late = r.nextDouble() * .75,
        life = 1.7 + r.nextDouble() * .8,
        color = const [Color(0xFFFFC83D), Color(0xFFF5A800), Color(0xFFFFDC73), Color(0xFFFF9F1C)][i % 4];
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
    final reach = math.min(s.width, s.height) * .5, now = t.value * 3.3;
    for (final x in stars) {
      final v = (now - x.late) / x.life;
      if (v <= 0 || v >= 1) continue;
      final o = Offset(math.cos(x.turn), math.sin(x.turn)) * reach * x.far * (1 - math.pow(1 - v, 2.6).toDouble());
      _draw(c, at + o + Offset(0, 30 * v * v), x.size * (.12 + .88 * v), x.spin * v, x.color, v < .7 ? 1 : (1 - v) / .3); // tiny at first, growing all the way
    }
  }

  @override
  bool shouldRepaint(_Paint old) => old.at != at;
}

/// Around the mark of something that was given a Superlike or fireworks: the show plays once when it is opened, and again when it gets another one.
class StarPop extends StatefulWidget {
  final String id;
  final int count, party; // how many Superlikes and how many fireworks it has
  final Widget child;
  const StarPop(this.id, this.count, {super.key, this.party = 0, required this.child});
  static int _now = 0;
  @override
  State<StarPop> createState() => _StarPopState();
}

class _StarPopState extends State<StarPop> {
  final _key = UniqueKey();

  Future<void> _seen(VisibilityInfo v) async {
    if (v.visibleFraction < .6) return;
    await StarSeen.load();
    if (!mounted) return;
    // a big show: at most one a minute while scrolling, the others keep theirs for later
    if (widget.party > 0 && !StarSeen.has('F${widget.id}', widget.party) && !_showing && DateTime.now().difference(_lastSky).inSeconds >= 60) {
      _lastSky = DateTime.now();
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      if (fireworks(context)) StarSeen.put('F${widget.id}', widget.party);
      return;
    }
    if (widget.count < 1 || StarSeen.has(widget.id, widget.count)) return;
    StarSeen.put(widget.id, widget.count);
    if (StarPop._now > 2) return; // a long list of stars does not turn into fireworks
    final late = 200 + StarPop._now++ * 500;
    await Future.delayed(Duration(milliseconds: late));
    StarPop._now = math.max(0, StarPop._now - 1);
    if (mounted) starBurst(context);
  }

  @override
  Widget build(BuildContext context) => widget.count + widget.party < 1 ? widget.child : VisibilityDetector(key: _key, onVisibilityChanged: _seen, child: widget.child);
}

/// How many of one face there are in the marks of a chat message: [[emoji, how many], ...]. A Superlike unless told otherwise.
int starsIn(dynamic marks, [String face = '🌟']) {
  for (final x in (marks as List? ?? [])) { if (x is List && x.isNotEmpty && x[0] == face) return x.length > 1 ? (x[1] as num? ?? 1).toInt() : 1; }
  return 0;
}

/// One spark. Where it is at any moment comes from a formula, so its tail is just where it was a moment ago.
class _Spark {
  final double born, life, x, y, vx, vy, drag, fall, width, tail;
  final int c, c2;
  const _Spark(this.born, this.life, this.x, this.y, this.vx, this.vy, this.drag, this.fall, this.width, this.tail, this.c, this.c2);
  double px(double a) => x + vx * (1 - math.exp(-drag * a)) / drag;
  double py(double a) { final k = fall / drag; return y + (vy - k) * (1 - math.exp(-drag * a)) / drag + k * a; }
}

class _Dot {
  final double ox, oy, tx, ty, late, tw, vx, vy, fall;
  final bool year;
  const _Dot(this.ox, this.oy, this.tx, this.ty, this.late, this.tw, this.vx, this.vy, this.fall, this.year);
}

class _Glow {
  final double born, r;
  final Offset at;
  final Color c;
  const _Glow(this.born, this.at, this.r, this.c);
}

class _Hanabi extends StatefulWidget {
  final Offset from;
  final VoidCallback done;
  const _Hanabi(this.from, this.done);
  @override
  State<_Hanabi> createState() => _HanabiState();
}

class _HanabiState extends State<_Hanabi> with SingleTickerProviderStateMixin {
  static const long = 7.2, _boom = 3.05;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 7200));
  final _sparks = <_Spark>[], _glows = <_Glow>[], _dots = <_Dot>[], _r = math.Random();
  double _dot = 2.4;
  bool _made = false, _over = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) { if (s == AnimationStatus.completed) _end(); });
    _c.forward();
  }

  void _end() { if (_over) return; _over = true; widget.done(); }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_made) { _made = true; _make(MediaQuery.sizeOf(context)); }
  }

  @override
  void dispose() { if (!_over) { _over = true; _showing = false; } _c.dispose(); super.dispose(); }

  void _make(Size z) {
    final w = z.width, h = z.height, s = math.min(w, h * .7), x0 = widget.from.dx, y0 = math.max(widget.from.dy, h * .5);
    double r() => _r.nextDouble();
    // the fountain
    for (var i = 0; i < 175; i++) {
      final a = -math.pi / 2 + (r() - .5) * .62, v = (.75 + r() * .75) * h * .5;
      _sparks.add(_Spark(.3 + r() * 1.6, .7 + r() * .5, x0, y0, math.cos(a) * v, math.sin(a) * v, 1.1, h * .95, 1.5, .1, r() < .3 ? 0xFFFFF6D6 : 0xFFFFC34D, 0xFFFF7A1A));
    }
    // a shell going up leaves a tail; it opens at the top
    void rise(double when, double x1, double y1, double secs) {
      final seed = r() * 9, at = when + .5;
      for (var i = 0; i < 90; i++) {
        final v = i / 90, e = 1 - math.pow(1 - v, 2.1).toDouble(), x = x0 + (x1 - x0) * e + math.sin(v * 13 + seed) * 5 * (1 - v), y = y0 + (y1 - y0) * e;
        _sparks.add(_Spark(at + v * secs, .3 + r() * .4, x, y, (r() - .5) * 26, 30 + r() * 50, 2, 60, 2, .05, 0xFFFFE9B0, 0xFFFF9A3C));
      }
    }
    // the round flower, one colour a ring; the colour changes on the way
    void kiku(double when, double x, double y, double size, List<(int, int, int, double)> rings) {
      final at = when + .5;
      _glows.add(_Glow(at, Offset(x, y), size * 1.5, Color(rings.first.$2)));
      for (final (n, c, c2, out) in rings) {
        final ph = r() * math.pi * 2;
        for (var i = 0; i < n; i++) {
          final f = ((i * .618) % 1) * .92, a = ph + i * 2.39996, v = size * out * 3.1 * (math.sqrt(1 - f * f) * .35 + .65) * (.96 + r() * .08);
          _sparks.add(_Spark(at, 1.5 + r() * .45, x, y, math.cos(a) * v, math.sin(a) * v, 2.9, s * .1, 1.9, .3, c, c2));
        }
      }
    }
    // the gold willow
    void yanagi(double when, double x, double y, double size) {
      final at = when + .5;
      _glows.add(_Glow(at, Offset(x, y), size * 1.6, const Color(0xFFFFCF70)));
      for (var i = 0; i < 110; i++) {
        final a = i * 2.39996, v = size * 2.5 * (.35 + .65 * math.sqrt((i + .5) / 110));
        _sparks.add(_Spark(at, 2.2 + r() * .9, x, y, math.cos(a) * v, math.sin(a) * v - size * .35, 2.1, s * .34, 1.5, .42, 0xFFFFE2A0, 0xFFE08A1E));
      }
    }
    rise(.15, w / 2, h * .27, .95);
    kiku(1.1, w / 2, h * .27, s * .46, const [(110, 0xFFFFD46B, 0xFFFF5A3C, 1), (64, 0xFFFF4F7B, 0xFFFFB3C7, .62), (30, 0xFFFFFFFF, 0xFF9FD8FF, .3)]);
    rise(.75, w * .2, h * .33, .9);
    kiku(1.65, w * .2, h * .33, s * .27, const [(72, 0xFF6FC3FF, 0xFFE9F6FF, 1), (28, 0xFFFFFFFF, 0xFFFFE08A, .45)]);
    rise(1, w * .81, h * .22, .95);
    kiku(1.95, w * .81, h * .22, s * .29, const [(76, 0xFFC78BFF, 0xFFFF8AD8, 1), (30, 0xFFA8FFCE, 0xFFFFFFFF, .48)]);
    rise(1.75, w / 2, h * .3, .8);
    _glows.add(_Glow(_boom, Offset(w / 2, h * .3), s * .95, const Color(0xFFFFE9B8)));
    rise(2.9, w * .16, h * .13, .75);
    yanagi(3.65, w * .16, h * .13, s * .3);
    rise(3.15, w * .85, h * .11, .75);
    yanagi(3.9, w * .85, h * .11, s * .32);
    rise(3.6, w / 2, h * .1, .75);
    kiku(4.35, w / 2, h * .1, s * .24, const [(60, 0xFF7DFFB2, 0xFFFFD46B, 1), (24, 0xFFFF6B81, 0xFFFFFFFF, .45)]);
    _letters(w, h, s).ignore();
  }

  /// The dots of the greeting come from real letters, drawn once out of sight.
  Future<void> _letters(double w, double h, double s) async {
    final wide = math.min(w * .92, 620.0);
    TextPainter line(String t, double size) => TextPainter(text: TextSpan(text: t, style: TextStyle(fontFamily: 'Poppins', fontSize: size, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)), textDirection: TextDirection.ltr)..layout();
    var big = wide / 7.7, one = line('HAPPY NEW YEAR', big);
    if (one.width > wide * .97) { big *= wide * .97 / one.width; one = line('HAPPY NEW YEAR', big); }
    final two = line('2027', big * 1.75), top = one.height, tall = (top + two.height).ceil(), rec = ui.PictureRecorder(), c = Canvas(rec);
    one.paint(c, Offset((wide - one.width) / 2, 0));
    two.paint(c, Offset((wide - two.width) / 2, top));
    final pic = rec.endRecording(), img = await pic.toImage(wide.ceil(), tall), b = await img.toByteData();
    final iw = img.width;
    img.dispose();
    pic.dispose();
    if (b == null || !mounted) return;
    double r() => _r.nextDouble();
    _dot = math.max(2.4, wide / 165);
    for (var y = 0.0; y < tall; y += _dot) {
      for (var x = 0.0; x < wide; x += _dot) {
        if (b.getUint8((y.floor() * iw + x.floor()) * 4 + 3) < 110) continue;
        final a = r() * math.pi * 2, far = s * (.22 + r() * .3);
        _dots.add(_Dot(w / 2 + math.cos(a) * far, h * .3 + math.sin(a) * far * .9, w / 2 + x - wide / 2, h * .3 + y - tall / 2, r() * .28, r() * math.pi * 2, (r() - .5) * 40, r() * 20, r() * .7, y >= top));
      }
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _HanabiPaint(this, _c)));
}

class _HanabiPaint extends CustomPainter {
  final _HanabiState o;
  final Animation<double> t;
  _HanabiPaint(this.o, this.t) : super(repaint: t);

  // what has the same colour, width and brightness is drawn in one go
  static void _put(Map<int, List<double>> m, int color, int see, List<double> xy) => (m[see * 0x1000000 + (color & 0xFFFFFF)] ??= []).addAll(xy);
  static void _flush(Canvas c, Map<int, List<double>> m, ui.PointMode mode, double width, BlendMode blend, [double dim = 1]) {
    for (final e in m.entries) {
      c.drawRawPoints(mode, Float32List.fromList(e.value), Paint()..color = Color(0xFF000000 | (e.key & 0xFFFFFF)).withValues(alpha: (e.key >> 24) / 8 * dim)..strokeWidth = width..strokeCap = StrokeCap.round..blendMode = blend);
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final now = t.value * _HanabiState.long, show = (now / .4).clamp(0.0, 1.0) * ((_HanabiState.long - now) / .5).clamp(0.0, 1.0);
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF060818).withValues(alpha: .42 * show));
    for (final g in o._glows) {
      final v = (now - g.born) / .5;
      if (v < 0 || v > 1) continue;
      c.drawCircle(g.at, g.r, Paint()..shader = ui.Gradient.radial(g.at, g.r, [g.c.withValues(alpha: .3 * (1 - v) * show), g.c.withValues(alpha: 0)]));
    }
    final thin = <int, List<double>>{}, fat = <int, List<double>>{};
    for (final p in o._sparks) {
      final a = now - p.born;
      if (a <= 0 || a > p.life + p.tail) continue;
      final head = math.min(a, p.life), l = head / p.life, see = (l < .6 ? 1.0 : (1 - l) / .4 + .15) * show;
      var x = p.px(head), y = p.py(head);
      for (var k = 1; k <= 4; k++) {
        final b = a - p.tail * k / 4;
        if (b < 0 && k > 1 && a - p.tail * (k - 1) / 4 < 0) break;
        final q = b.clamp(0.0, head), nx = p.px(q), ny = p.py(q), light = (see * (1.12 - k * .24) * 8).round().clamp(0, 8);
        if (light > 0) _put(p.width > 1.6 ? fat : thin, l < .06 ? 0xFFFFFF : l < .45 ? p.c : p.c2, light, [x, y, nx, ny]);
        x = nx; y = ny;
      }
    }
    _flush(c, thin, ui.PointMode.lines, 1.4, BlendMode.plus);
    _flush(c, fat, ui.PointMode.lines, 2, BlendMode.plus);
    _flush(c, thin, ui.PointMode.lines, 6, BlendMode.plus, .1); // the light around them
    _flush(c, fat, ui.PointMode.lines, 8, BlendMode.plus, .1);
    _greeting(c, s, now - _HanabiState._boom, now, show);
  }

  void _greeting(Canvas c, Size s, double a, double now, double show) {
    if (a <= 0) return;
    final still = <int, List<double>>{}, small = math.min(s.width, s.height * .7), cx = s.width / 2, cy = s.height * .3;
    final out = 1 - math.pow(1 - math.min(1.0, a / .5), 3).toDouble();
    for (final (i, p) in o._dots.indexed) {
      final u = ((a - .42 - p.late) / .75).clamp(0.0, 1.0), inn = u * u * (3 - 2 * u), end = a - 3.1 - p.fall;
      var x = (cx + (p.ox - cx) * out) * (1 - inn) + p.tx * inn, y = (cy + (p.oy - cy) * out) * (1 - inn) + p.ty * inn, see = 1.0;
      if (end > 0) { x += p.vx * end; y += p.vy * end + small * .32 * end * end; see = 1 - end / .95; }
      if (see <= 0) continue;
      final sweep = 1 - (x / s.width - (a - 1.35) * .85).abs() * 6, tw = .78 + .22 * math.sin(now * 9 + p.tw);
      _put(still, sweep > .35 ? 0xFFFFFF : p.year ? 0xFFC533 : i % 6 == 0 ? 0xFFB3C1 : 0xFFF0C9, (see * tw * show * 8).round().clamp(0, 8), [x, y]);
    }
    _flush(c, still, ui.PointMode.points, o._dot * 5, BlendMode.plus, .035);
    _flush(c, still, ui.PointMode.points, o._dot * .98, BlendMode.srcOver);
  }

  @override
  bool shouldRepaint(_HanabiPaint old) => false;
}

/// Hold for 3 seconds: [more], a Superlike. Let go earlier: [less], the faces to choose from. A small sign over the finger says to keep holding.
class HoldSuper extends StatefulWidget {
  final VoidCallback? less, more;

  /// For My Day: 2 seconds are enough. It stands still from [start] to [end], and the sign comes a little later, because a short hold is only a pause there.
  final VoidCallback? start, end;
  final Widget child;

  /// Something is held right now: a chat waits with its next look for new messages, so nothing moves under the finger.
  static bool now = false;

  const HoldSuper({super.key, this.less, required this.more, this.start, this.end, required this.child});
  @override
  State<HoldSuper> createState() => _HoldSuperState();
}

class _HoldSuperState extends State<HoldSuper> {
  Duration get _rest => Duration(milliseconds: widget.start == null ? 2500 : 1500); // the phone's own long press is the first half second
  Timer? _wait, _show;
  OverlayEntry? _sign;
  bool _on = false, _began = false;
  VoidCallback? _less; // of what was under the finger when it came down

  void _stop() {
    if (_on) HoldSuper.now = false;
    _on = false;
    _wait?.cancel();
    _show?.cancel();
    _sign?.remove();
    _sign = null;
  }

  void _over() {
    _stop();
    if (_began) { _began = false; widget.end?.call(); }
  }

  void _start(LongPressStartDetails d) {
    _stop();
    if (widget.start == null) HapticFeedback.selectionClick();
    _began = true;
    widget.start?.call();
    if (widget.more == null) { widget.less?.call(); return; }
    _on = HoldSuper.now = true;
    _less = widget.less;
    final more = widget.more;
    final over = Overlay.maybeOf(context, rootOverlay: true), size = MediaQuery.sizeOf(context), p = d.globalPosition;
    void sign() {
      if (over == null || !_on) return;
      _sign = OverlayEntry(builder: (_) => Positioned(
            left: (p.dx - 90).clamp(8, math.max(8, size.width - 188)).toDouble(),
            top: math.max(40, p.dy - 104),
            width: 180,
            child: IgnorePointer(child: ExcludeSemantics(child: _Keep(Duration(milliseconds: widget.start == null ? 2500 : 1000)))),
          ));
      over.insert(_sign!);
    }
    widget.start == null ? sign() : _show = Timer(const Duration(milliseconds: 500), sign);
    _wait = Timer(_rest, () {
      _stop();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _held = p;
      try { more?.call(); } finally { _held = null; }
    });
  }

  void _end(LongPressEndDetails d) {
    final on = _on;
    _over();
    if (on) _less?.call();
  }

  @override
  void dispose() { _stop(); super.dispose(); }

  @override
  Widget build(BuildContext context) => widget.less == null && widget.more == null && widget.start == null
      ? widget.child
      : GestureDetector(onLongPressStart: _start, onLongPressEnd: _end, onLongPressCancel: _over, child: widget.child);
}

/// "Keep holding" with a star that grows until the Superlike is given.
class _Keep extends StatelessWidget {
  final Duration time;
  const _Keep(this.time);
  @override
  Widget build(BuildContext context) => Center(
        child: Material(
          color: const Color(0xE6202124),
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: .45, end: 1),
                duration: time,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: const Text('🌟', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 6),
              const Flexible(child: Text('Keep holding', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
      );
}
