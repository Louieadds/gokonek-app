import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Everything you may want to change about the app lives here.
class AppConfig {
  /// Firebase project GoKonek (gokonek-f126a): Android app com.gokonek.beta, or com.gokonek.app for the Play Store build
  /// (--dart-define=PLAY_STORE=true). These are public app identifiers, not secrets.
  static const firebase = FirebaseOptions(
    apiKey: 'AIzaSyBbuUhWL8PVm0Vygg7Y9TH6K3Z1QtnNSiM',
    appId: bool.fromEnvironment('PLAY_STORE') ? '1:386255337785:android:976dbd3ad804c290fb10e8' : '1:386255337785:android:d887c4e3dc5862f8fb10e8',
    messagingSenderId: '386255337785',
    projectId: 'gokonek-f126a',
    storageBucket: 'gokonek-f126a.firebasestorage.app',
  );

  /// iPhone push: Firebase project gokonek-f126a › Add app › iOS (bundle id com.gokonek.app), then the iOS build passes
  /// FB_IOS_APP_ID and FB_IOS_API_KEY (GitHub secrets). Until then the iPhone app runs without push.
  static const firebaseIos = FirebaseOptions(
    apiKey: String.fromEnvironment('FB_IOS_API_KEY'),
    appId: String.fromEnvironment('FB_IOS_APP_ID'),
    messagingSenderId: '386255337785',
    projectId: 'gokonek-f126a',
    storageBucket: 'gokonek-f126a.firebasestorage.app',
    iosBundleId: 'com.gokonek.app',
  );
  static const iosPush = String.fromEnvironment('FB_IOS_APP_ID') != '';

  static const appName = 'GoKonek';
  static const site = 'https://gokonek.com';

  /// Hosts that open inside the app. Anything else opens in the phone's browser or app.
  static const insideHosts = ['gokonek.com', 'www.gokonek.com', 'gokonek-media.b-cdn.net'];

  /// Added to the browser user agent so the website can tell it is running in the app.
  static const userAgentTag = 'GoKonekApp/1.0';

  /// Social sign-in (Google, Facebook...) runs in the phone's browser through this page, then comes back with a one-time code.
  static const appLoginPage = '$site/app-login.php';
  static const deepLinkScheme = 'gokonekapp';

  static const brand = Color(0xFF2563EB); // the blue of gokonek.com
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
  AppTab('Reels', Icons.slow_motion_video_outlined, Icons.slow_motion_video, '${AppConfig.site}/reels', ['/reels']),
  // index 2 is the Create (+) button, index 4 is Menu
  AppTab('Messages', Icons.chat_bubble_outline, Icons.chat_bubble, '${AppConfig.site}/messages', ['/messages']),
];

class MenuLink {
  final String label;
  final IconData icon;
  final String url;
  const MenuLink(this.label, this.icon, this.url);
}

class Module {
  final String label;
  final IconData icon;
  final String url;
  final Color color;
  const Module(this.label, this.icon, this.url, this.color);
}

const modules = <Module>[
  Module('GoAuto', Icons.directions_car_filled, '${AppConfig.site}/goauto/', Color(0xFF8E1230)),
  Module('GoProperty', Icons.apartment, '${AppConfig.site}/goproperty/', Color(0xFF0E7A43)),
  Module('GoBusiness', Icons.storefront, '${AppConfig.site}/gobusiness', Color(0xFF3F4FB8)),
  Module('AgarwoodHub', Icons.park, '${AppConfig.site}/agarwood', Color(0xFF8A5532)),
  Module('GoServices', Icons.home_repair_service, '${AppConfig.site}/goservices/', Color(0xFF4D61CF)),
  Module('GoEvents', Icons.event, '${AppConfig.site}/goevents/', Color(0xFFB4491F)),
  Module('Marketplace', Icons.shopping_bag, '${AppConfig.site}/market', Color(0xFF0369A1)),
];

/// What the Create (+) button offers. `modal` opens gokonek.com's own create window; `url` opens a page.
class CreateItem {
  final String label;
  final IconData icon;
  final String? modal;
  final String? url;
  const CreateItem(this.label, this.icon, {this.modal, this.url});
}

const createItems = <CreateItem>[
  CreateItem('Post', Icons.edit_note, modal: 'posts/publisher.php'),
  CreateItem('Story', Icons.amp_stories_outlined, modal: 'posts/story.php?do=create'),
  CreateItem('Live', Icons.videocam_outlined, url: '${AppConfig.site}/live'),
  CreateItem('Product', Icons.sell_outlined, modal: 'posts/product.php?do=create'),
  CreateItem('Sell a vehicle', Icons.directions_car_outlined, url: '${AppConfig.site}/goauto/post'),
  CreateItem('Offer a service', Icons.home_repair_service_outlined, url: '${AppConfig.site}/goservices/post'),
  CreateItem('Blog', Icons.article_outlined, url: '${AppConfig.site}/blogs/new'),
  CreateItem('Ads', Icons.campaign_outlined, url: '${AppConfig.site}/ads/new'),
  CreateItem('Page', Icons.flag_outlined, modal: 'modules/add.php?type=page'),
  CreateItem('Group', Icons.groups_outlined, modal: 'modules/add.php?type=group'),
  CreateItem('Event', Icons.event_outlined, modal: 'modules/add.php?type=event'),
];

/// Shown in Menu when the page has not sent the member's own menu yet.
const menuLinks = <MenuLink>[
  MenuLink('Search', Icons.search, '${AppConfig.site}/search'),
  MenuLink('Friend requests', Icons.group_add_outlined, '${AppConfig.site}/people/friend_requests'),
  MenuLink('Wallet', Icons.account_balance_wallet_outlined, '${AppConfig.site}/wallet'),
  MenuLink('Settings', Icons.settings_outlined, '${AppConfig.site}/settings'),
];
