import 'package:flutter/material.dart';

/// Everything you may want to change about the app lives here.
class AppConfig {
  static const appName = 'GoKonek';
  static const site = 'https://gokonek.com';

  /// Hosts that open inside the app. Anything else opens in the phone's browser or app.
  static const insideHosts = ['gokonek.com', 'www.gokonek.com', 'gokonek-media.b-cdn.net'];

  /// Added to the browser user agent so the website can tell it is running in the app.
  static const userAgentTag = 'GoKonekApp/1.0';

  /// Social sign-in (Google, Facebook...) runs in the phone's browser through this page, then comes back with a one-time code.
  static const appLoginPage = '$site/app-login.php';
  static const deepLinkScheme = 'gokonekapp';

  static const brand = Color(0xFF8E1230);
  static const ink = Color(0xFF16141B);
}

class AppTab {
  final String label;
  final IconData icon;
  final IconData iconOn;
  final String url;
  /// Paths that light up this tab.
  final List<String> match;
  const AppTab(this.label, this.icon, this.iconOn, this.url, this.match);
}

const tabs = <AppTab>[
  AppTab('Home', Icons.home_outlined, Icons.home, '${AppConfig.site}/', []),
  AppTab('GoAuto', Icons.directions_car_outlined, Icons.directions_car, '${AppConfig.site}/goauto/', ['/goauto']),
  AppTab('GoProperty', Icons.apartment_outlined, Icons.apartment, '${AppConfig.site}/goproperty/', ['/goproperty']),
  AppTab('Messages', Icons.chat_bubble_outline, Icons.chat_bubble, '${AppConfig.site}/messages', ['/messages']),
];

class MenuLink {
  final String label;
  final IconData icon;
  final String url;
  const MenuLink(this.label, this.icon, this.url);
}

const menuLinks = <MenuLink>[
  MenuLink('GoBusiness', Icons.storefront_outlined, '${AppConfig.site}/gobusiness'),
  MenuLink('AgarwoodHub', Icons.park_outlined, '${AppConfig.site}/agarwood'),
  MenuLink('Search', Icons.search, '${AppConfig.site}/search/'),
  MenuLink('Live', Icons.videocam_outlined, '${AppConfig.site}/live'),
  MenuLink('Friend requests', Icons.group_add_outlined, '${AppConfig.site}/people/friend_requests'),
  MenuLink('Settings', Icons.settings_outlined, '${AppConfig.site}/settings'),
];
