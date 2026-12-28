import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'look.dart';
import 'widgets.dart';
import 'share_out.dart';

// Everything behind Menu > My account: the Settings page, and the blocks that gkapp/account.php sends for
// Membership, Plans, Creator Studio, Wallet, Support Center and the Badge Store.

Json _m(dynamic x) => Map<String, dynamic>.from(x as Map);
List<Json> _maps(dynamic l) => [for (final x in (l as List? ?? const [])) if (x is Map) _m(x)];

/// The website's icon names, as the app's own icons.
IconData iconOf(String n) => switch (n) {
      'crown' => Icons.workspace_premium_outlined,
      'chart-line' || 'chart-bar' => Icons.insights,
      'headset' => Icons.support_agent,
      'ticket' || 'ticket-alt' => Icons.confirmation_number_outlined,
      'award' => Icons.military_tech_outlined,
      'cloud' || 'hdd' => Icons.cloud_outlined,
      'newspaper' => Icons.article_outlined,
      'flag' => Icons.flag_outlined,
      'users' => Icons.groups_outlined,
      'user' || 'user-check' => Icons.person_outline,
      'user-plus' => Icons.person_add_alt,
      'calendar' => Icons.event_outlined,
      'rocket' => Icons.rocket_launch_outlined,
      'receipt' => Icons.receipt_long_outlined,
      'heart' => Icons.favorite_border,
      'comments' => Icons.chat_bubble_outline,
      'share' => Icons.share_outlined,
      'eye' => Icons.visibility_outlined,
      'image' || 'images' || 'camera' => Icons.photo_outlined,
      'film' => Icons.movie_outlined,
      'video' => Icons.videocam_outlined,
      'clock' => Icons.schedule,
      'mouse-pointer' => Icons.ads_click,
      'percent' => Icons.percent,
      'check-circle' => Icons.verified_outlined,
      'wallet' => Icons.account_balance_wallet_outlined,
      'lock' => Icons.lock_outline,
      'envelope' => Icons.mail_outline,
      'search' => Icons.search,
      'send' => Icons.send_outlined,
      'plus' => Icons.add,
      'star' => Icons.star_outline,
      'store' => Icons.storefront_outlined,
      'coins' => Icons.savings_outlined,
      'bank' => Icons.account_balance_outlined,
      'arrow-up' => Icons.north_east,
      'arrow-down' => Icons.south_west,
      'link' => Icons.link,
      'music' => Icons.music_note_outlined,
      'robot' => Icons.smart_toy_outlined,
      'home' => Icons.home_outlined,
      'poll' => Icons.poll_outlined,
      _ => Icons.description_outlined,
    };

Color _color(String s, [Color or = AppConfig.brand]) {
  final h = s.replaceFirst('#', '');
  final v = int.tryParse(h.length == 3 ? h.split('').map((x) => '$x$x').join() : h, radix: 16);
  return v == null || (h.length != 6 && h.length != 3) ? or : Color(0xFF000000 | v);
}

/// A small icon on a soft square of its own colour.
class SoftIcon extends StatelessWidget {
  final IconData i;
  final Color color;
  final double size;
  const SoftIcon(this.i, this.color, {super.key, this.size = 42});
  @override
  Widget build(BuildContext context) {
    final c = Look.on(context, color);
    return Container(width: size, height: size, decoration: BoxDecoration(color: c.withValues(alpha: .13), borderRadius: BorderRadius.circular(size * .3)), child: Icon(i, size: size * .54, color: c));
  }
}

/// The top of an account page: what it is for, in one line.
class AccountHero extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, sub;
  final Widget? button;
  const AccountHero({super.key, required this.icon, required this.color, required this.title, this.sub = '', this.button});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, Color.lerp(color, Colors.black, .28)!])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 46, height: 46, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: Colors.white, size: 26)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.25)),
              if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4))),
            ])),
          ]),
          if (button != null) Padding(padding: const EdgeInsets.only(top: 14), child: SizedBox(width: double.infinity, child: button)),
        ]),
      );
}

typedef _Tap = Future<void> Function(BuildContext, Json);

