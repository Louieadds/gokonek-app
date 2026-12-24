import 'dart:io' show Platform;

/// App Store rule 3.1.1: inside an iPhone app, digital things (memberships, badges, boosts, ads, GoMatch Premium,
/// wallet top-ups and paid plans of the modules) may only be sold with Apple's In-App Purchase.
/// Until In-App Purchase is added, the iPhone app simply does not show them. Android and the website are unchanged.
/// Real-world goods and services (Marketplace items, vehicles, property, GoStay stays, event tickets) stay available.
class StoreRules {
  static bool get active => Platform.isIOS;

  /// Whole pages that sell digital things. Matched against the path of gokonek.com pages.
  static final _blocked = <RegExp>[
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

  static bool isBlocked(Uri u) => active && _blocked.any((r) => r.hasMatch(u.path.toLowerCase()));

  /// Hides the buttons and links that lead to those purchases (also ones added to the page later).
  static const css = r'''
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
  static const notice = 'This isn’t available in the iPhone app.';
}
