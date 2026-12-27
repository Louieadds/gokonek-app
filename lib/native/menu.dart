import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../store_rules.dart';
import 'api.dart';
import 'explore.dart';
import 'look.dart';
import 'pages.dart' show chooseAs, useAs;
import 'widgets.dart';

/// One line of "My account": the website's own menu link, tidied. [value] is what stands behind the colon (Wallet : ₱100).
typedef AccountLink = ({String label, String value, String url, IconData icon, Color color});

/// The member's own menu as the website sends it, without icon words, without what Create already has.
({String profile, String name, List<AccountLink> links}) tidyMenu(List<MenuLink> l) {
  var profile = '', name = '';
  final out = <AccountLink>[], seen = <String>{};
  for (final x in l) {
    final path = (Uri.tryParse(x.url)?.path ?? '').replaceAll(RegExp(r'/+$'), '');
    if (const {'/live', '/blogs/new', '/ads/new', '/signout'}.contains(path) || StoreRules.isBlocked(Uri(path: path)) || !seen.add(path)) continue;
    // the website draws some icons with a word: "support Support Center"
    var t = x.label.replaceAll(RegExp(r'\s+'), ' ').trim(), v = '';
    final w = t.split(' ');
    if (w.length > 1 && w[0] == w[0].toLowerCase() && w[1].toLowerCase() == w[0]) t = w.skip(1).join(' ');
    final m = RegExp(r'^(.+?) ?: ?(.+)$').firstMatch(t);
    if (m != null) { t = m[1]!.trim(); v = m[2]!.trim(); }
    if (path == '/support') t = 'Help and support'; // tickets, and writing to the team, in one place
    final at = _known.where((k) => path == k.$1).firstOrNull;
    if (at == null && profile.isEmpty && RegExp(r'^/[A-Za-z0-9._]+$').hasMatch(path) && !const {'/support', '/search', '/people'}.contains(path) && !modules.any((m) => Uri.parse(m.url).path.startsWith(path))) { profile = x.url; name = t; continue; }
    out.add((label: t, value: v, url: x.url, icon: at?.$2 ?? x.icon, color: Color(at?.$3 ?? 0xFF2563EB)));
  }
  return (profile: profile, name: name, links: out);
}

const _known = <(String, IconData, int)>[
  ('/wallet', Icons.account_balance_wallet_outlined, 0xFF15803D), ('/settings/membership', Icons.workspace_premium_outlined, 0xFFB45309), ('/packages', Icons.workspace_premium_outlined, 0xFFB45309), ('/statistics', Icons.insights, 0xFF7C3AED),
  ('/support', Icons.support_agent, 0xFF0369A1), ('/badge-store', Icons.verified_outlined, 0xFF2563EB), ('/settings', Icons.settings_outlined, 0xFF475569), ('/admincp', Icons.admin_panel_settings_outlined, 0xFFB91C1C), ('/modcp', Icons.shield_outlined, 0xFFB91C1C),
  ('/search', Icons.search, 0xFF2563EB), ('/people/friend_requests', Icons.group_add_outlined, 0xFF0F766E),
];

/// Small coloured buttons, four in a row. Used by Menu, Create and Explore, so they look the same everywhere.
class TileGrid extends StatelessWidget {
  final List<(IconData, String, Color, VoidCallback)> l;
  const TileGrid(this.l, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) => Wrap(runSpacing: 4, children: [
        for (final x in l) SizedBox(width: (box.maxWidth / 4).floorToDouble(), child: InkWell(borderRadius: BorderRadius.circular(14), onTap: x.$4, child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(color: Look.on(context, x.$3).withValues(alpha: .13), borderRadius: BorderRadius.circular(16)), child: Icon(x.$1, color: Look.on(context, x.$3), size: 27)),
          const SizedBox(height: 6),
          Text(x.$2, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
        ])))),
      ]));
}

Future<void> showCreate(BuildContext context, ValueChanged<CreateItem> pick) => showModalBottomSheet<void>(
      context: context, showDragHandle: true, isScrollControlled: true, useSafeArea: true,
      builder: (ctx) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.fromLTRB(6, 0, 6, 8), child: Text('Create', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        TileGrid([for (final it in createItems) (it.icon, it.label, AppConfig.brand, () { Navigator.pop(ctx); pick(it); })]),
      ]))),
    );