/// Draws one block of an account page; null when it is not one of ours.
Widget? accountBlock(BuildContext context, Json b, {required _Tap tap, required ValueChanged<Json> onPage, required VoidCallback web, bool inside = false}) {
  final c = Theme.of(context).colorScheme, v = b['v'];
  Widget card(Widget w, {EdgeInsets pad = const EdgeInsets.all(14)}) => inside ? w : Container(width: double.infinity, clipBehavior: Clip.antiAlias, decoration: Look.card(context), child: Material(type: MaterialType.transparency, child: Padding(padding: pad, child: w)));
  final soft = TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant);
  switch (b['t']) {
    case 'hero':
      final x = b['btn'] is Map ? _m(b['btn']) : null, k = _color('${b['color']}');
      return AccountHero(icon: iconOf('${b['icon']}'), color: k, title: '$v', sub: '${b['sub'] ?? ''}', button: x == null ? null : FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: k, padding: const EdgeInsets.symmetric(vertical: 13)), onPressed: () => tap(context, x), icon: const Icon(Icons.add), label: Text('${x['v']}')));
    case 'empty':
      final x = b['btn'] is Map ? _m(b['btn']) : null;
      return card(Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Column(children: [
        SoftIcon(iconOf('${b['icon']}'), AppConfig.brand, size: 60),
        const SizedBox(height: 12),
        Text('$v', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
        if ('${b['sub'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4, left: 12, right: 12), child: Text('${b['sub']}', textAlign: TextAlign.center, style: soft)),
        if (x != null) Padding(padding: const EdgeInsets.only(top: 14), child: FilledButton(onPressed: () => tap(context, x), child: Text('${x['v']}'))),
      ])));
    case 'none':
      return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('$v', style: soft));
    case 'chips':
      return _Chips(_maps(v), onPage, small: b['small'] == true);
    case 'find':
      return _Find(b, onPage);
    case 'plan':
      return _plan(context, b);
    case 'plans':
      return Column(children: [for (final p in _maps(v)) Padding(padding: const EdgeInsets.only(bottom: 12), child: _Plan(p, web))]);
    case 'meters':
      return card(Column(children: [
        for (final (i, x) in _maps(v).indexed) ...[
          if (i > 0) const Divider(height: 1),
          InkWell(onTap: '${x['url'] ?? ''}'.isEmpty ? null : () => tap(context, x), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(children: [
            SoftIcon(iconOf('${x['icon']}'), const [Color(0xFF2563EB), Color(0xFFBE185D), Color(0xFF7C3AED), Color(0xFFB45309)][i % 4]),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('${x['v']}', style: const TextStyle(fontWeight: FontWeight.w700))), if (x['pct'] != true) Text('${x['used']} of ${x['of']} used', style: soft) else if ('${x['url'] ?? ''}'.isEmpty) Text('${x['used']}%', style: soft)]),
              const SizedBox(height: 7),
              ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(minHeight: 7, value: _part(x), backgroundColor: c.surfaceContainerHighest)),
              if ('${x['sub'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${x['sub']}', style: soft)),
            ])),
            if ('${x['url'] ?? ''}'.isNotEmpty) Icon(Icons.chevron_right, color: c.onSurfaceVariant),
          ]))),
        ],
      ]), pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 2));
    case 'stats':
      final l = _maps(v), plain = b['plain'] == true;
      const cs = [Color(0xFF2563EB), Color(0xFF15803D), Color(0xFFB45309), Color(0xFF7C3AED)];
      return LayoutBuilder(builder: (_, s) {
        final w = ((s.maxWidth - 10) / 2).floorToDouble();
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, x) in l.indexed)
            Container(
              width: w,
              padding: const EdgeInsets.all(12),
              decoration: plain ? BoxDecoration(color: c.surfaceContainerHighest.withValues(alpha: .5), borderRadius: BorderRadius.circular(12)) : Look.card(context),
              child: Row(children: [
                if (!plain) ...[SoftIcon(iconOf('${x['icon']}'), cs[i % 4], size: 36), const SizedBox(width: 10)],
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${x['v']}', maxLines: 1, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.25))),
                  Text('${x['l']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: soft.copyWith(fontSize: 12.5)),
                ])),
              ]),
            ),
        ]);
      });
    case 'chart':
      return _Chart(b);
    case 'qr':
      return card(Column(children: [
        Container(color: Colors.white, padding: const EdgeInsets.all(10), child: QrImageView(data: '$v', size: 190, padding: EdgeInsets.zero, semanticsLabel: 'QR code')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => shareLink(context, '$v'), icon: const Icon(Icons.ios_share, size: 19), label: const Text('Share the link')),
      ]));
    case 'checks':
      return Column(children: [
        for (final x in _maps(v))
          Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
            Icon(x['ok'] == true ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: x['ok'] == true ? Look.priceOn(context) : c.outline),
            const SizedBox(width: 10),
            Expanded(child: Text('${x['v']}', style: TextStyle(fontWeight: FontWeight.w600, color: x['ok'] == true ? null : c.onSurfaceVariant))),
          ])),
      ]);
    case 'rows':
      if (_maps(v).isEmpty) return null; // what the app may not sell is taken out
      return card(Column(children: [for (final x in _maps(v)) _row(context, x, tap, inside)]), pad: const EdgeInsets.symmetric(vertical: 4));
    case 'wallet':
      return _wallet(context, b, tap);
    case 'badges':
      return Column(children: [for (final x in _maps(v)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _badge(context, x, tap))]);
    case 'cart':
      return card(_cart(context, b, tap));
  }
  return null;
}

