import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// App Store rule 3.1.1 and the Google Play payments rule: digital things may only be sold inside an app with the store's own
/// billing. GoKonek takes payments by itself, so the apps simply do not show them. The website is unchanged.
/// iPhone: memberships, badges, boosts, ads, GoMatch Premium, wallet top-ups and paid plans of the modules.
/// Android: badges, memberships (GoMatch Premium too) and the GoServices plans (owner's choice, Dec 26, 2026).
/// Real-world goods and services (Marketplace items, vehicles, property, GoStay stays, event tickets) stay available.
class StoreRules {
  /// The iPhone app. Everything else, the mobile view too, follows the Android list.
  static bool iphone = !kIsWeb && Platform.isIOS;

  static final _android = <RegExp>[
    RegExp(r'^/(packages|upgraded)(/|$)'),
    RegExp(r'^/badge-store(/|$)'),
    RegExp(r'^/agarwood/badges(/|$)'),
    RegExp(r'^/gomatch/premium(/|$)'),
    RegExp(r'^/goservices/(plans|sponsor|billing|receipt)(/|$)'),
  ];

  /// Whole pages that sell digital things. Matched against the path of gokonek.com pages.
  static final _iphone = <RegExp>[
    RegExp(r'^/(packages|upgraded)(/|$)'),
    RegExp(r'^/wallet(/|$)'),
    RegExp(r'^/badge-store(/|$)'),
    RegExp(r'^/agarwood/badges(/|$)'),
    RegExp(r'^/gomatch/premium(/|$)'),
    RegExp(r'^/ads(/|$)'),
    RegExp(r'^/boosted(/|$)'),
    RegExp(r'^/gobusiness/(billing|billing-refunds|billing-proof|payment-return|sponsor-event)(/|$)'),
    RegExp(r'^/goproperty/(plans|checkout|advertise|promote)(/|$)'),
    RegExp(r'^/goproperty/dashboard/(promote|billing|plan|plans)(/|$)'),
    RegExp(r'^/goauto/(packages|checkout|payment|create-ad)(/|$)'),
    RegExp(r'^/goservices/(plans|sponsor|billing|receipt)(/|$)'),
    // any module: these words as a whole part of the address
    RegExp(r'/(upgrade|premium|topup|top-up|recharge|add-funds|buy-coins|coins)(/|$)'),
  ];

  static bool isBlocked(Uri u) => (iphone ? _iphone : _android).any((r) => r.hasMatch(u.path.toLowerCase()));
  static bool _bad(Object? url) => url is String && url.isNotEmpty && isBlocked(Uri.tryParse(url) ?? Uri());

  /// The blocks of a page read from the website, without the buttons and links that lead to those purchases.
  static List clean(List l) => [
        for (final b in l)
          if (b is! Map) b
          else if (!_bad(b['url'])) {
            ...b,
            if (b['v'] is List) 'v': clean(b['v'] as List),
            if (b['btn'] is Map && _bad((b['btn'] as Map)['url'])) 'btn': null,
          },
      ].where((b) => b is! Map || !(const {'links', 'ul', 'list'}.contains(b['t']) && b['v'] is List && (b['v'] as List).isEmpty)).toList();

  /// Hides the buttons and links that lead to those purchases (also ones added to the page later).
  static String get css => iphone ? _iphoneCss : _androidCss;
  static const _androidCss = r'''
a[href*="/packages"], a[href*="/upgraded"], a[href*="/badge-store"], a[href*="/agarwood/badges"], a[href*="/gomatch/premium"],
a[href*="/goservices/plans"], a[href*="/goservices/sponsor"], a[href*="/goservices/billing"], .bs-btn-checkout
{ display: none !important; }
''';
  static const _iphoneCss = r'''
a[href*="/packages"], a[href*="/upgraded"], a[href*="/wallet"], a[href*="/badge-store"],
a[href*="/agarwood/badges"], a[href*="/gomatch/premium"], a[href$="/ads"], a[href$="/ads/"], a[href*="/ads/new"],
a[href*="/boosted"], a[href*="/gobusiness/billing"], a[href*="/gobusiness/sponsor-event"],
a[href*="/goproperty/plans"], a[href*="/goproperty/checkout"], a[href*="/goproperty/advertise"], a[href*="/goproperty/promote"],
a[href*="/goauto/packages"], a[href*="/goauto/checkout"], a[href*="/goauto/payment"], a[href*="/goauto/create-ad"],
a[href*="/goservices/plans"], a[href*="/goservices/sponsor"], a[href*="/goservices/billing"],
.js_boost-post, .js_boost-page, .js_boost-group, .js_boost-event,
[data-url*="monetization/controller.php?do=get_plans"],
.gkvs-pay, .js_bs_addfunds, .bs-btn-checkout
{ display: none !important; }
''';

  /// Sentence shown when a hidden page is opened from a link we could not hide. Neutral on purpose (no "buy it elsewhere").
  static const notice = 'This isn’t available in the app.';
}
