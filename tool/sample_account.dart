// Made-up account pages, for the automatic tests and the mobile view.
import 'package:gokonek_app/native/api.dart';

const _site = 'https://gokonek.com';

/// The pages behind Menu > My account, as gkapp/account.php sends them.
Json? accountSample(String path) {
  final p = path.split('?').first, q = Uri.parse(path).queryParameters;
  Json row(String t, String s, String i, String c, String u, [Json more = const {}]) => {'title': t, 'sub': s, 'icon': i, 'color': c, 'url': u.isEmpty ? '' : '$_site$u', ...more};
  Json ok(String t, List b) => {'ok': true, 'title': t, 'blocks': b};
  Json form(String title, List fields, [String save = 'Save Changes']) => {'t': 'card', 'v': [{'t': 'p', 'v': title}, {'t': 'form', 'v': {'kind': 'site', 'url': '$_site/sample', 'files': false, 'title': '', 'fields': fields, 'buttons': [{'n': '', 'v': '', 'label': save}]}}]};
  switch (p) {
    case '/settings':
      if (q['form'] == '1') return ok('Settings › Account Settings', [form('Account Settings', [{'n': 'email', 'type': 'email', 'label': 'Email Address', 'v': 'you@example.com'}, {'n': 'phone', 'type': 'tel', 'label': 'Phone Number', 'v': '0917 000 0000'}, {'n': 'username', 'type': 'text', 'label': 'Username', 'v': 'you'}])]);
      return ok('Settings › Account Settings', [{'t': 'links', 'v': [for (final (n, u) in const [('Basic', 'profile'), ('Work', 'profile/work'), ('Location', 'profile/location'), ('Education', 'profile/education'), ('Social Links', 'profile/social'), ('Design', 'profile/design'), ('Password', 'security/password'), ('Manage Sessions', 'security/sessions'), ('Two-Factor Authentication', 'security/two-factor'), ('Notifications', 'notifications'), ('Verification', 'verification'), ('Privacy', 'privacy'), ('Blocking', 'blocking'), ('Linked Accounts', 'linked'), ('Membership', 'membership'), ('Settings', 'monetization'), ('Coupons', 'monetization/coupons'), ('Payments', 'monetization/payments'), ('Earnings', 'monetization/earnings'), ('Bank Transfers', 'bank'), ('Your Addresses', 'addresses'), ('Your Information', 'information'), ('Storage Management', 'storage'), ('Delete Account', 'delete')]) {'v': n, 'url': '$_site/settings/$u'}, {'v': 'AI auto-reply', 'url': '$_site/content/plugins/gk-ai-reply/seller.php'}, {'v': 'Badges & Verification', 'url': '$_site/you/badges'}]}]);
    case '/settings/profile':
      return ok('Settings › Edit Profile', [{'t': 'p', 'v': 'Back To Settings'}, form('Basic', [{'n': 'firstname', 'type': 'text', 'label': 'First Name', 'v': 'Sample'}, {'n': 'lastname', 'type': 'text', 'label': 'Last Name', 'v': 'Member'}, {'n': 'gender', 'type': 'pick', 'label': 'I am', 'v': '2', 'opts': [['1', 'Male'], ['2', 'Female']]}, {'n': 'rel', 'type': 'pick', 'label': 'Relationship Status', 'v': 'single', 'opts': [['single', 'Single'], ['married', 'Married']]}, {'n': 'about', 'type': 'long', 'label': 'About Me', 'v': 'Laptop repair and coffee.'}])]);
    case '/settings/storage':
      return ok('Settings › Storage', [
        {'t': 'hero', 'icon': 'cloud', 'color': '#0369A1', 'v': '1.51 GB of 6 GB used', 'sub': '4.49 GB free'}, {'t': 'meters', 'v': [{'v': '25% of your space is used', 'used': 25, 'of': 100, 'pct': true, 'icon': 'cloud', 'url': ''}]},
        {'t': 'btn', 'v': 'Free up space', 'main': true, 'url': '$_site/settings/storage?free=1'}, {'t': 'h', 'l': 2, 'v': 'What is using your space'},
        {'t': 'meters', 'v': [for (final x in const [('Photos · 17.06 MB', 'image', 1), ('Videos & reels · 1.48 GB', 'video', 98), ('Audio & music · 1 MB', 'music', 0), ('Files & docs · 6.1 MB', 'file', 1)]) {'v': x.$1, 'icon': x.$2, 'used': x.$3, 'of': 100, 'pct': true, 'url': ''}]},
        {'t': 'h', 'l': 2, 'v': 'Where your space comes from'}, {'t': 'kv', 'v': [['Free account storage', '1 GB'], ['From your membership', '+5 GB']]},
      ]);
    case '/settings/security/sessions':
      final out = {'post': '$_site/x', 'body': {'handle': 'session', 'id': '1'}, 'ask': 'Sign out this device?', 'reload': true};
      return ok('Settings › My devices', [
        {'t': 'p', 'soft': true, 'v': 'These devices are signed in to your account. Sign out any that you do not know, then change your password.'}, {'t': 'btn', 'v': 'Sign out on every device (2)', 'main': false, 'red': true, ...out},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Phone or app on Android'}, {'t': 'p', 'soft': true, 'v': 'This device · Signed in 2 hr ago\nIP address 203.0.113.4'}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Chrome on Windows 10'}, {'t': 'p', 'soft': true, 'v': 'Signed in 3d ago\nIP address 203.0.113.9'}, {'t': 'btn', 'v': 'Sign out this device', 'main': false, ...out}]},
      ]);
    case '/settings/blocking':
      final f = q['find'] ?? '';
      Json who(String n, String u, String d) => {'title': n, 'sub': '@$u', 'image': 'https://gokonek.com/sample.jpg', 'badge': '', 'url': '$_site/$u', 'btn': {'v': d == 'block' ? 'Block' : 'Unblock', 'post': '$_site/includes/ajax/users/connect.php', 'body': {'do': d, 'id': '22', 'uid': '0'}, 'reload': true, if (d == 'block') 'ask': 'Block $n?'}};
      return ok('Settings › Blocked people', [
        {'t': 'h', 'l': 2, 'v': 'Block someone'}, {'t': 'find', 'v': 'Type a name or username', 'url': '$_site/settings/blocking', 'n': 'find', 'now': f},
        if (f.isNotEmpty) {'t': 'list', 'v': [who('Ana Reyes', 'ana', 'block')]},
        {'t': 'h', 'l': 2, 'v': 'People you blocked'}, {'t': 'list', 'v': [who('Sample Member', 'sample', 'unblock')]},
      ]);
    case '/settings/bank':
      return ok('Settings › Bank transfers', [{'t': 'rows', 'v': [row('Added to wallet', 'Oct 14, 2026', 'wallet', '#15803D', '', {'value': '₱500.00', 'unit': 'Approved'}), row('Donation', '2 hr ago', 'receipt', '#B45309', '', {'value': '₱1,200.00', 'unit': 'Pending'})]}]);
    case '/sample/badges':
      return ok('My badges', [
        {'t': 'hero', 'icon': 'award', 'color': '#B45309', 'v': 'No badges yet', 'sub': 'Do the things below to get your first one.'}, {'t': 'h', 'l': 2, 'v': 'Badges you can get'},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': '✍️  Content Creator'}, {'t': 'meters', 'v': [{'v': 'Post 100 times', 'used': 66, 'of': 100, 'pct': true, 'icon': 'newspaper', 'url': '', 'sub': '66 of 100 · 34 more posts'}]}, {'t': 'btn', 'v': 'Apply for free', 'main': true, 'web': true}]},
      ]);
    case '/market' when q['mine'] == '1':
      Json item(String n, String s, String v, String u, bool sold) => {'t': 'card', 'v': [
        {'t': 'rows', 'v': [row(n, s, 'store', sold ? '#7C3AED' : '#15803D', '/posts/105', {'image': 'https://gokonek.com/sample.jpg', 'value': v, 'unit': u})]},
        {'t': 'btn', 'v': 'Edit', 'url': '$_site/market?mine=1&edit=105'}, {'t': 'btn', 'v': sold ? 'Sell again' : 'Mark as sold', 'post': '$_site/includes/ajax/posts/reaction.php', 'body': {'do': 'sold_post', 'id': '105'}, 'reload': true},
        {'t': 'btn', 'v': 'Delete', 'link': true, 'post': '$_site/includes/ajax/posts/reaction.php', 'body': {'do': 'delete_post', 'id': '105'}, 'ask': 'Delete this item? This cannot be undone.', 'reload': true},
      ]};
      return ok('Seller Dashboard', [
        {'t': 'btn', 'v': '+  Sell something', 'main': true, 'url': '$_site/market/new'},
        {'t': 'stats', 'v': [for (final (l, v, i) in const [('For sale', '8', 'store'), ('Sold', '1', 'coins'), ('Out of stock', '1', 'receipt'), ('Views', '17,361', 'eye')]) {'l': l, 'v': v, 'icon': i}]},
        {'t': 'h', 'l': 2, 'v': 'My items'}, {'t': 'chips', 'v': [for (final (i, n) in const ['All (10)', 'For sale (8)', 'Sold (1)', 'Out of stock (1)'].indexed) {'v': n, 'url': '$_site/market?mine=1&show=$i', 'on': i == 0}]},
        item('Acer Aspire 5 Laptop, 8 GB', 'Laptops · 1 in stock · 1,824 views', '₱18,500.00', 'For sale', false), item('Acoustic Guitar', 'Guitars · 1,547 views', '₱2,900.00', 'Sold', true),
        {'t': 'h', 'l': 2, 'v': 'Tools'}, {'t': 'rows', 'v': [row('My store', 'How buyers see it', 'store', '#2563EB', '/market?seller=sample'), row('Import many items', 'From your links or photos', 'arrow-down', '#7C3AED', '/market?many=1')]},
      ]);
    case '/settings/privacy':
      Json who(String l) => {'n': l, 'type': 'pick', 'label': l, 'v': 'public', 'opts': [['public', 'Everyone'], ['friends', 'Friends'], ['me', 'Only me']]};
      return ok('Settings › Privacy', [{'t': 'card', 'v': [{'t': 'form', 'v': {'kind': 'site', 'url': '$_site/sample', 'files': false, 'title': '', 'buttons': [{'n': '', 'v': '', 'label': 'Save Changes'}], 'fields': [{'n': 'p1', 'type': 'head', 'label': 'Who can reach me', 'v': ''}, who('Message me'), who('Post on my wall'), {'n': 'p2', 'type': 'head', 'label': 'Who can see my information', 'v': ''}, who('Birthdate'), who('Work info'), {'n': 'p3', 'type': 'head', 'label': 'Other', 'v': ''}, {'n': 'on', 'type': 'yes', 'label': 'Show when I am online', 'v': true}]}}]}]);
    case '/content/plugins/gk-ai-reply/seller.php':
      Json f(List l, String b) => {'t': 'form', 'v': {'kind': 'post', 'url': '$_site$p', 'files': false, 'title': '', 'fields': l, 'buttons': [{'n': '', 'v': '', 'label': b}]}};
      return ok('AI auto-reply', [{'t': 'hero', 'icon': 'robot', 'color': '#15803D', 'v': 'AI auto-reply is ON', 'sub': 'It answers buyers while you are offline, only about your listing and your terms.'}, f([{'n': 'quick', 'type': 'hidden', 'v': 'off'}], 'Turn it off'), {'t': 'h', 'l': 2, 'v': 'My terms'}, f([{'n': 't_payment', 'type': 'long', 'label': 'Payment', 'hint': 'Example: Cash or GCash.', 'v': ''}], 'Save my terms')]);
    case '/settings/membership':
      return ok('Membership', [
        {'t': 'plan', 'v': 'Silver', 'price': '₱499.00 per 120 days', 'from': 'Dec 9, 2026', 'end': 'Apr 8, 2027', 'left': '103 days left', 'pct': 86},
        {'t': 'h', 'l': 2, 'v': 'What you can boost'}, {'t': 'meters', 'v': [for (final (i, x) in const [('Boosted Posts', 'newspaper'), ('Boosted Pages', 'flag'), ('Boosted Groups', 'users'), ('Boosted Events', 'calendar')].indexed) {'v': x.$1, 'icon': x.$2, 'used': i == 0 ? 1 : 0, 'of': 2, 'url': '$_site/boosted/posts'}]},
        {'t': 'rows', 'v': [row('See or change my plan', 'Compare Silver, Gold and Platinum', 'crown', '#B45309', '/packages')]},
        {'t': 'h', 'l': 2, 'v': 'History'}, {'t': 'rows', 'v': [row('Silver', '₱499.00 · Dec 9, 2026', 'receipt', '', '')]},
        {'t': 'btn', 'v': 'End my membership', 'main': false, 'red': true, 'post': '$_site/includes/ajax/users/settings.php?edit=unsubscribe_package', 'body': {}, 'ask': 'End your membership? You lose what comes with it.', 'reload': true},
      ]);
    case '/packages':
      return ok('Plans', [{'t': 'hero', 'icon': 'crown', 'color': '#B45309', 'v': 'Choose your plan', 'sub': 'Paid with your GoKonek Wallet. You can change it any time.'}, {'t': 'plans', 'v': [for (final x in const [('Silver', '₱499.00'), ('Gold', '₱899.00')]) {'v': x.$1, 'price': x.$2, 'per': 'for 120 days', 'image': '', 'yes': ['Featured member', 'Boost up to 2 Posts', 'Boost up to 2 Pages', 'Boost up to 2 Groups', 'Boost up to 2 Events', 'All Permissions', 'Create Pages', 'Create Groups'], 'no': ['Free Points'], 'btn': 'Upgrade Now'}]}]);
    case '/statistics':
      final tab = q['tab'] ?? 'studio';
      return ok('Creator Studio', [
        {'t': 'chips', 'v': [for (final x in const [('Overview', 'studio'), ('Profile', 'profile'), ('Posts', 'posts'), ('Audience', 'audience'), ('Earnings', 'earnings')]) {'v': x.$1, 'url': '$_site/statistics?tab=${x.$2}', 'on': tab == x.$2}]},
        {'t': 'chips', 'small': true, 'v': [for (final n in const [7, 30, 90]) {'v': '$n days', 'url': '$_site/statistics?tab=$tab&days=$n', 'on': '$n' == (q['days'] ?? '30')}]},
        if (tab == 'studio') ...[
          {'t': 'hero', 'icon': 'chart-line', 'color': '#7C3AED', 'v': 'Good afternoon, Sample', 'sub': 'See how your posts are doing and who is following you.'},
          {'t': 'meters', 'v': [{'v': 'Your profile is 67% complete', 'sub': 'Missing: Profile photo, Cover photo', 'used': 67, 'of': 100, 'pct': true, 'icon': 'user', 'url': '$_site/settings/profile'}]},
        ],
        {'t': 'stats', 'v': [for (final x in const [('66', 'Posts', 'newspaper'), ('15', 'Photos', 'image'), ('10', 'Followers', 'users'), ('73,973', 'Views', 'eye')]) {'v': x.$1, 'l': x.$2, 'icon': x.$3}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Creator Insights'}, {'t': 'stats', 'plain': true, 'v': [{'v': '11:00 – 11:59', 'l': 'Best Time to Post'}, {'v': 'Sunday', 'l': 'Best Day to Post'}]}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Post Activity (12 months)'}, {'t': 'chart', 'k': 'bar', 'labels': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'], 'series': [{'n': '', 'v': [0, 2, 1, 4, 3, 6, 5, 8, 4, 9, 12, 20]}]}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Engagement Trends · 30 days'}, {'t': 'chart', 'k': 'line', 'labels': [for (var i = 1; i < 11; i++) 'Dec $i'], 'series': [{'n': 'Reactions', 'v': [1, 3, 2, 5, 4, 8, 6, 9, 7, 11]}, {'n': 'Comments', 'v': [0, 1, 1, 2, 1, 3, 2, 2, 4, 3]}]}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Content Mix'}, {'t': 'chart', 'k': 'share', 'labels': ['Text', 'Photos', 'Videos'], 'series': [{'n': '', 'v': [30, 24, 12]}]}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Top Performing Posts'}, {'t': 'rows', 'v': [row('Grand opening of our second branch', 'Photo · 1,240 Views · 12 Comments', 'image', '', '/posts/101', {'value': '88', 'unit': 'Reactions'}), row('Tips before you buy a used laptop', 'Text · 610 Views', 'newspaper', '', '/posts/102', {'value': '41', 'unit': 'Reactions'})]}]},
        {'t': 'card', 'v': [{'t': 'h', 'l': 3, 'v': 'Account Health'}, {'t': 'checks', 'v': [{'v': 'Email verified', 'ok': true}, {'v': 'Cover photo', 'ok': false}]}, {'t': 'btn', 'v': 'Complete my profile', 'main': true, 'url': '$_site/settings/profile'}]},
      ]);
    case '/support' || '/support/tickets' || '/support/tickets/find':
      final st = q['status'] ?? '', find = p.endsWith('find');
      return ok('Help and support', [
        if (!find) {'t': 'hero', 'icon': 'headset', 'color': '#0369A1', 'v': 'How can we help?', 'sub': 'Send us a ticket. We answer here and you get a notification.', 'btn': {'v': 'New ticket', 'url': '$_site/support/tickets/new'}},
        if (!find) {'t': 'chips', 'v': [for (final x in const [('All', ''), ('Open', 'opened'), ('In progress', 'in_progress'), ('Solved', 'solved')]) {'v': x.$1, 'url': '$_site/support/tickets${x.$2.isEmpty ? '' : '?status=${x.$2}'}', 'on': st == x.$2}]},
        {'t': 'find', 'v': 'Search by subject or ticket number', 'url': '$_site/support/tickets/find', 'n': 'query', 'now': q['query'] ?? ''},
        if (st == 'solved' || find) {'t': 'empty', 'icon': 'ticket', 'v': find ? 'No ticket found' : 'No tickets here', 'sub': 'Tickets you send show here, with our answers.'} else {'t': 'rows', 'v': [row('I cannot add funds with GCash', '#14 · Wallet and Payments · 2 hr ago', 'ticket', '#2563EB', '/support/tickets/14', {'status': 'Opened'}), row('How do I change my name?', '#9 · Account and Login · 3d ago', 'ticket', '#15803D', '/support/tickets/9', {'status': 'Solved'})]},
        if (!find) ...[{'t': 'h', 'l': 2, 'v': 'Quick help'}, {'t': 'rows', 'v': [row('Get verified', 'Your badge and what we check', 'check-circle', '#2563EB', '/settings/verification'), row('Wallet and payments', 'Add funds, send, withdraw', 'wallet', '#15803D', '/wallet'), row('Write to us', 'For anything that is not on this list', 'envelope', '#B45309', '/contacts')]}],
      ]);
    case '/badge-store':
      final cart = {'post': '$_site/x', 'kind': 'site', 'body': {'action': 'add_to_cart', 'item_id': '15', 'quantity': '1'}, 'reload': true};
      return ok('Badge Store', [
        {'t': 'hero', 'icon': 'award', 'color': '#2563EB', 'v': 'Badges for your profile', 'sub': 'Pick one, pay from your wallet, and it shows beside your name.'},
        {'t': 'cart', 'total': '\$3.00', 'php': '₱189.00', 'url': '$_site/badge-store/checkout', 'v': [{'title': 'Night Owl', 'sub': 'Permanent', 'price': '\$3.00', 'q': null, 'cut': cart}]},
        {'t': 'badges', 'v': [
          {'title': 'GoKonek Supporter', 'emoji': '💙', 'icon': '', 'color': '#dbeafe', 'pill': 'Permanent', 'price': '\$3.00', 'php': '₱189.00', 'note': 'Shows on your profile', 'btn': {'v': 'Add to cart', ...cart}, 'state': ''},
          {'title': 'Night Owl', 'emoji': '🦉', 'icon': '', 'color': '#ede9fe', 'pill': 'Permanent', 'price': '\$3.00', 'php': '₱189.00', 'note': 'Shows on your profile', 'btn': null, 'state': 'In cart'},
        ]},
      ]);
    case '/wallet':
      return ok('Wallet', [
        {'t': 'wallet', 'v': '₱1,250.00', 'btns': [{'v': 'Send', 'icon': 'send', 'url': '$_site/wallet/send'}, {'v': 'Add funds', 'icon': 'plus', 'url': '$_site/wallet/add'}, {'v': 'Withdraw', 'icon': 'bank', 'url': '$_site/wallet/payments'}]},
        {'t': 'h', 'l': 2, 'v': 'Transactions'}, {'t': 'rows', 'v': [row('Ad payment', 'Sent · Dec 20, 2026', 'arrow-up', '#B91C1C', '', {'value': '-₱150.00', 'good': false}), row('Add funds', 'Received · Dec 18, 2026', 'arrow-down', '#15803D', '', {'value': '+₱1,400.00', 'good': true})]},
      ]);
    case '/contacts':
      return ok('Contact Us', [{'t': 'card', 'v': [{'t': 'form', 'v': {'kind': 'site', 'url': '$_site/sample', 'files': false, 'title': '', 'fields': [{'n': 'name', 'type': 'text', 'label': 'Name', 'v': ''}, {'n': 'email', 'type': 'email', 'label': 'Email', 'v': ''}, {'n': 'subject', 'type': 'text', 'label': 'Subject', 'v': ''}, {'n': 'message', 'type': 'long', 'label': 'Message', 'v': ''}], 'buttons': [{'n': '', 'v': '', 'label': 'Send'}]}}]}]);
    case '/static/privacy':
      return ok('Privacy', [{'t': 'card', 'v': [{'t': 'h', 'l': 2, 'v': 'What we keep'}, {'t': 'p', 'v': 'Sample text of the policy.'}]}]);
  }
  return null;
}