double _part(Json x) {
  final of = (x['of'] as num?) ?? 0;
  return of <= 0 ? 0 : (((x['used'] as num?) ?? 0) / of).clamp(0, 1).toDouble();
}

Widget _row(BuildContext context, Json x, _Tap tap, bool inside) {
  final c = Theme.of(context).colorScheme, k = _color('${x['color'] ?? ''}'), url = '${x['url'] ?? ''}', pic = '${x['image'] ?? ''}', st = '${x['status'] ?? ''}', val = '${x['value'] ?? ''}';
  return InkWell(
    onTap: url.isEmpty ? null : () => tap(context, x),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: inside ? 0 : 14, vertical: 10),
      child: Row(children: [
        if (pic.isNotEmpty) (x['round'] == true ? Avatar(pic, x['big'] == true ? 32 : 21) : ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 42, height: 42, child: Pic(pic, height: 42, parts: 6)))) else SoftIcon(iconOf('${x['icon'] ?? ''}'), k),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
          if ('${x['sub'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${x['sub']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant))),
        ])),
        if (st.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: Look.on(context, k).withValues(alpha: .13), borderRadius: BorderRadius.circular(20)), child: Text(st, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Look.on(context, k))))),
        if (val.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(val, maxLines: 1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: x['good'] == true ? Look.priceOn(context) : x['good'] == false ? c.error : null))),
              if ('${x['unit'] ?? ''}'.isNotEmpty) Text('${x['unit']}', maxLines: 1, style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant)),
            ])),
          )
        else if (url.isNotEmpty) Icon(Icons.chevron_right, color: c.onSurfaceVariant),
      ]),
    ),
  );
}

Widget _plan(BuildContext context, Json b) {
  final name = '${b['v']}', low = name.toLowerCase(), k = low.contains('gold') ? const Color(0xFFA16207) : low.contains('plat') ? const Color(0xFF4338CA) : const Color(0xFF475569), pct = b['pct'] as num?;
  Widget date(String l, String t) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: const TextStyle(color: Colors.white70, fontSize: 12.5)), Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]));
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k, Color.lerp(k, Colors.black, .4)!])),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.workspace_premium, color: Colors.white, size: 30),
        const SizedBox(width: 10),
        Expanded(child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
        const _OnCard('Active'),
      ]),
      if ('${b['price'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${b['price']}', style: const TextStyle(color: Colors.white, fontSize: 14))),
      const SizedBox(height: 16),
      if (pct != null) ...[
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(minHeight: 8, value: pct / 100, color: Colors.white, backgroundColor: Colors.white24)),
        const SizedBox(height: 6),
      ],
      Text('${b['left'] ?? ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      const SizedBox(height: 14),
      Row(children: [date('Started', '${b['from']}'), date('Ends', '${b['end']}')]),
    ]),
  );
}

/// A word on a coloured card.
class _OnCard extends StatelessWidget {
  final String t;
  const _OnCard(this.t);
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)));
}

/// One plan to choose: what comes with it first, the whole list behind one tap.
class _Plan extends StatefulWidget {
  final Json p;
  final VoidCallback web;
  const _Plan(this.p, this.web);
  @override
  State<_Plan> createState() => _PlanState();
}

