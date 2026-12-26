// Made-up ads: for the automatic tests and the mobile view. Nobody here is real.
import 'package:gokonek_app/native/api.dart';

class AdSample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  AdSample(this.pic, this.say);

  static const _names = {'active': 'Active', 'paused': 'Paused', 'pending': 'In review', 'declined': 'Declined', 'ended': 'Ended'};
  Json _ad(int id, String title, String state, String kind, String img, [Json more = const {}]) => {'id': id, 'title': say(title), 'state': state, 'kind': kind, 'goal': '', 'sample': false, 'when': 'Until Jan 5', 'image': pic(img), 'video': '', 'why': '', 'broke': false, 'views': 1240 * id, 'clicks': 31 * id, 'third': ['2.5%', 'Click rate'], 'spent': '₱139.50', 'budget': '₱350.00', 'percent': 40, 'daily': '₱50.00', 'talk': '', ...more};
  late final List<Json> _l = [
    _ad(1, 'Laptop repair in Tagaytay', 'active', 'Messages', 'laptop', {'goal': 'message', 'third': ['12', 'New chats']}),
    _ad(2, 'Free printer check-up', 'paused', 'Forms', 'printer', {'goal': 'lead', 'third': ['8', 'Forms received']}),
    _ad(3, 'Weekend sale', 'declined', 'Website', 'party', {'why': say('The price in the photo is not the same as on the page.')}),
  ];
  List<Json> _leads = [];

  Json? answer(String a, Map<String, String> q) {
    if (a == 'post' && '${q['path']}'.contains('/ads/campaign.php')) {
      final x = _l.where((x) => '${x['id']}' == q['id']).firstOrNull;
      switch (q['do']) {
        case 'stop': x?['state'] = 'paused';
        case 'resume': x?['state'] = 'active';
        case 'delete': _l.remove(x);
        case 'copy': return {'id': 1};
      }
      return {};
    }
    if (a != 'ads') return null;
    if (q['t'] == 'leads') {
      _leads = [{'id': 1, 'name': say('Sample Person'), 'user': '', 'when': 'Dec 25, 2026 9:15 AM', 'phone': '0900 000 0000', 'email': say('person@example.com'), 'city': say('Silang'), 'answer': say('My laptop will not turn on')}];
      return {'ok': true, 'title': say('Free printer check-up'), 'question': say('What is the problem?'), 'export': 'https://gokonek.com/ads?leads=2&export=', 'items': _leads};
    }
    if (q['t'] == 'form') return _form(q['id'] != null);
    final s = q['s'] ?? '', on = [for (final x in _l) if (s.isEmpty || x['state'] == s) x];
    return {'ok': true, 'items': on, 'more': false, 'names': _names, 'tabs': [['', 'All', _l.length], for (final e in _names.entries) if (_l.any((x) => x['state'] == e.key)) [e.key, e.value, _l.where((x) => x['state'] == e.key).length]], 'wallet': '₱1,000.00', 'spent': '₱418.50', 'running': 1, 'review': true};
  }

  Json _form(bool edit) => {
        'ok': true, 'auto': true, 'can_ongoing': true, 'versions': 4, 'min_daily': 20.0, 'min_total': 0.0, 'click': 4.5, 'view': 0.05, 'symbol': '₱', 'wallet': 1000.0, 'review': true, 'ph': '174', 'reach': 1700, 'relationship': true,
        'goals': {
          for (final (k, t, b, c, p) in const [('like', 'page', 'Like Page', 'New page likes', 4.5), ('join', 'group', 'Join Group', 'New members', 4.5), ('event', 'event', 'Interested', 'People interested', 4.5), ('message', 'url', 'Send Message', 'New chats', 4.5), ('call', 'url', 'Call Now', 'Calls', 4.5), ('lead', 'url', 'Sign Up', 'Forms received', 4.5), ('video', 'url', '', '15-second video views', .5), ('product', 'url', 'Shop Now', '', 0), ('app', 'url', 'Install', '', 0)]) k: {'type': t, 'button': b, 'counts': c, 'price': p},
        },
        'places': [['newsfeed', 'Newsfeed'], ['sidebar', 'Right column'], ['reels', 'Reels'], ['marketplace', 'Marketplace']], 'me': {'name': say('You'), 'avatar': pic('f_you')},
        'posts': [['https://gokonek.com/posts/101', say('Open today until 6 PM'), pic('laptop'), 'Dec 24, 2026'], ['https://gokonek.com/posts/102', say('Thank you for coming!'), '', 'Dec 20, 2026']],
        'products': [['7', say('Refurbished laptop'), pic('laptop'), '₱9,000.00'], ['8', 'Ink set', '', '₱650.00']], 'shops': [['GB1', say('Computer shop'), '', 'Repairs and parts']],
        'pages': [['3', say('Computer Shop')]], 'groups': [['4', 'Tagaytay Riders']], 'events': <List>[], 'countries': [['174', 'Philippines'], ['100', 'Japan']], 'genders': [['1', 'Male'], ['2', 'Female']], 'interests': [['5', say('Technology')], ['6', 'Food']], 'all_groups': [['4', 'Tagaytay Riders']],
        'now': !edit ? null : {
          'id': 1, 'type': 'url', 'goal': 'message', 'mode': 'manual', 'shop': '', 'url': '', 'post': '', 'page': '', 'group': '', 'event': '', 'phone': '', 'ask': ['phone'], 'question': '', 'thanks': '', 'products': <String>[], 'title': say('Laptop repair in Tagaytay'), 'text': say('Same day repair.'), 'cta': 'learn_more',
          'image': ['photos/a.jpg', pic('laptop')], 'video': null, 'reel_image': null, 'reel_video': null, 'versions': [{'id': '9', 'title': 'Second headline', 'text': '', 'image': null}], 'where': 'near', 'countries': ['174'], 'city': 'Tagaytay', 'lat': 14.1, 'lng': 120.96, 'radius': 30, 'min': 18, 'max': 45, 'gender': 'all', 'relationship': 'all', 'interests': ['5'], 'groups': <String>[], 'places': ['newsfeed'], 'words': 'laptop, repair',
          'bidding': 'result', 'budget_type': 'daily', 'budget': 50.0, 'ongoing': false, 'start': '2026-12-20T09:00', 'end': '2036-01-05T09:00', 'name': say('Laptop repair in Tagaytay'),
        },
      };
}