/// Menu: the member, every part of the site, the account, and the app's own switches. The same in the app and in the mobile view.
Future<void> showAppMenu(BuildContext context, {required List<MenuLink> links, required ValueChanged<String> open, required ValueListenable<bool> dark, required VoidCallback onDark, bool signedIn = true, List<(IconData, String, VoidCallback)> app = const []}) {
  SiteMenu.load();
  return showModalBottomSheet<void>(
    context: context, showDragHandle: true, isScrollControlled: true, useSafeArea: true, backgroundColor: pageGrey(context),
    builder: (ctx) => DraggableScrollableSheet(expand: false, initialChildSize: .85, maxChildSize: 1, builder: (ctx, scroll) => ValueListenableBuilder(valueListenable: SiteMenu.now, builder: (_, __, ___) {
      final me = tidyMenu(links), who = Native.me.value, g = SiteMenu.groups, c = Theme.of(ctx).colorScheme;
      final name = '${who['name'] ?? ''}'.isNotEmpty ? '${who['name']}' : me.name;
      void go(String u) { Navigator.pop(ctx); open(u); }
      Widget card(List<Widget> l, {EdgeInsets pad = const EdgeInsets.fromLTRB(6, 12, 6, 8)}) => Container(margin: const EdgeInsets.fromLTRB(10, 0, 10, 10), decoration: Look.card(ctx), clipBehavior: Clip.antiAlias, child: Material(type: MaterialType.transparency, child: Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l))));
      Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 4), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)));
      Widget row(IconData i, String t, VoidCallback f, {Color? color, String value = '', bool red = false}) => ListTile(
            dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10), minVerticalPadding: 6,
            leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: (red ? c.error : color == null ? c.onSurfaceVariant : Look.on(ctx, color)).withValues(alpha: .13), borderRadius: BorderRadius.circular(11)), child: Icon(i, size: 20, color: red ? c.error : color == null ? c.onSurfaceVariant : Look.on(ctx, color))),
            title: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: red ? c.error : null)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (value.isNotEmpty) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 130), child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.onSurfaceVariant))), Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant)]),
            onTap: f,
          );
      const first = ['Explore', 'Mine', 'Advertising'];
      return ListView(controller: scroll, padding: EdgeInsets.only(bottom: 20 + MediaQuery.of(ctx).padding.bottom), children: [
        if (name.isNotEmpty) card([
          ListTile(
            leading: Avatar('${who['avatar'] ?? ''}', 24),
            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            subtitle: const Text('See your profile'), trailing: const Icon(Icons.chevron_right),
            onTap: () => go(me.profile.isNotEmpty ? me.profile : '${AppConfig.site}/settings/profile'),
          ),
          // the pages this member may post for
          if (Native.as.value.isNotEmpty) row(Icons.switch_account_outlined, 'Switch back to $name', () { Navigator.pop(ctx); useAs({}); }, color: AppConfig.brand)
          else if ((who['pages'] as List? ?? const []).isNotEmpty) row(Icons.switch_account_outlined, 'Use GoKonek as a page', () { Navigator.pop(ctx); chooseAs(context); }, color: AppConfig.brand),
        ], pad: const EdgeInsets.symmetric(vertical: 4)),
        for (final k in [...first, ...g.keys.where((k) => !first.contains(k))]) if (g[k] != null) card([head(k), TileGrid([for (final m in g[k]!) (m.icon, m.label, m.color, () => go(m.url))])]),
        card([
          head('My account'),
          for (final l in me.links) row(l.icon, l.label, () => go(l.url), color: l.color, value: l.value),
          // the website's own list mostly has it already, under one address or another
          if (!me.links.any((l) => l.label.toLowerCase() == 'settings' || Uri.parse(l.url).path == '/settings')) row(Icons.settings_outlined, 'Settings', () => go('${AppConfig.site}/settings'), color: const Color(0xFF475569)),
        ]),
        card([
          head('App'),
          ValueListenableBuilder<bool>(valueListenable: dark, builder: (_, on, __) => SwitchListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10), secondary: Container(width: 36, height: 36, decoration: BoxDecoration(color: c.onSurfaceVariant.withValues(alpha: .13), borderRadius: BorderRadius.circular(11)), child: Icon(on ? Icons.dark_mode : Icons.dark_mode_outlined, size: 20, color: c.onSurfaceVariant)), title: const Text('Dark mode', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), value: on, onChanged: (_) => onDark())),
          for (final a in app) row(a.$1, a.$2, () { Navigator.pop(ctx); a.$3(); }),
          row(Icons.privacy_tip_outlined, 'Privacy policy', () => go('${AppConfig.site}/static/privacy')),
          // members have it above, as Help and support; the form stays for who cannot open a ticket
          if (!me.links.any((l) => l.label == 'Help and support')) row(Icons.help_outline, 'Help and contact', () => go('${AppConfig.site}/contacts')),
          // App Store rule 5.1.1(v): members can delete their account from inside the app (gokonek.com's own page)
          if (signedIn) row(Icons.person_remove_outlined, 'Delete my account', () => go('${AppConfig.site}/settings/delete'), red: true),
          if (signedIn) row(Icons.logout, 'Sign out', () => go('${AppConfig.site}/signout'), red: true),
        ]),
      ]);
    })),
  );
}