class _PlanState extends State<_Plan> {
  bool _all = false;
  @override
  Widget build(BuildContext context) {
    final p = widget.p, c = Theme.of(context).colorScheme, yes = [for (final x in (p['yes'] as List? ?? [])) '$x'], no = [for (final x in (p['no'] as List? ?? [])) '$x'], pic = '${p['image'] ?? ''}';
    final shown = _all ? yes : yes.take(6).toList(), more = yes.length + no.length - 6;
    Widget line(String t, bool on) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(on ? Icons.check_circle : Icons.remove_circle_outline, size: 19, color: on ? Look.priceOn(context) : c.outline), const SizedBox(width: 10), Expanded(child: Text(t, style: TextStyle(height: 1.3, color: on ? null : c.onSurfaceVariant)))]));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Look.card(context, r: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (pic.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: 40, height: 40, child: Pic(pic, height: 40, parts: 6))),
          Expanded(child: Text('${p['v']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${p['price']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Look.priceOn(context))), Text('${p['per'] ?? ''}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))]),
        ]),
        const Divider(height: 22),
        for (final x in shown) line(x, true),
        if (_all) for (final x in no) line(x, false),
        if (more > 0) TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Show less' : 'See everything ($more more)')),
        if ('${p['btn'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(width: double.infinity, child: FilledButton(onPressed: widget.web, child: Text('Choose ${p['v']}')))),
      ]),
    );
  }
}

Widget _wallet(BuildContext context, Json b, _Tap tap) {
  final l = _maps(b['btns']);
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF15803D), Color(0xFF0B4F2A)])),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Your balance', style: TextStyle(color: Colors.white, fontSize: 13.5)),
      FittedBox(fit: BoxFit.scaleDown, child: Text('${b['v']}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.3))),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, s) => Wrap(runSpacing: 8, children: [
            for (final x in l)
              SizedBox(
                width: (s.maxWidth / math.min(4, math.max(1, l.length))).floorToDouble(),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => tap(context, x),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2), child: Column(children: [
                    Container(width: 48, height: 48, decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle), child: Icon(iconOf('${x['icon']}'), color: Colors.white)),
                    const SizedBox(height: 6),
                    Text('${x['v']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2)),
                  ])),
                ),
              ),
          ])),
    ]),
  );
}

Widget _badge(BuildContext context, Json x, _Tap tap) {
  final c = Theme.of(context).colorScheme, emoji = '${x['emoji'] ?? ''}', bg = '${x['color'] ?? ''}'.isEmpty ? c.surfaceContainerHighest : _color('${x['color']}'), b = x['btn'] is Map ? _m(x['btn']) : null, pill = '${x['pill'] ?? ''}', note = '${x['note'] ?? ''}', php = '${x['php'] ?? ''}';
  final word = '${b?['v'] ?? ''}';
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: Look.card(context),
    child: Column(children: [
      Row(children: [
        Container(width: 56, height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)), child: emoji.isNotEmpty ? Text(emoji, style: const TextStyle(fontSize: 28)) : Icon(iconOf('${x['icon'] ?? 'award'}'), size: 28, color: bg.computeLuminance() > .5 ? Look.ink : Colors.white)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${x['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.25)),
          if (pill.isNotEmpty || note.isNotEmpty) Text([pill, note].where((s) => s.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.4, color: c.onSurfaceVariant)),
        ])),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(php.isNotEmpty ? php : '${x['price']}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Look.priceOn(context))),
          if (php.isNotEmpty) Text('${x['price']}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
        ]),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: b == null
            ? OutlinedButton.icon(onPressed: null, icon: const Icon(Icons.check, size: 18), label: Text('${x['state'] ?? ''}'.isEmpty ? 'Not available' : '${x['state']}'))
            : FilledButton.icon(onPressed: () => tap(context, b), icon: Icon(word.contains('cart') ? Icons.add_shopping_cart : Icons.arrow_forward, size: 18), label: Text(word)),
      ),
    ]),
  );
}

Widget _cart(BuildContext context, Json b, _Tap tap) {
  final c = Theme.of(context).colorScheme, l = _maps(b['v']);
  Widget go(IconData i, String tip, dynamic x) => IconButton(tooltip: tip, visualDensity: VisualDensity.compact, onPressed: x is Map ? () => tap(context, {..._m(x), 'v': tip}) : null, icon: Icon(i, size: 20));
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [const Icon(Icons.shopping_cart_outlined, size: 20), const SizedBox(width: 8), Text('Your cart (${l.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))]),
    for (final x in l)
      Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['title']}', style: const TextStyle(fontWeight: FontWeight.w600)), if ('${x['sub'] ?? ''}'.isNotEmpty) Text('${x['sub']}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))])),
        if (x['q'] != null) ...[go(Icons.remove, 'One less', x['less']), Text('${x['q']}'), go(Icons.add, 'One more', x['plus'])],
        Text('${x['price']}', style: const TextStyle(fontWeight: FontWeight.w700)),
        go(Icons.close, 'Remove', x['cut']),
      ])),
    const Divider(height: 20),
    Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('From your wallet', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)), Text('${b['php'] ?? ''}'.isEmpty ? '${b['total']}' : '${b['php']}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Look.priceOn(context)))])),
      FilledButton(onPressed: () => tap(context, {'v': 'Checkout', 'url': b['url']}), child: const Text('Checkout')),
    ]),
  ]);
}

