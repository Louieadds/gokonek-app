// Made-up pages, funding requests, videos and blogs: for the automatic tests and the mobile view. Nothing here comes from real members, and no money moves.
import 'package:gokonek_app/native/api.dart';

class PagesSample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  PagesSample(this.pic, this.say);
  static const _site = 'https://gokonek.com';

  /// What the app sent, newest last.
  final List<Map<String, String>> sent = [];
  bool verified = true, _answered = false;
  String _quote = 'new';
  num balance = 1250.5;

  Json _person(int id, String name, String face, String role) => {'id': id, 'user': 'sample$id', 'name': say(name), 'picture': pic(face), 'role': role};
  final List<Json> _waiting = [];
  static String _t(int ago) => DateTime.now().toUtc().subtract(Duration(seconds: ago)).toIso8601String().substring(0, 19).replaceFirst('T', ' ');
  late final List<Json> _hidden = [{'id': 1031, 'text': say('Bili kayo dito ng murang followers'), 'time': _t(4000), 'uid': 7, 'user': 'sample7', 'name': say('Carlo Sample'), 'picture': pic('f_carlo'), 'url': '$_site/posts/103'}];
  late final List<Json> _stopped = [{'id': 7, 'user': 'sample7', 'name': say('Carlo Sample'), 'picture': pic('f_carlo'), 'blocked': false, 'until': 'Jan 3, 2027 5:00 PM', 'by': say('Aira Sample')}, {'id': 8, 'user': 'sample8', 'name': say('Spam Sample'), 'picture': pic('f_leo'), 'blocked': true, 'until': '', 'by': say('You')}];
  /// The tools above a chat of the page.
  Json bar() => {'page': 11, 'cid': 206, 'user': 5, 'assigned': 4, 'team': [for (final p in _team) {'id': p['id'], 'name': p['name']}], 'replies': [say('Opo, available pa po.'), 'Bukas po kami 7 AM hanggang 8 PM.'], 'blocked': '', 'admin': true};
  late final List<Json> _team = [_person(1, 'You', 'f_you', 'owner'), _person(4, 'Aira Sample', 'f_aira', 'editor'), _person(6, 'Mika Sample', 'f_aira', 'admin')];
  Json _page(int id, String title, String img, String cat, String place, {String role = '', String state = '', String km = '', bool? open}) => {
        'id': id, 'kind': 'page', 'title': say(title), 'sub': '${id * 120} likes', 'image': pic(img), 'verified': id == 11, 'state': state, 'url': '$_site/pages/sample$id', 'cover': pic(img), 'cat': cat, 'place': say(place), 'friends': id == 12 ? 2 : 0, 'likes': id * 120,
        'rate': id == 11 ? '4.8' : '', 'reviews': id == 11 ? 12 : 0, 'km': km, 'pin': [14.1 + id / 1000, 120.96], 'open': open == null ? null : {'open': open, 'text': open ? 'Open until 8:00 PM' : 'Closed, opens tomorrow 7:00 AM'}, 'last': 900, 'admin': role == 'admin', 'role': role, 'new': id == 13,
      };
  late final List<Json> _pages = [
    _page(11, 'Kape at Tinapay', 'food', 'Food', 'Tagaytay City', role: 'admin', state: 'in', open: true),
    _page(12, 'Cavite Car Owners', 'car1', 'Automotive', 'Silang, Cavite', open: false),
    _page(13, 'Laptop Clinic', 'laptop', 'Local Business', 'Alfonso, Cavite'),
  ];

  Json _space(Json p, bool mine) => {
        'ok': true, 'uid': 1, 'more': false, 'posts': <Json>[],
        'invite': p['id'] == 12 && !_answered ? {'role': 'editor', 'title': 'Editor', 'by': 5, 'name': say('Paolo Sample')} : null, 'appeal': p['id'] == 13 ? {'id': 3, 'kind': 'admin', 'open': false, 'days': 12, 'email': 's***@example.com'} : null,
        'space': {'id': p['id'], 'kind': 'page', 'title': p['title'], 'about': say('Kape, tinapay at merienda araw-araw.'), 'avatar': p['image'], 'cover': p['cover'], 'count': p['likes'], 'privacy': 'public', 'state': p['state'], 'admin': mine, 'open': true, 'paid': false, 'verified': p['verified'], 'role': p['role'], 'post': mine, 'url': p['url'], 'asks': 0, 'waits': 0, 'mod': false, 'appeal': false},
        'business': {
          'phone': '0917 000 0000', 'whatsapp': '639170000000', 'email': 'sample@example.com', 'place': p['place'], 'map': 'https://www.google.com/maps/dir/?api=1&destination=14.1,120.96', 'web': 'https://example.com', 'pin': p['pin'], 'km': '1.2 km away', 'quote': !mine,
          'offers': [[for (var i = 0; i < 3; i++) {'title': say('Ensaymada box'), 'price': '₱350', 'image': pic('food'), 'part': 'Marketplace', 'url': '$_site/posts/105'}]],
          'status': {'open': true, 'text': 'Open until 8:00 PM'}, 'week': [for (final (i, d) in const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].indexed) {'name': d, 'today': i == 6, 'text': i == 5 ? 'Closed' : '7:00 AM - 8:00 PM'}],
          'services': [[say('Kapeng barako'), '₱60', say('Mainit o malamig')], ['Merienda catering', say('from ₱3,500'), 'Good for 20 people']], 'faq': [[say('May delivery ba kayo?'), say('Opo, within Tagaytay.')]],
          'chat': mine ? null : {'id': 6, 'name': 'Sample', 'link': 'sample', 'picture': ''}, 'rate': 4.8, 'reviews': 12, 'similar': [{'title': say('Laptop Clinic'), 'url': '$_site/pages/sample13', 'picture': pic('laptop'), 'sub': 'Alfonso'}],
          if (mine) 'requests': {'new': 1, 'replied': 0, 'done': 0}, if (mine) 'insights': {'view': 84, 'contact': 9, 'before': 60}, if (mine) 'team': _team, if (mine) 'switches': [{'key': 'market', 'name': 'Marketplace', 'icon': 'store', 'n': 3, 'on': true}, {'key': 'jobs', 'name': say('Jobs'), 'icon': 'briefcase', 'n': 1, 'on': false}],
        },
      };

  Json _fund(int id, String title, String img, String kind, num raised, num goal, {String status = 'approved', bool paused = false, String note = '', bool mine = false}) => {
        'id': id, 'title': say(title), 'text': say('Kailangan po namin ng tulong para sa operasyon.'), 'image': pic(img), 'kind': kind, 'for': say('Lola Sample'), 'raised': '₱$raised', 'goal': '₱$goal', 'pct': raised * 100 ~/ goal, 'donations': 8, 'status': status, 'paused': paused, 'note': say(note), 'by': say('Paolo Sample'), 'avatar': pic('f_paolo'), 'ago': 90000,
        'checked': status == 'approved' ? 'Dec 27, 2026' : '', 'mine': mine, 'donate': status == 'approved' && !paused && !mine, 'edit': mine && status != 'refunded', 'fee': 10, 'refund_fee': 3, 'can_update': mine && status == 'approved', 'updates': [if (id == 951 || id == 956) {'id': 7, 'text': say('Nabayaran na po ang ospital. Salamat po!'), 'when': 'Dec 27, 2026', 'photos': [pic('home1')]}],
      };
  late final List<Json> _funds = [_fund(951, 'Tulong para sa operasyon ni Lola', 'home1', 'Medical', 12500, 50000), _fund(952, 'Bagong bubong pagkatapos ng bagyo', 'home2', 'Calamity', 9000, 10000, paused: true)];
  late final List<Json> _mine = [
    _fund(953, 'Pang-aral ng anak ko', 'party', 'Education', 0, 20000, status: 'pending', mine: true), _fund(954, 'Gamot ng tatay ko', 'plant', 'Medical', 0, 8000, status: 'declined', note: 'The bill is not readable', mine: true),
    _fund(956, 'Wheelchair ni Lolo', 'home2', 'Medical', 3000, 6000, mine: true), _fund(955, 'Para sa mga aso', 'plant', 'Animals', 0, 5000, status: 'refunded', note: 'We could not confirm the papers', mine: true),
  ];
  static const _kinds = [['medical', 'Medical'], ['calamity', 'Calamity'], ['education', 'Education']];

  Json? answer(String a, Map<String, String> q) {
    if (a == 'heads') return {'ok': true, 'heads': {for (final k in const ['pages', 'watch', 'blogs', 'games', 'people', 'groups', 'market', 'funding']) k: {'art': pic('laptop')}, 'goauto': {'photo': pic('car1')}, 'goproperty': {'photo': pic('home1'), 'title': 'Find your next property in the Philippines'}, 'goservices': {'shelf': [for (final (n, i) in const [('Aircon', 'aircon'), ('Cleaning', 'cleaning'), ('Laptop repair', 'laptopfix'), ('Pet care', 'pet')]) {'name': say(n), 'image': pic(i), 'url': '$_site/goservices/category/sample'}]}}};
    if (a == 'pages' && q['cards'] == '1') {
      final near = q['tab'] == 'near', l = q['view'] == 'manage' ? [_pages[0]] : q['view'] == 'liked' ? (q['tab'] == 'invites' ? [_pages[2]] : [_pages[0]]) : _pages;
      return {'ok': true, 'uid': 1, 'more': false, 'counts': {'invites': 1, 'mine': 1}, 'cats': [{'id': 1, 'name': say('Food'), 'icon': 'utensils', 'count': 1}, {'id': 2, 'name': 'Automotive', 'icon': 'car', 'count': 1}], 'ideas': [{'id': 3, 'name': say('Local Business'), 'icon': 'store', 'text': 'Repair shop, salon, printing'}],
        'items': [for (final p in l) if ('${p['title']}'.toLowerCase().contains((q['q'] ?? '').toLowerCase())) if (near) {...p, 'km': '1.${whole(p['id'])} km away'} else p]};
    }
    if (a == 'space' && q['t'] == 'page') { final p = _pages.firstWhere((x) => '${x['url']}'.endsWith('/${q['u']}'), orElse: () => _pages[0]); return _space(p, p['role'] == 'admin'); }
    if (a == 'page_tools') {
      if (q['t'] == 'as') return {'ok': true, 'now': null, 'items': [{'id': 11, 'name': _pages[0]['title'], 'picture': _pages[0]['image'], 'url': _pages[0]['url']}]};
      if (q['t'] == 'quotes') {
        final l = [{'id': 5, 'uid': 5, 'chat': 205, 'name': say('Paolo Sample'), 'avatar': pic('f_paolo'), 'profile': '$_site/paolo', 'verified': true, 'service': say('Merienda catering'), 'details': say('Para sa 20 tao, sa Sabado po.'), 'date': 'Sat, Jan 2, 2027', 'phone': '0917 000 0001', 'tel': '09170000001', 'state': _quote, 'ago': 4000}];
        return {'ok': true, 'id': 11, 'title': _pages[0]['title'], 'role': 'admin', 'more': false, 'n': {'new': _quote == 'new' ? 1 : 0, 'replied': _quote == 'replied' ? 1 : 0, 'done': _quote == 'done' ? 1 : 0}, 'items': [for (final x in l) if ((q['state'] ?? '').isEmpty || q['state'] == x['state']) x]};
      }
      if (q['t'] == 'new') return {'ok': true, 'address': 'kape.tinapay2', 'country': '174', 'language': '1', 'categories': [['1', say('Food')], ['2', 'Automotive']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
      if (q['t'] == 'verify') return {'ok': true, 'id': 11, 'title': _pages[0]['title'], 'role': 'admin', 'state': {'sample12': 'pending', 'sample13': 'verified'}[q['u']] ?? 'declined', 'docs': true, 'website': 'https://example.com', 'address': say('Tagaytay City')};
      if (q['t'] == 'edit') return {'ok': true, 'id': 11, 'title': _pages[0]['title'], 'role': 'admin', 'username': 'sample11', 'description': say('Kape at tinapay araw-araw.'), 'company': '', 'website': 'https://example.com', 'phone': '0917 000 0000', 'location': say('Tagaytay City'), 'country': '174', 'language': '1', 'category': '1', 'tips': false, 'action_text': '', 'action_url': '', 'action_color': '', 'facebook': 'https://facebook.com/sample', 'vkontakte': '', 'avatar': _pages[0]['image'], 'cover': pic('food'), 'own_avatar': true, 'own_cover': false, 'owner': true, 'can_tips': true, 'can_verify': true, 'can_earn': true, 'categories': [['1', say('Food')], ['2', 'Automotive']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
      return {'ok': true, 'id': 11, 'title': _pages[0]['title'], 'role': 'admin', 'phone': '0917 000 0000', 'location': say('Tagaytay City'), 'whatsapp': '639170000000', 'email': 'sample@example.com', 'quote': true, 'mode': 'days', 'hours': {for (var d = 1; d < 6; d++) '$d': ['07:00', '20:00']}, 'pin': [14.1, 120.96], 'services': [[say('Kapeng barako'), '₱60', '']], 'faq': [['May delivery ba?', 'Opo.']]};
    }
    if (a == 'funding') {
      if (q['t'] == 'form') {
        final base = {'ok': true, 'can': true, 'fee': 10, 'permit': 'group', 'kinds': _kinds, 'covers': [for (final k in _kinds) [k[0], 'photos/gk-art/funding-${k[0]}.webp', pic(k[0] == 'medical' ? 'home1' : k[0] == 'calamity' ? 'home2' : 'party')]], 'relations': [['me', 'Me'], ['family', 'My family'], ['group', 'A group']], 'places': [['barangay', 'Barangay hall'], ['hospital', 'Hospital']], 'now': null};
        if (!verified) return {'ok': false, 'verify': true, 'error': 'Only verified members can ask for donations.'};
        return q['id'] == null ? base : {...base, 'permit': 'all', 'now': {'permit_no': 'SB-2026-001', 'permit_sent': true, 'title': 'Gamot ng tatay ko', 'amount': '8000', 'description': 'Kailangan po ng tatay ko ng gamot sa puso bawat buwan.', 'cover': 'photos/x.jpg', 'kind': 'medical', 'relation': 'family', 'beneficiary': 'Mario Sample', 'phone': '09170000002', 'place': 'hospital', 'papers': [say('id.webp'), 'bill.pdf'], 'video': true}};
      }
      return {'ok': true, 'can': true, 'verify': false, 'fee': 10, 'kinds': _kinds, 'more': false, 'items': q['view'] == 'mine' ? _mine : [for (final f in _funds) if ((q['kind'] ?? '').isEmpty || '${f['kind']}'.toLowerCase() == q['kind']) f]};
    }
    if (a == 'comments') {
      final f = [..._funds, ..._mine].where((x) => '${x['id']}' == q['id']).firstOrNull;
      if (f != null) return {'ok': true, 'more': false, 'comments': <Json>[], 'post': {'id': f['id'], 'type': 'funding', 'url': '$_site/posts/${f['id']}', 'name': f['by'], 'avatar': f['avatar'], 'profile': '', 'uid': 5, 'verified': true, 'ago': f['ago'], 'privacy': 'public', 'locked': false, 'text': f['text'], 'photos': <String>[], 'video': null, 'card': {'title': f['title'], 'sub': 'Funding', 'image': f['image'], 'url': '$_site/posts/${f['id']}'}, 'funding': f, 'group': '', 'origin': null, 'likes': 3, 'top': ['like'], 'mine': '', 'comments': 0, 'shares': 0, 'comments_off': false, 'saved': false, 'own': f['mine']}};
    }
    if (a == 'browse' && q['cards'] == '1') {
      final video = q['t'] == 'watch';
      return {'ok': true, 'more': false, 'total': 2, 'can_write': true, 'cats': [{'id': 1, 'name': say(video ? 'Repair and Tech Tips' : 'Technology'), 'count': 2}], 'items': [for (final (i, t) in (video ? ['Paano linisin ang laptop', 'Road trip sa Tagaytay'] : ['Paano pumili ng laptop', 'Limang tanim na madaling alagaan']).indexed) {
        'id': 106 + i, 'title': say(t), 'text': say('Mga simpleng paraan na kaya mo sa bahay.'), 'url': video ? '$_site/watch?v=${106 + i}' : '$_site/blogs/${106 + i}/sample', if (video) 'thumb': pic(i == 0 ? 'laptopfix' : 'car1') else 'cover': pic(i == 0 ? 'laptop' : 'plant'), if (video) 'length': '3:2$i', if (!video) 'minutes': 4, 'views': 1240 - i * 300, 'comments': 5 * i, (video ? 'category' : 'category_name'): say('Technology'), 'name': say('Jun Sample'), 'picture': pic('f_jun'), 'ago': 5000 + i * 90000, 'pending': !video && i == 1,
      }]};
    }
    if (a == 'wallet' && q['t'] == 'withdraw') {
      return {'ok': true, 'on': true, 'type': q['type'], 'balance': balance, 'symbol': '₱', 'min': 100, 'ways': [['custom', 'GCash'], ['paypal', 'PayPal'], ['skrill', 'Skrill']], 'gcash': true, 'hold': '', 'history': [
        {'id': 3, 'no': 'WD-00003', 'amount': 300, 'way': 'GCash', 'to': say('0917 000 0000 - Sample'), 'ago': 4000, 'state': 'pending', 'ref': '', 'receipt': false, 'note': ''}, {'id': 2, 'no': 'WD-00002', 'amount': 500, 'way': 'GCash', 'to': '0917 000 0000 - Sample', 'ago': 400000, 'state': 'paid', 'ref': '1234567890', 'receipt': true, 'note': ''},
        {'id': 1, 'no': 'WD-00001', 'amount': 150, 'way': 'PayPal', 'to': 'sample@example.com', 'ago': 900000, 'state': 'declined', 'ref': '', 'receipt': false, 'note': say('Wrong number')},
      ]};
    }
    if (a == 'post') {
      final p = '${q['path']}';
      if (p.contains('/gk-page.php')) {
        sent.add({...q});
        if (p.contains('do=chat')) return {'ok': true, 'cid': 206};
        if (p.contains('do=team_find')) return {'ok': true, 'people': [if ('jun sample'.contains((q['q'] ?? '').toLowerCase())) _person(3, 'Jun Sample', 'f_jun', '')]};
        if (p.contains('do=team&')) { final id = int.parse(q['user']!); _team.removeWhere((x) => x['id'] == id); if (id == 3) { _waiting.add(_person(3, 'Jun Sample', 'f_jun', q['role']!)); return {'ok': true, 'done': 'invited', 'team': _team, 'waiting': _waiting}; } if (q['role']!.isNotEmpty) _team.add(_person(id, 'Aira Sample', 'f_aira', q['role']!)); return {'ok': true, 'done': 'done', 'team': _team, 'waiting': _waiting}; }
        if (p.contains('do=invite_cancel')) _waiting.removeWhere((x) => '${x['id']}' == q['user']);
        if (p.contains('do=invite_answer')) _answered = true;
        if (p.contains('do=comment')) _hidden.removeWhere((x) => '${x['id']}' == q['comment']);
        if (p.contains('do=block') && q['days'] == '-1') _stopped.removeWhere((x) => '${x['id']}' == q['user']);
        if (p.contains('do=appeal_code')) return {'ok': true, 'message': 'We sent a code to s***@example.com'};
        if (p.contains('do=manage')) return {'ok': true, 'admin': true, 'owner': true, 'hidden': _hidden, 'people': _stopped, 'care': {'words': ['followers', say('utang')], 'auto': 'closed', 'text': say('Hi {name}, sarado pa po kami.'), 'replies': [say('Opo, available pa po.')]}, 'waiting': _waiting, 'history': [{'id': 2, 'action': 'comment_hide', 'name': say('Aira Sample'), 'picture': pic('f_aira'), 'text': say('hid a comment by Carlo Sample'), 'note': say('Bili kayo dito'), 'time': _t(4000)}, {'id': 1, 'action': 'join', 'name': 'Aira Sample', 'picture': pic('f_aira'), 'text': 'joined the team', 'note': 'Editor', 'time': _t(90000)}]};
        if (p.contains('do=quote_state')) _quote = q['state']!;
        if (p.contains('do=invite_all')) return {'sent': 6, 'left': 0};
        if (p.contains('do=invite_mail')) return {'ok': true, 'message': '2 added to the line.'};
        return {'ok': true};
      }
      if (p.contains('/posts/funding.php') || (p.endsWith('/posts/edit.php') && q['handle'] == 'funding')) { sent.add({...q}); return q['dry'] == '1' ? {'ok': true} : {'go': '$_site/posts/953'}; }
      if (p.endsWith('/posts/funding-update.php')) { sent.add({...q}); return {'ok': true}; }
      if (p.contains('do=wallet_donate')) { sent.add({...q}); balance -= num.parse(q['amount']!); return {}; }
      if (p.contains('/users/withdraw.php')) { sent.add({...q}); balance -= num.parse(q['amount']!); return {'message': 'Your withdrawal request has been sent'}; }
    }
    return null;
  }

  static int whole(dynamic v) => v is num ? v.toInt() : 0;
}