/// Parts of the same page: the choice opens in place.
class _Chips extends StatefulWidget {
  final List<Json> l;
  final ValueChanged<Json> onPage;
  final bool small;
  const _Chips(this.l, this.onPage, {this.small = false});
  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> {
  String? _wait;
  Future<void> _go(Json x) async {
    if (_wait != null || x['on'] == true) return;
    setState(() => _wait = '${x['url']}');
    await openInPlace(context, '${x['url']}', widget.onPage);
    if (mounted) setState(() => _wait = null);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.small ? 38 : 42,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final x in widget.l)
            Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(visualDensity: widget.small ? VisualDensity.compact : null, label: Text('${x['v']}'), selected: _wait == null ? x['on'] == true : _wait == '${x['url']}', onSelected: (_) => _go(x))),
        ]),
      );
}

Future<void> openInPlace(BuildContext context, String url, ValueChanged<Json> onPage) async {
  final u = Uri.parse(url), path = u.hasQuery ? '${u.path}?${u.query}' : u.path;
  try {
    final j = await GkApi.page(path: path);
    if (j['blocks'] is List) { onPage({...j, 'at': path}); } else { Native.open(url); }
  } catch (e) {
    if (context.mounted) Native.say(context, e);
  }
}

class _Find extends StatefulWidget {
  final Json b;
  final ValueChanged<Json> onPage;
  const _Find(this.b, this.onPage);
  @override
  State<_Find> createState() => _FindState();
}

class _FindState extends State<_Find> {
  late final _t = TextEditingController(text: '${widget.b['now'] ?? ''}');
  @override
  void dispose() { _t.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => TextField(
        controller: _t,
        textInputAction: TextInputAction.search,
        onSubmitted: (s) { if (s.trim().isNotEmpty) openInPlace(context, '${widget.b['url']}?${widget.b['n']}=${Uri.encodeQueryComponent(s.trim())}', widget.onPage); },
        decoration: InputDecoration(filled: true, fillColor: Theme.of(context).colorScheme.surface, isDense: true, prefixIcon: const Icon(Icons.search), hintText: '${widget.b['v']}'),
      );
}

/// Simple charts: columns, lines, or shares of a whole. No package needed.
class _Chart extends StatelessWidget {
  final Json b;
  const _Chart(this.b);
  static const _cs = [Color(0xFF2563EB), Color(0xFF15803D), Color(0xFFB45309), Color(0xFF7C3AED), Color(0xFF0891B2), Color(0xFFBE185D)];
  static String short(num v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(1)}M' : v >= 10000 ? '${(v / 1000).round()}K' : v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, labels = [for (final x in (b['labels'] as List? ?? [])) '$x'];
    final series = [for (final s in _maps(b['series'])) (name: '${s['n']}', v: [for (final x in (s['v'] as List? ?? [])) (x as num).toDouble()])];
    if (series.isEmpty || labels.isEmpty) return const SizedBox();
    if (b['k'] == 'share') {
      final v = series.first.v, sum = v.fold<double>(0, (a, x) => a + x), top = v.fold<double>(0, math.max);
      final at = [for (var i = 0; i < math.min(labels.length, v.length); i++) if (v[i] > 0) i]..sort((x, y) => v[y].compareTo(v[x]));
      return Column(children: [
        for (final (n, i) in at.take(8).indexed)
          Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))), const SizedBox(width: 8), Text('${short(v[i])} · ${sum > 0 ? (v[i] * 100 / sum).round() : 0}%', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))]),
            const SizedBox(height: 4),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(minHeight: 8, value: top > 0 ? v[i] / top : 0, color: Look.on(context, _cs[n % _cs.length]), backgroundColor: c.surfaceContainerHighest)),
          ])),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (series.length > 1) Padding(padding: const EdgeInsets.only(bottom: 8), child: Wrap(spacing: 14, runSpacing: 4, children: [for (final (i, s) in series.indexed) Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: Look.on(context, _cs[i]), shape: BoxShape.circle)), const SizedBox(width: 6), Text(s.name, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant))])])),
      Semantics(label: 'Chart', child: SizedBox(height: 150, width: double.infinity, child: CustomPaint(painter: _Paint([for (final s in series) s.v], [for (var i = 0; i < series.length; i++) Look.on(context, _cs[i % _cs.length])], b['k'] == 'line', c.outlineVariant, TextStyle(fontFamily: 'Poppins', fontSize: 11, color: c.onSurfaceVariant))))),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final i in {0, (labels.length - 1) ~/ 2, labels.length - 1}) Flexible(child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant)))]),
    ]);
  }
}

class _Paint extends CustomPainter {
  final List<List<double>> s;
  final List<Color> cs;
  final bool line;
  final Color grid;
  final TextStyle text;
  _Paint(this.s, this.cs, this.line, this.grid, this.text);
  @override
  void paint(Canvas canvas, Size size) {
    final top = math.max(1.0, s.expand((x) => x).fold<double>(0, math.max)), g = Paint()..color = grid..strokeWidth = .8;
    const left = 34.0, head = 8.0;
    final h = size.height - head, w = size.width - left;
    for (final f in const [0.0, .5, 1.0]) {
      final y = head + h * (1 - f);
      canvas.drawLine(Offset(left, y), Offset(size.width, y), g);
      final t = TextPainter(text: TextSpan(text: _Chart.short(top * f), style: text), textDirection: TextDirection.ltr, maxLines: 1)..layout(maxWidth: left - 4);
      t.paint(canvas, Offset(left - 6 - t.width, (y - t.height / 2).clamp(0.0, size.height - t.height)));
    }
    for (final (k, v) in s.indexed) {
      if (v.isEmpty) continue;
      if (!line) {
        final step = w / v.length, p = Paint()..color = cs[k];
        for (final (i, x) in v.indexed) { if (x <= 0) continue; canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(left + step * i + step * .15, head + h * (1 - x / top), step * .7, h * x / top), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)), p); }
        continue;
      }
      Offset at(int i) => Offset(left + (v.length < 2 ? w / 2 : w * i / (v.length - 1)), head + h * (1 - v[i] / top));
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i < v.length; i++) { path.lineTo(at(i).dx, at(i).dy); }
      if (k == 0) canvas.drawPath(Path.from(path)..lineTo(at(v.length - 1).dx, head + h)..lineTo(at(0).dx, head + h)..close(), Paint()..color = cs[k].withValues(alpha: .14));
      canvas.drawPath(path, Paint()..color = cs[k]..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(_Paint o) => o.s != s || o.cs != cs;
}

typedef _Set = ({String path, String title, String sub, IconData icon, int color, String group});

/// Every page of Settings in plain words. The website says which of them this member has.
const _sets = <_Set>[
  (path: '/settings/profile', title: 'Name and basic info', sub: 'Name, sex, birthday, about me', icon: Icons.badge_outlined, color: 0xFF2563EB, group: 'My profile'),
  (path: '/settings/profile/work', title: 'Work', sub: 'Your job and company', icon: Icons.work_outline, color: 0xFFB45309, group: 'My profile'),
  (path: '/settings/profile/location', title: 'Where I live', sub: 'City now and hometown', icon: Icons.place_outlined, color: 0xFFB91C1C, group: 'My profile'),
  (path: '/settings/profile/education', title: 'School', sub: 'Your school and course', icon: Icons.school_outlined, color: 0xFF7C3AED, group: 'My profile'),
  (path: '/settings/profile/social', title: 'Social links', sub: 'Facebook, YouTube and others', icon: Icons.link, color: 0xFF0891B2, group: 'My profile'),
  (path: '/settings/profile/design', title: 'Profile design', sub: 'Background of your profile page', icon: Icons.palette_outlined, color: 0xFFBE185D, group: 'My profile'),
  (path: '/settings/verification', title: 'Get verified', sub: 'Get the check beside your name', icon: Icons.verified_outlined, color: 0xFF2563EB, group: 'My profile'),
  (path: '/badges', title: 'My badges', sub: 'Badges you have and can ask for', icon: Icons.military_tech_outlined, color: 0xFFB45309, group: 'My profile'),
  (path: '/settings', title: 'Email, phone and username', sub: 'How you sign in', icon: Icons.alternate_email, color: 0xFF2563EB, group: 'Sign in and security'),
  (path: '/settings/security/password', title: 'Password', sub: 'Change your password', icon: Icons.lock_outline, color: 0xFF7C3AED, group: 'Sign in and security'),
  (path: '/settings/security/sessions', title: 'My devices', sub: 'See where you are signed in', icon: Icons.devices, color: 0xFF0F766E, group: 'Sign in and security'),
  (path: '/settings/security/two-factor', title: 'Two-step sign in', sub: 'A code besides your password', icon: Icons.phonelink_lock, color: 0xFF15803D, group: 'Sign in and security'),
  (path: '/settings/linked', title: 'Linked accounts', sub: 'Sign in with Google and others', icon: Icons.account_tree_outlined, color: 0xFF475569, group: 'Sign in and security'),
  (path: '/settings/privacy', title: 'Privacy', sub: 'Who can see and message you', icon: Icons.visibility_outlined, color: 0xFF0369A1, group: 'Privacy and alerts'),
  (path: '/settings/blocking', title: 'Blocked people', sub: 'Block, see and unblock', icon: Icons.block, color: 0xFFB91C1C, group: 'Privacy and alerts'),
  (path: '/settings/notifications', title: 'Notifications', sub: 'What we tell you about', icon: Icons.notifications_none, color: 0xFFB45309, group: 'Privacy and alerts'),
  (path: '/content/plugins/gk-ai-reply/seller.php', title: 'AI auto-reply', sub: 'Answers buyers while you are offline', icon: Icons.smart_toy_outlined, color: 0xFF7C3AED, group: 'Privacy and alerts'),
  (path: '/settings/membership', title: 'Membership', sub: 'Your plan', icon: Icons.workspace_premium_outlined, color: 0xFFB45309, group: 'Money'),
  (path: '/settings/monetization', title: 'Earn from my content', sub: 'Paid chat, calls and subscribers', icon: Icons.savings_outlined, color: 0xFF15803D, group: 'Money'),
  (path: '/settings/monetization/coupons', title: 'Coupons', sub: 'Discounts for your subscribers', icon: Icons.local_offer_outlined, color: 0xFFBE185D, group: 'Money'),
  (path: '/settings/monetization/payments', title: 'Withdraw earnings', sub: 'Ask for a payout', icon: Icons.payments_outlined, color: 0xFF0F766E, group: 'Money'),
  (path: '/settings/monetization/earnings', title: 'Earnings', sub: 'What you earned so far', icon: Icons.trending_up, color: 0xFF2563EB, group: 'Money'),
  (path: '/settings/bank', title: 'Bank transfers', sub: 'Payments you sent by bank', icon: Icons.account_balance_outlined, color: 0xFF475569, group: 'Money'),
  (path: '/settings/addresses', title: 'My addresses', sub: 'For deliveries and orders', icon: Icons.home_outlined, color: 0xFFB91C1C, group: 'Money'),
  (path: '/settings/storage', title: 'Storage', sub: 'Space used and how to free it', icon: Icons.cloud_outlined, color: 0xFF0369A1, group: 'My data'),
  (path: '/settings/information', title: 'Download my information', sub: 'A copy of what you shared', icon: Icons.download_outlined, color: 0xFF0F766E, group: 'My data'),
  (path: '/settings/delete', title: 'Delete my account', sub: 'This cannot be undone', icon: Icons.person_remove_outlined, color: 0xFFB91C1C, group: 'My data'),
];

/// The plain name and first line of a settings page, for the top of that page.
({String title, String sub, IconData icon, Color color})? settingsHead(String path) {
  final p = path.split('?').first.replaceAll(RegExp(r'/+$'), '');
  for (final s in _sets) { if (s.path == p) return (title: s.title, sub: s.sub, icon: s.icon, color: Color(s.color)); }
  return switch (p) {
    '/contacts' => (title: 'Help and contact', sub: 'Write to the GoKonek team.', icon: Icons.mail_outline, color: const Color(0xFF0369A1)),
    '/static/privacy' => (title: 'Privacy policy', sub: 'What we keep, why, and what you can ask for.', icon: Icons.privacy_tip_outlined, color: const Color(0xFF0F766E)),
    '/support/tickets/new' => (title: 'New ticket', sub: 'Tell us what happened, step by step.', icon: Icons.support_agent, color: const Color(0xFF0369A1)),
    '/wallet/payments' => (title: 'Withdraw', sub: 'Ask for your money. The team sends it by hand.', icon: Icons.account_balance_outlined, color: const Color(0xFF15803D)),
    '/badge-store/checkout' => (title: 'Checkout', sub: 'Check your order, then pay from your wallet.', icon: Icons.shopping_cart_outlined, color: const Color(0xFF2563EB)),
    _ => null,
  };
}

/// Drops what the website repeats on these pages: its "Back" link, and the title once more inside the first card.
List tidyAccount(String path, String title, List l) {
  if (settingsHead(path) == null) return l;
  final last = title.split(' › ').last.trim().toLowerCase();
  bool twice(dynamic b, List rest) => b is Map && b['t'] == 'p' && b['url'] == null && ('${b['v']}'.toLowerCase() == last || (rest.length > 1 && '${b['v']}'.length < 28 && !'${b['v']}'.contains('.') && rest[1] is Map && (rest[1] as Map)['t'] == 'form'));
  final out = [for (final b in l) if (!(b is Map && b['t'] == 'p' && RegExp(r'^Back to settings$', caseSensitive: false).hasMatch('${b['v']}'.trim()))) b];
  final i = out.indexWhere((b) => b is Map && b['t'] == 'card');
  if (i >= 0) {
    final v = [...((out[i] as Map)['v'] as List)];
    if (v.isNotEmpty && twice(v.first, v)) { v.removeAt(0); out[i] = {..._m(out[i]), 'v': v}; }
  }
  // the list of all settings has its own page
  return [for (final b in out) if (!(path.split('?').first == '/settings' && b is Map && b['t'] == 'links')) b];
}

/// Settings, in five plain groups, with a search box.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<Json>? _l;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final j = await Saved.read('p_/settings');
    if (mounted && _l == null && j != null) _take(j);
    await _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final j = await GkApi.page(path: '/settings');
      if (!mounted) return;
      if (j['blocks'] is! List) throw GkError('${j['error'] ?? 'This page is not available.'}');
      _take(j);
      Saved.page('p_/settings', j);
    } catch (_) {
      if (mounted && _l == null) setState(() => _error = 'No connection. Tap to try again');
    }
  }

  void _take(Json j) {
    final l = [for (final b in _maps(j['blocks'])) if (b['t'] == 'links') ..._maps(b['v'])];
    if (l.isNotEmpty) setState(() => _l = l);
  }

  List<_Set> get _items {
    final out = <_Set>[], left = [...?_l];
    String path(Json x) => Uri.tryParse('${x['url']}')?.path.replaceAll(RegExp(r'/+$'), '') ?? '';
    for (final s in _sets) {
      final i = left.indexWhere((x) => s.path == '/badges' ? path(x).endsWith('/badges') : path(x) == s.path);
      if (i < 0 && s.path != '/settings') continue;
      final u = i < 0 ? '${AppConfig.site}/settings?form=1' : '${left.removeAt(i)['url']}';
      out.add((path: u, title: s.title, sub: s.sub, icon: s.icon, color: s.color, group: s.group));
    }
    for (final x in left) { out.add((path: '${x['url']}', title: '${x['v']}', sub: '', icon: Icons.tune, color: 0xFF475569, group: 'More')); }
    return [for (final s in out) if (!StoreRules.isBlocked(Uri.parse(s.path))) s];
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, me = Native.me.value, q = _q.trim().toLowerCase();
    final l = [for (final s in _items) if (q.isEmpty || '${s.title} ${s.sub} ${s.group}'.toLowerCase().contains(q)) s], groups = {for (final s in l) s.group};
    return Scaffold(
      backgroundColor: pageGrey(context),
      appBar: AppBar(title: const Text('Settings')),
      body: _l == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text(_error!, textAlign: TextAlign.center)))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(12, 12, 12, 40), children: [
                if ('${me['name'] ?? ''}'.isNotEmpty && q.isEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: Look.card(context),
                    child: Row(children: [
                      Avatar('${me['avatar'] ?? ''}', 28),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${me['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.25))),
                      const SizedBox(width: 8),
                      FilledButton.tonal(onPressed: () => Native.open('${AppConfig.site}/settings/profile'), child: const Text('Edit')),
                    ]),
                  ),
                TextField(onChanged: (s) => setState(() => _q = s), decoration: InputDecoration(filled: true, fillColor: c.surface, isDense: true, prefixIcon: const Icon(Icons.search), hintText: 'Search settings')),
                const SizedBox(height: 14),
                if (l.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Nothing found. Try another word.', textAlign: TextAlign.center)),
                for (final g in groups) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 8), child: Text(g, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    clipBehavior: Clip.antiAlias,
                    decoration: Look.card(context),
                    child: Material(type: MaterialType.transparency, child: Column(children: [
                      for (final s in l) if (s.group == g)
                        InkWell(
                          onTap: () => Native.open(s.path),
                          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [
                            SoftIcon(s.icon, Color(s.color)),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                              if (s.sub.isNotEmpty) Text(s.sub, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant)),
                            ])),
                            Icon(Icons.chevron_right, color: c.onSurfaceVariant),
                          ])),
                        ),
                    ])),
                  ),
                ],
              ]),
            ),
    );
  }
}
