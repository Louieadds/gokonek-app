// Made-up members and posts for the mobile view (tool/preview.dart). Nothing here comes from real members.
import 'dart:convert';

import 'package:gokonek_app/native/api.dart';

import 'sample_account.dart';
import 'sample_pages.dart';
import 'sample_rooms.dart';

String pic(String n) => Uri.base.resolve('img/$n.jpg').toString();
String clip(String n) => Uri.base.resolve('img/$n').toString();
const _site = 'https://gokonek.com';

class _P { final int id; final String user, name, face; final bool ok; const _P(this.id, this.user, this.name, this.face, [this.ok = false]); }
const _me = _P(1, 'you', 'You', 'f_you');
const _people = [
  _P(2, 'marites.santos', 'Marites Santos', 'f_marites', true), _P(3, 'jun.dela.cruz', 'Jun Dela Cruz', 'f_jun'), _P(4, 'aira.lim', 'Aira Lim', 'f_aira', true),
  _P(5, 'paolo.reyes', 'Paolo Reyes', 'f_paolo'), _P(6, 'kusina.ni.tess', 'Kusina ni Tess', 'f_tess', true), _P(7, 'ben.garcia', 'Ben Garcia', 'f_ben'),
];
_P _who(int id) => id == 1 ? _me : _people.firstWhere((p) => p.id == id, orElse: () => _people.first);
Json _by(_P p) => {'name': p.name, 'avatar': pic(p.face), 'profile': '$_site/${p.user}', 'uid': p.id, 'verified': p.ok};

var _next = 900;
Json _post(int id, int by, int ago, String text, [Json more = const {}]) => {
      'id': id, 'type': '', 'url': '$_site/posts/$id', ..._by(_who(by)), 'ago': ago, 'privacy': 'public', 'locked': false, 'text': text, 'photos': <String>[], 'video': null, 'card': null, 'group': '', 'origin': null,
      'likes': 12 + id * 7 % 90, 'top': ['like', 'love'], 'mine': '', 'comments': 4, 'shares': id % 4, 'comments_off': false, 'saved': false, 'own': by == 1, ...more,
    };
Json _product(String name, String price, String place, String cat, [String st = 'old']) => {'name': name, 'price': price, 'place': place, 'category': cat, 'status': st, 'sold': false, 'store': 'https://gokonek.com/market?seller=sample'};

final List<Json> _posts = [
  _post(101, 2, 480, 'Good morning mga ka-GoKonek! ☕ Bukas na ulit ang shop namin sa Tagaytay. Dala na ang mga laptop na mabagal, libre ang check-up hanggang Sabado.', {'photos': [pic('laptopfix')], 'feel': 'is Feeling Happy', 'place': 'Tagaytay City', 'top': ['super', 'like', 'love'], 'stars': 2}),
  _post(102, 5, 2100, 'Merry Christmas sa inyong lahat! 🎄', {'color': {'id': 1, 'a': '#8E1230', 'b': '#E0762B', 'image': '', 'ink': '#FFFFFF'}, 'feel': 'is Celebrating Christmas', 'comments': 9}),
  _post(103, 4, 3900, 'Lipat bahay weekend! Salamat sa mga tumulong. Eto ang bago naming tambayan.', {'photos': [pic('home1'), pic('home2'), pic('home3'), pic('home4'), pic('home5')], 'top': ['love', 'wow']}),
  {'type': 'ad', 'ad': 5, 'token': 't', 'name': 'AgarwoodPH Forest Tree Nursery', 'avatar': pic('agarwood'), 'verified': true, 'site': 'gokonek.com', 'why': ['Members in Cavite'], 'text': 'Agarwood seedlings, ready to plant. Visit the nursery in Silang.', 'title': 'Agarwood seedlings', 'image': pic('agarwood'), 'video': '', 'url': '$_site/agarwood', 'cta': 'Learn More'},
  _post(104, 6, 7600, 'Ano ang gusto ninyong ulam sa Noche Buena?', {'poll': [{'id': 1, 'text': 'Lechon kawali', 'votes': 41, 'mine': false}, {'id': 2, 'text': 'Kare-kare', 'votes': 28, 'mine': false}, {'id': 3, 'text': 'Pansit at lumpia', 'votes': 33, 'mine': false}], 'type': 'poll'}),
  _post(105, 3, 9800, 'For sale: Acer Aspire 5, 8GB / 512GB SSD, makinis pa.', {'card': {'title': 'Acer Aspire 5', 'sub': '₱18,500 · Tagaytay', 'image': pic('laptop'), 'url': '$_site/posts/105'}, 'product': _product('Acer Aspire 5', '₱18,500', 'Tagaytay City', 'Laptops')}),
  _post(106, 7, 14000, 'First time naming mag-road trip gamit ang bagong sasakyan.', {'video': {'thumb': pic('car1'), 'src': clip('reel1.mp4'), 'kind': 'video', 'vid': 0}}),
  _post(107, 4, 26000, 'Tama ito, mga kapitbahay. Suportahan natin.', {'origin': _post(108, 2, 90000, 'Naghahanap kami ng dalawang OJT trainee (graduating IT students) para sa Enero.')}),
  _post(109, 1, 40000, 'Testing ng bagong GoKonek app. Ang bilis! 🚀', {'photos': [pic('music'), pic('party')], 'own': true}),
];

Json _com(int id, int by, int ago, String text, [List list = const [], Json more = const {}]) => {'id': id, ..._by(_who(by)), 'text': text, 'image': '', 'voice': '', 'ago': ago, 'likes': id % 4, 'mine': '', 'can_delete': by == 1, 'can_edit': by == 1, 'replies': list.length, 'list': list, ...more};
final Map<int, List<Json>> _comments = {};
List<Json> _commentsOf(int id) => _comments.putIfAbsent(id, () => [
      _com(id * 10 + 1, 3, 300, 'Ayos! Pupunta ako bukas ng umaga. 👍', <Json>[_com(id * 10 + 2, 2, 200, 'Sige po, hintayin namin kayo.')], {'replies': 3}),
      _com(id * 10 + 3, 5, 900, 'Magkano po?', [], {'likes': 5}),
      _com(id * 10 + 4, 4, 1500, 'Ganda! ❤️', [], {'image': pic('party')}),
    ]);

const _can = {'viewers': true, 'reactions': true, 'replies': true, 'close': true, 'schedule': true, 'poll': true, 'question': true, 'mention': true, 'link': true};
const _faces = ['❤️', '😂', '😮', '😢', '👏', '🔥'];
Json _day(int id, String img, String text, int ago, {String? video}) => {'id': id, 'type': video == null ? 'photo' : 'video', 'src': video == null ? pic(img) : clip(video), 'preview': pic(img), 'text': text, 'ago': ago, 'secs': 7};
Json _song(String t, String a) => {'title': t, 'artist': a, 'cover': pic('music'), 'src': clip('song.mp3'), 'at': 0};
final List<Json> _days = [
  {'id': 'user_1', ..._by(_me), 'mine': true, 'items': [_day(11, 'plant', 'Bagong tanim ngayong Pasko 🌱', 3600), _day(12, 'food', '', 1800)], 'extra': {'11': {'mine': true, 'st': {'poll': {'q': 'Itatanim ba sa harap?', 'a': 'Oo', 'b': 'Sa likod'}, 'question': {'q': 'Ano pa ang itatanim ko?'}}}, '12': {'mine': true}}},
  {'id': 'user_2', ..._by(_who(2)), 'mine': false, 'items': [_day(21, 'laptopfix', 'Tapos na ang lima ngayong araw!', 2400), _day(22, 'party', 'Christmas party ng team 🎉', 1200)], 'extra': {'21': {'st': {'question': {'q': 'Ano ang sira ng laptop mo?'}}}, '22': {'song': _song('Pasko sa Tagaytay', 'Sample song')}}},
  {'id': 'user_4', ..._by(_who(4)), 'mine': false, 'items': [_day(41, 'home1', '', 5000), _day(42, 'food', 'Alin ang mas masarap?', 4000)], 'extra': {'41': {'close': true, 'st': {'mention': [{'u': 'paolo.reyes'}]}}, '42': {'st': {'poll': {'q': 'Kape o tsokolate?', 'a': 'Kape ☕', 'b': 'Tsokolate 🍫'}}}}},
  {'id': 'user_5', ..._by(_who(5)), 'mine': false, 'items': [_day(51, 'car1', 'Road trip!', 6000, video: 'reel1.mp4')], 'extra': {}},
  {'id': 'user_6', ..._by(_who(6)), 'mine': false, 'items': [_day(61, 'food', 'Bukas ang order hanggang 5 PM', 9000)], 'extra': {'61': {'st': {'link': {'url': '$_site/market', 'label': 'Umorder dito'}}}}},
];

Json _msg(bool me, String text, int ago, [Json more = const {}]) => {'id': _next++, 'me': me, 'name': 'Marites', 'avatar': pic('f_marites'), 'ago': ago, 'text': text, 'image': '', 'video': '', 'voice': '', 'product': null, 'locked': false, 'unsend': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600, 'top': const <String>[], ...more};
final Map<int, List<Json>> _chat = {};
List<Json> _msgs(int id) => _chat.putIfAbsent(id, () => [
      _msg(false, 'Hello po! Available pa ba ang laptop?', 7200), _msg(true, 'Yes po, available pa. Nasa Tagaytay kami.', 7000, {'product': {'id': 105, 'name': 'Acer Aspire 5', 'price': '₱18,500', 'image': pic('laptop')}}),
      _msg(false, '', 6000, {'image': pic('laptopfix')}), _msg(false, '', 5800, {'voice': clip('song.mp3')}), _msg(true, 'Sige po, kita tayo bukas ng 10 AM. 👍', 300, {'top': ['love']}),
    ]);
final List<Json> _chats = [
  for (final (i, p) in _people.indexed) {'id': 200 + p.id, 'name': p.name, 'avatar': pic(p.face), 'group': false, 'uid': p.id, 'online': i % 2 == 0, 'unread': i < 2, 'last': ['Sige po, kita tayo bukas ng 10 AM. 👍', 'Reacted ❤️ to your My Day', 'Salamat!', 'Nasaan ka na?', 'Order confirmed po', 'Voice message'][i], 'ago': 300 + i * 4000, 'web': false, 'link': '$_site/messages/${200 + p.id}'},
  {'id': 300, 'name': 'Barkada ng Tagaytay', 'avatar': pic('party'), 'group': true, 'uid': 0, 'online': false, 'unread': false, 'last': 'Paolo: Kita-kits sa Sabado!', 'ago': 60000, 'web': false, 'link': '$_site/messages/300'},
];

const _list = {
  'market': [('Acer Aspire 5', '₱18,500', 'Tagaytay City', 'laptop', 'Used'), ('Pocket WiFi, bagong bago', '₱1,250', 'Silang, Cavite', 'electronics', 'New'), ('Washing machine repair kit', '₱850', 'Dasmariñas', 'appliance', 'New'), ('Aso, Shih Tzu puppy', '₱7,000', 'Tagaytay City', 'pet', ''), ('Handyman tools set', '₱2,300', 'Amadeo, Cavite', 'tools', 'Used'), ('Agarwood seedling', '₱150', 'Silang, Cavite', 'agarwood', 'New')],
  'goauto': [('2021 Toyota Fortuner 2.4 G', '₱1,285,000', 'Quezon City', 'car1', 'For Sale'), ('2019 Honda Civic RS', '₱895,000', 'Makati City', 'car2', 'For Sale'), ('2022 Mitsubishi Xpander', '₱920,000', 'Tagaytay City', 'car3', 'For Sale'), ('Toyota Vios for rent', '₱1,800 /day', 'Pasay City', 'car4', 'For Rent'), ('2020 Nissan Navara', '₱1,050,000', 'Calamba', 'car5', 'For Sale'), ('2018 Suzuki Ertiga', '₱560,000', 'Imus, Cavite', 'car6', 'For Sale')],
  'goproperty': [('1BR Condo, furnished', '₱28,000 /mo', 'Makati City', 'home1', 'For Rent'), ('3BR House and lot', '₱5,800,000', 'Silang, Cavite', 'home2', 'For Sale'), ('Lot, 300 sqm, overlooking', '₱3,600,000', 'Tagaytay City', 'home3', 'For Sale'), ('Studio near SM', '₱12,500 /mo', 'Dasmariñas', 'home4', 'For Rent'), ('Townhouse, 2 storey', '₱3,200,000', 'General Trias', 'home5', 'For Sale'), ('Commercial space', '₱45,000 /mo', 'Tagaytay City', 'home6', 'For Rent')],
  'gobusiness': [('Coffee shop, pasalo', '₱650,000', 'Tagaytay City', 'food', 'For Sale'), ('Computer repair shop', '₱420,000', 'Dasmariñas', 'laptopfix', 'For Sale'), ('Looking for a partner: plant nursery', '₱300,000', 'Silang, Cavite', 'plant', 'Joint Venture'), ('Moving service with 2 trucks', '₱1,900,000', 'Imus, Cavite', 'moving', 'For Sale'), ('Events and catering', '₱550,000', 'Alfonso, Cavite', 'party', 'Funding')],
  'agarwood': [('Agarwood seedlings, 1 foot', '₱150', 'Silang, Cavite', 'agarwood', 'Nursery'), ('Agarwood saplings, 3 feet', '₱450', 'Silang, Cavite', 'plant', 'Nursery'), ('Planting tools set', '₱1,200', 'Amadeo, Cavite', 'tools', 'Supplies')],
  'goservices': [('House cleaning', 'From ₱800', 'Tagaytay City', 'cleaning', ''), ('Lipat bahay', 'From ₱3,500', 'Cavite', 'moving', ''), ('Tubero', 'From ₱500', 'Silang', 'sink', ''), ('Aircon cleaning', '₱700', 'Tagaytay City', 'aircon', '')],
  'goevents': [('Christmas Bazaar', 'Free', 'Dec 27 · Tagaytay', 'party', ''), ('Acoustic Night', '₱250', 'Dec 30 · Alfonso', 'music', ''), ('Job Fair 2027', 'Free', 'Jan 9 · Dasmariñas', 'career', ''), ('Plant Swap', 'Free', 'Jan 17 · Silang', 'plant', '')],
};
List<Json> _listing(String m) => [for (final (i, x) in (_list[m] ?? _list['market']!).indexed) {'id': m == 'market' && i == 0 ? 105 : 500 + i, 'title': x.$1, 'price': x.$2, 'sub': x.$3, 'image': pic(x.$4), 'badge': x.$5, 'verified': i % 2 == 0, 'url': m == 'market' ? '$_site/posts/105' : '$_site/$m/listing/${i + 1}'}];
Json _row(_P p, String state) => {'id': p.id, 'kind': 'user', 'title': p.name, 'sub': '@${p.user}', 'image': pic(p.face), 'verified': p.ok, 'state': state, 'url': '$_site/${p.user}'};
Json _space(int i, String kind, String t, String img, String sub, String st) => {'id': i, 'kind': kind, 'title': t, 'sub': sub, 'image': pic(img), 'verified': false, 'state': st, 'url': '$_site/${kind}s/sample$i'};

List<Json> _copy(List l) => [for (final x in l) Map<String, dynamic>.from(x as Map)];

Json _page(String path) {
  final m = RegExp(r'^/(goauto|goproperty|gobusiness|agarwood|goservices|goevents)/listing/(\d+)').firstMatch(path);
  if (m != null) {
    final x = _listing(m[1]!)[int.parse(m[2]!) - 1];
    return {'ok': true, 'title': x['title'], 'blocks': [
      {'t': 'photos', 'v': [x['image'], for (final y in _listing(m[1]!).skip(1).take(2)) y['image']]}, {'t': 'card', 'v': [
        {'t': 'h', 'v': x['title'], 'l': 1}, {'t': 'h', 'v': x['price'], 'l': 1}, {'t': 'tags', 'v': [if ('${x['badge']}'.isNotEmpty) x['badge'], x['sub']]},
        {'t': 'btn', 'v': 'Message', 'main': true, 'url': '$_site/messages/202'}, {'t': 'btn', 'v': 'Request a schedule', 'url': '$_site/goservices/booking'}, {'t': 'btn', 'v': 'Ask for a quote', 'url': '$_site/goservices/post-request'}]},
      {'t': 'card', 'v': [{'t': 'h', 'v': 'At a glance', 'l': 2}, {'t': 'rows', 'v': [
        {'title': 'Sample Shop', 'sub': 'New, no reviews yet', 'image': pic('f_you'), 'round': true, 'url': '$_site/goservices/provider/1'}, {'title': 'At the provider', 'sub': 'Where the work is done', 'icon': 'home', 'color': '#2563EB'}, {'title': '19 years', 'sub': 'Experience', 'icon': 'award', 'color': '#B45309'}]}]},
      {'t': 'card', 'v': [{'t': 'h', 'v': 'Description', 'l': 2}, {'t': 'p', 'v': 'Sample listing for the mobile view. Malinis at kumpleto ang papeles. Message para sa schedule ng pagtingin.'}, {'t': 'more', 'title': 'Read more', 'v': [{'t': 'p', 'v': 'The rest of a long text.'}]}]},
      {'t': 'h', 'v': 'Similar', 'l': 2}, {'t': 'list', 'v': [for (final y in _listing(m[1]!).skip(2)) {'title': y['title'], 'sub': '${y['price']} · ${y['sub']}', 'image': y['image'], 'badge': y['badge'], 'url': y['url']}]},
    ]};
  }
  final post = RegExp(r'^/(goauto|goproperty|goservices|goevents)/(post|create|offer|post-request)').firstMatch(path);
  if (post != null) {
    Json f(String n, String type, String label, [Json more = const {}]) => {'n': n, 'type': type, 'label': label, 'v': '', ...more};
    Json head(String l, String h) => {'n': '', 'type': 'head', 'label': l, 'help': h, 'first': true};
    Json pick(String n, String l, List<String> o) => f(n, 'pick', l, {'v': o.first, 'opts': [for (final x in o) [x, x]]});
    final (title, fields) = switch (post[1]!) {
      'goevents' => ('Create an event', [head('About', 'What is it, and what should people expect?'), f('title', 'text', 'Event name', {'req': true}), f('cover', 'file', 'Cover photo'), f('description', 'long', 'Description', {'req': true}), pick('category', 'Category', ['Festival', 'Workshop', 'Concert']),
        head('When', ''), f('all_day', 'yes', 'All day', {'v': false, 'on': '1'}), f('start_date', 'date', 'Starts', {'v': '2027-01-09'}), f('start_time', 'time', 'Time', {'v': '09:00', 'when': [['all_day', ['1'], true]]}),
        head('Where', ''), pick('loc', 'Where', ['In person', 'Online']), f('venue', 'text', 'Venue name', {'when': [['loc', ['In person'], false]]}), f('online_url', 'text', 'Meeting link', {'when': [['loc', ['Online'], false]]})]),
      _ => ('Post a listing', [head("What you're posting", ''), pick('type', 'Listing type', ['For Sale', 'For Rent', 'Pasalo', 'Looking For']), f('title', 'text', 'Ad title', {'req': true}), f('description', 'long', 'Description'),
        head('Photos', 'Clear photos sell faster.'), f('photos[]', 'gallery', 'Photos', {'v': [['1', pic(post[1] == 'goauto' ? 'car1' : 'home1')]], 'up': _site, 'with': {}, 'max': 20}),
        head('Location', ''), pick('region', 'Region', ['CALABARZON', 'NCR']), pick('province', 'Province', ['Cavite', 'Laguna']), pick('city', 'City', ['Tagaytay City', 'Silang']),
        head('Price', ''), f('price', 'number', 'Asking price', {'req': true}), f('negotiable', 'yes', 'Negotiable', {'v': true, 'on': '1'})]),
    };
    return {'ok': true, 'title': title, 'blocks': [{'t': 'form', 'v': {'kind': 'post', 'url': '$_site$path', 'title': title, 'files': false, 'fields': fields, 'buttons': [{'n': 'action', 'v': 'publish', 'label': 'Publish'}, {'n': 'action', 'v': 'draft', 'label': 'Save draft'}]}}]};
  }
  final mine = accountSample(path);
  if (mine != null) return mine;
  return {'ok': true, 'title': path.split('/').where((s) => s.isNotEmpty).map((s) => '${s[0].toUpperCase()}${s.substring(1)}').join(' › '), 'blocks': [
    {'t': 'h', 'v': 'Sample page', 'l': 1}, {'t': 'p', 'v': 'In the real app this page is read from gokonek.com and drawn by the app. The mobile view here has only sample content.'},
    {'t': 'form', 'v': {'kind': 'site', 'url': '$_site/sample', 'title': 'Sample form', 'files': false, 'buttons': [{'n': '', 'v': '', 'label': 'Save Changes'}], 'fields': [{'n': 'a', 'type': 'text', 'label': 'Name', 'v': 'You', 'req': true}, {'n': 'b', 'type': 'pick', 'label': 'Who can see this', 'v': 'public', 'opts': [['public', 'Everyone'], ['friends', 'Friends']]}, {'n': 'c', 'type': 'yes', 'label': 'Tell me about new followers', 'v': true}]}},
  ]};
}

Json _event(int i, String t, String img, String price, String when, String mon, String day, String place, String word, String by, String face, [Json more = const {}]) => {'id': i, 'title': t, 'price': price, 'free': price == 'Free', 'when': when, 'place': place, 'online': place == 'Online', 'month': mon, 'day': day, 'date': '${mon == 'Dec' ? '2026-12' : '2027-01'}-${day.padLeft(2, '0')}', 'group': 'music', 'word': word, 'image': pic(img), 'host': by, 'host_pic': pic(face), 'host_url': '', 'host_ok': true, 'going': '${12 + i * 9} going', 'faces': [pic('f_aira'), pic('f_ben'), pic('f_jun')], 'saved': i == 2, 'act': price == 'Free' ? 'Register' : 'Get tickets', 'act_kind': '', 'soon': i == 1 ? 'In 2 days' : '', 'km': place == 'Online' ? '' : '${i * 3}.4 km', 'few': i == 2 ? 6 : 0, 'badge': 'Sample', 'url': '$_site/goevents/event/$i-sample', ...more};
final List<Json> _events = [
  _event(1, 'Christmas Bazaar sa Tagaytay', 'party', 'Free', 'Sun, Dec 27 · 9:00 AM', 'Dec', '27', 'Tagaytay City Plaza', 'Community', 'Marites Santos', 'f_marites'),
  _event(2, 'Acoustic Night', 'music', '₱250', 'Wed, Dec 30 · 7:00 PM', 'Dec', '30', 'Alfonso, Cavite', 'Music and arts', 'Paolo Reyes', 'f_paolo'),
  _event(3, 'Job Fair 2027', 'career', 'Free', 'Sat, Jan 9 · 8:00 AM', 'Jan', '9', 'Dasmariñas City', 'Business', 'Ben Garcia', 'f_ben', {'act': 'Going', 'act_kind': 'mine'}),
  _event(4, 'Paano mag-alaga ng agarwood (webinar)', 'plant', 'Free', 'Sun, Jan 17 · 2:00 PM', 'Jan', '17', 'Online', 'Farming', 'Kusina ni Tess', 'f_tess'),
];
Json _eventPage(int id) => {..._events.firstWhere((e) => e['id'] == id, orElse: () => _events.first), 'about': 'Sample event for the mobile view.\n\nMay pagkain, musika at mga tindahan. Dalhin ang buong pamilya!', 'when_long': _events.firstWhere((e) => e['id'] == id, orElse: () => _events.first)['when'], 'address': 'Tagaytay City, Cavite', 'photos': [pic('party'), pic('food'), pic('music')], 'lat': 14.1, 'lng': 120.9, 'join': '', 'notes': '', 'state': id == 3 ? 'going' : '', 'label': '', 'cancelled': '', 'draft': false, 'ended': false, 'closed': '', 'left': 24, 'capacity': 60, 'guests': 0, 'guests_max': 3, 'approval': false, 'waitlist': true, 'register': true, 'wait': 0, 'invited': '', 'ticketed': id == 2, 'types': [{'id': 1, 'name': 'General Admission', 'price': '₱250', 'text': 'Isang inumin kasama', 'perks': ['Upuan sa harap'], 'closed': '', 'max': 5, 'min': 1, 'donation': false, 'least': 250}], 'pass': '', 'manage': '', 'edit': '', 'list': true, 'calendar': '$_site/x', 'category': 'Festivals', 'facts': [['What to wear', 'Casual'], ['Age', 'All ages']]};
final List<Json> _notes = [
  {'id': 1, 'title': 'Bilhin para sa shop', 'text': '', 'items': [[0, 'SSD 512GB x5', 1], [1, 'Thermal paste', 0], [2, 'Laptop keyboard', 0]], 'total': 3, 'done': 1, 'color': 'yellow', 'pinned': 1, 'favorite': 0, 'due': '2026-12-28', 'version': 1, 'body': '<ul class="gn-check"><li data-done="1">SSD 512GB x5</li><li>Thermal paste</li><li>Laptop keyboard</li></ul>'},
  {'id': 2, 'title': 'Ideas para sa GoKonek', 'text': 'Mas mabilis na app\nBagong design ng People at Groups', 'items': [], 'total': 0, 'done': 0, 'color': 'blue', 'pinned': 0, 'favorite': 1, 'due': null, 'version': 1, 'body': '<p>Mas mabilis na app</p><p>Bagong design ng People at Groups</p>'},
  {'id': 3, 'title': 'Agarwood schedule', 'text': 'Diligan tuwing umaga. Vermicast tuwing katapusan ng buwan.', 'items': [], 'total': 0, 'done': 0, 'color': 'green', 'pinned': 0, 'favorite': 0, 'due': null, 'version': 1, 'body': '<p>Diligan tuwing umaga. Vermicast tuwing katapusan ng buwan.</p>'},
];
Json _group(int i, String t, String img, String cat, String members, String st, [Json more = const {}]) => {..._space(i, 'group', t, img, '$members members · Public', st), 'cover': pic(img), 'cat': cat, 'friends': i % 3, 'asks': 0, 'admin': false, 'new': i == 3, ...more};

final _extra = RoomSample(pic, (s) => s);
final _shop = PagesSample(pic, (s) => s);
Future<Json> sample(String a, Map<String, String> q) async {
  final extra = _shop.answer(a, q) ?? _extra.answer(a, q);
  if (extra != null) return extra;
  await Future.delayed(const Duration(milliseconds: 180));
  final page = int.tryParse(q['page'] ?? '') ?? 0, id = int.tryParse(q['id'] ?? '') ?? 0;
  switch (a) {
    case 'home': return {'ok': true, 'uid': 1, 'me': {'avatar': pic('f_you'), 'name': 'You', 'pages': [{'id': 11, 'name': 'Kape at Tinapay', 'picture': pic('food')}]}, 'counts': {'messages': 2, 'notifs': 4}, 'more': false, 'story': {'key': 'k', 'can': _can, 'faces': _faces, 'quick': ['Ang ganda! 😍', 'Happy for you! 🎉', 'Haha! 😂']}, 'stories': _days, 'posts': _posts};
    case 'reels': return {'ok': true, 'more': false, 'items': [_post(120, 7, 9000, 'Road trip sa Tagaytay! 🚗', {'video': {'thumb': pic('car1'), 'src': clip('reel1.mp4'), 'kind': 'reel', 'vid': 0}}), _post(121, 6, 20000, 'Noche Buena prep, isang minuto lang.', {'video': {'thumb': pic('food'), 'src': clip('reel2.mp4'), 'kind': 'reel', 'vid': 0}})]};
    case 'comments':
      final p = _posts.firstWhere((x) => x['id'] == id, orElse: () => _post(id, 2, 5000, 'Sample post', {'photos': [pic('party')]}));
      return {'ok': true, 'post': p, 'comments': _copy(_commentsOf(id)), 'more': false};
    case 'replies': return {'ok': true, 'more': false, 'items': [_com(_next++, 5, 4000, 'Kasama ako!'), _com(_next++, 6, 3800, 'Dalhan ko kayo ng kape. ☕')]};
    case 'who': return {'ok': true, 'more': false, 'items': [for (final (i, p) in _people.indexed) {..._row(p, 'friends'), 'reaction': ['like', 'love', 'haha', 'wow', 'like', 'love'][i]}]};
    case 'profile':
      final p = id > 0 ? _who(id) : [_me, ..._people].firstWhere((x) => x.user == q['u'], orElse: () => _people.first);
      if (q['f'] == 'reel') return {'ok': true, 'more': false, 'posts': [for (final x in _posts) if (x['uid'] == p.id && x['video'] != null) x]};
      final day = _days.where((d) => p.id == 1 ? d['mine'] == true : d['name'] == p.name).firstOrNull;
      return {'ok': true, 'more': false, 'user': {'about': [['work', 'Owner at', 'Green Leaf Nursery', 'work'], ['city', 'Lives in', 'Tagaytay City', 'city'], ['home', 'From', 'Silang, Cavite', 'home'], ['date', 'Joined', 'October 2026', 'date']],
        if (p.id == 1) 'see': [for (final (k, n, v) in const [('bio', 'Bio', 'public'), ('work', 'Work', 'public'), ('city', 'Current city', 'friends'), ('home', 'Hometown', 'me'), ('date', 'Date joined', 'public'), ('friends', 'Friends list', 'public')]) <String, dynamic>{'k': k, 'name': n, 'v': v}],
        'people': [for (final x in _people) if (x.id != p.id) {'id': x.id, 'title': x.name, 'image': pic(x.face)}], if (day != null) 'day': day, if (day != null) 'story': {'key': 'k', 'can': _can, 'faces': _faces, 'quick': ['Ang ganda! 😍']},
        'id': p.id, 'username': p.user, ..._by(p), 'cover': pic(p.id.isEven ? 'party' : 'home2'), 'bio': 'Sample member', 'friends': 128, 'followers': 1240, 'posts': 36, 'rel': p.id == 1 ? 'me' : p.id == 3 ? 'none' : 'friends', 'friends_on': true, 'following': true, 'chat_web': false, 'url': '$_site/${p.user}'}, 'posts': [for (final x in _posts) if (x['uid'] == p.id) x]};
    case 'chats': return {'ok': true, 'items': _copy(_chats), 'more': false};
    case 'chat':
      final to = int.tryParse(q['uid'] ?? '') ?? 0, cid = id > 0 ? id : 200 + to;
      final c = _chats.firstWhere((x) => x['id'] == cid, orElse: () => {..._chats.first, 'id': cid, 'uid': to, 'name': _who(to).name, 'avatar': pic(_who(to).face)});
      return {'ok': true, 'chat': c, 'reacts': const [['like', '👍', 'Like'], ['love', '❤️', 'Love'], ['super', '🌟', 'Superlike'], ['haha', '😂', 'Haha'], ['fire', '🔥', 'Fire']], 'key': 'k', 'typing': '', 'seen': _who(c['uid'] as int? ?? 2).name, 'more': false, if (cid == 204) 'care': _shop.bar(), 'messages': [for (final m in _copy(_msgs(cid))) if (cid == 204 && m['me'] == true) {...m, 'by': 'Aira Sample'} else m]};
    case 'notifs': return {'ok': true, 'more': false, 'requests': [{'id': 3, 'name': 'Jun Dela Cruz', 'avatar': pic('f_jun')}], 'items': [for (final (i, t) in [(2, 'reacted ❤️ to your My Day'), (4, 'commented on your post'), (5, 'mentioned you in their My Day'), (6, 'shared your post'), (7, 'started following you')].indexed) {'id': i + 1, 'name': _who(t.$1).name, 'avatar': pic(_who(t.$1).face), 'text': t.$2, 'ago': 500 + i * 7000, 'unread': i < 2, 'url': '$_site/posts/109'}]};
    case 'market': return {'ok': true, 'more': false, 'items': _listing('market').where((x) => '${x['title']}'.toLowerCase().contains((q['q'] ?? '').toLowerCase())).toList(), 'cats': [{'id': 1, 'name': 'Laptops'}, {'id': 2, 'name': 'Appliances'}, {'id': 3, 'name': 'Pets'}]};
    case 'module' when q['m'] == 'goevents':
      if (id > 0) return {'ok': true, 'token': 't', 'flash': [], 'event': _eventPage(id), 'items': [for (final e in _events) if (e['id'] != id) e], 'more': false};
      final now = DateTime.now(), l = q['mine'] == 'created' || q['mine'] == 'invitations' || q['mine'] == 'past' ? <Json>[] : [for (final e in _events) if (q['mine'] != 'going' || e['id'] == 3) if (q['mine'] != 'saved' || e['saved'] == true) if (q['price'] != 'free' || e['free'] == true) if (q['type'] != 'online' || e['online'] == true) if (q['day'] == null || e['date'] == q['day']) if (q['from'] == null || ('${e['date']}'.compareTo(q['from']!) >= 0 && '${e['date']}'.compareTo(q['to']!) <= 0)) if ('${e['title']}'.toLowerCase().contains('${q['q'] ?? ''}'.toLowerCase())) e];
      return {'ok': true, 'token': 't', 'items': l, 'more': false, 'total': l.length, 'near': true, 'art': '', 'invites': 0, 'featured': _events.take(2).toList(), 'nearby': _events.take(3).toList(),
        'days': [for (var i = 0; i < 14; i++) () { final d = now.add(Duration(days: i)), k = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}'; return {'d': k, 'w': i == 0 ? 'Today' : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1], 'n': d.day, 'has': _events.where((e) => e['date'] == k).length}; }()],
        'groups': [for (final (sl, n, im) in const [('music', 'Music and arts', 'music'), ('community', 'Community', 'party'), ('business', 'Business', 'career'), ('agriculture', 'Farming', 'plant'), ('food', 'Food', 'food')]) {'slug': sl, 'name': n, 'pic': pic(im), 'count': 1}]};
    case 'module': return {'ok': true, 'more': false, 'items': _listing(q['m'] ?? 'goauto').where((x) => '${x['title']}'.toLowerCase().contains((q['q'] ?? '').toLowerCase())).toList()};
    case 'posts': return {'ok': true, 'more': false, 'posts': [for (final x in _posts) if (x['type'] != 'ad' && (q['g'] != 'saved' || x['saved'] == true)) x]};
    case 'group_blocked': return {'ok': true, 'uid': 3, 'id': 4, 'privacy': 'closed', 'more': false, 'items': [{'id': 31, 'name': 'Aira Lim', 'username': 'x', 'image': '', 'verified': true, 'by': 'Aira Lim', 'ago': 4000}]};
    case 'group_history': return {'ok': true, 'uid': 3, 'id': 4, 'privacy': 'closed', 'more': false, 'items': [{'id': 2, 'action': 'decline', 'name': 'Aira Lim', 'image': '', 'text': 'declined the request of Ben Cruz', 'note': 'Aira Lim', 'ago': 400}, {'id': 1, 'action': 'rules', 'name': 'Aira Lim', 'image': '', 'text': 'changed the rules and questions', 'note': '', 'ago': 90000}]};
    case 'group_members': return {'ok': true, 'uid': 3, 'id': 4, 'title': 'Laptop Repair PH', 'privacy': 'closed', 'count': 3, 'more': false, 'items': [{'id': 20, 'name': 'Marco Santos', 'username': 'marco', 'image': '', 'verified': true, 'owner': true, 'admin': true}, {'id': 21, 'name': 'Aira Lim', 'username': 'aira', 'image': '', 'verified': false, 'owner': false, 'admin': true}, {'id': 22, 'name': 'Ben Cruz', 'username': 'ben', 'image': '', 'verified': false, 'owner': false, 'admin': false}]};
    case 'group_requests': return {'ok': true, 'reasons': ['We are not taking new members right now.'], 'id': 4, 'title': 'Laptop Repair PH', 'privacy': 'closed', 'more': false, 'items': [{'id': 9, 'name': 'Aira Lim', 'username': 'ana', 'image': '', 'verified': true, 'agreed': true, 'answers': [['Bakit gusto mong sumali?', 'Para matuto mag-ayos ng laptop']]}, {'id': 10, 'name': 'Paolo Reyes', 'username': 'ben', 'image': '', 'verified': false, 'agreed': false, 'answers': []}]};
    case 'group_new': return {'ok': true, 'address': 'laptop.repair2', 'country': '174', 'language': '1', 'categories': [['19', 'Buy and Sell'], ['20', 'Local Community']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
    case 'group_edit': return {'ok': true, 'id': 4, 'title': 'Laptop Repair PH', 'name': 'x', 'about': 'Tulungan sa pag-ayos ng laptop.', 'privacy': 'closed', 'privacy_was': 'closed', 'category': '19', 'country': '174', 'language': '1', 'chat': false, 'publish': true, 'approve': true, 'avatar': '', 'cover': '', 'own_avatar': true, 'own_cover': false, 'asks': 2, 'waits': 1, 'owner': true, 'can_chat': true, 'can_earn': true, 'categories': [['19', 'Buy and Sell'], ['20', 'Local Community']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
    case 'group_settings': return {'ok': true, 'id': 4, 'title': 'Laptop Repair PH', 'privacy': 'closed', 'rules': ['Stay on the topic of the group.'], 'questions': ['Bakit gusto mong sumali?'], 'site': ['No politics.', 'Be respectful.'], 'sets': [{'name': 'Community', 'rules': ['Keep posts useful for people in the area.']}]};
    case 'group_rules': return {'ok': true, 'title': 'Laptop Repair PH', 'privacy': 'closed', 'join': true, 'rules': ['Be kind and respectful to everyone', 'No politics', 'No scams or fake offers'], 'questions': ['Bakit gusto mong sumali?', 'Taga saan ka?']};
    case 'space': return {'ok': true, 'more': false, 'space': {'id': 1, 'kind': q['t'] ?? 'group', 'title': 'Tagaytay Buy and Sell', 'about': 'Bili at benta sa Tagaytay at kalapit bayan.', 'cover': pic('home3'), 'avatar': pic('party'), 'count': 4210, 'state': 'in', 'privacy': 'public', 'admin': false, 'open': true, 'paid': false, 'verified': false, 'post': true, 'url': '$_site/groups/sample1'}, 'posts': [_posts[5], _posts[0]]};
    case 'people': return {'ok': true, 'more': false, 'requests': 1, 'sent': 2, 'city': 'Tagaytay City', 'no_place': false, 'hide': true, 'link': '$_site/you?ref=you', 'genders': [['1', 'Male'], ['2', 'Female']], 'invite': {'joined': 4, 'verified': 2, 'earned': '₱2.00', 'amount': '₱1.00', 'qr': 'sample', 'next': {'pct': 40, 'left': 3, 'name': 'Connector', 'icon': '🌟'}}, 'items': [for (final (i, p) in _people.indexed) if (q['tab'] != 'verified' || p.ok) if (!'${q['q'] ?? ''}'.isNotEmpty || p.name.toLowerCase().contains('${q['q']}'.toLowerCase())) if (q['t'] != 'requests' || i == 1) if (q['t'] != 'sent' || i > 3) {..._row(p, switch (q['t']) { 'requests' => 'asked_me', 'sent' => 'asked', 'suggest' || 'find' => 'none', _ => 'friends' }), 'cover': pic(const ['party', 'home2', 'plant', 'car1', 'food', 'music'][i]), 'city': const ['Tagaytay City', 'Silang', 'Dasmariñas', 'Makati City', 'Alfonso', ''][i], 'work': const ['Shop owner', '', 'Teacher', 'Driver', '', 'Nurse'][i], 'mutual': i * 2}]};
    case 'groups': return {'ok': true, 'more': false, 'counts': {'pending': 0, 'invites': 1, 'requests': 0}, 'cats': [for (final (id, n, ic) in const [(19, 'Buy and Sell / Marketplace', 'store'), (20, 'Local Community', 'map-marker-alt'), (22, 'Investing', 'chart-line'), (23, 'Home and Garden', 'home')]) {'id': id, 'name': n, 'icon': ic, 'count': 1}], 'items': q['t'] == 'managed' ? [] : [_group(1, 'Tagaytay Buy and Sell', 'party', 'Buy and Sell', '4.2K', q['t'] == 'mine' ? 'in' : ''), _group(2, 'Cavite Plant Lovers', 'plant', 'Home and Garden', '980', q['t'] == 'mine' ? 'in' : ''), if (q['t'] != 'mine') _group(3, 'Laptop Repair PH', 'laptopfix', 'Technology', '310', ''), if (q['t'] != 'mine') _group(4, 'Car Owners ng Cavite', 'car2', 'Automotive', '1.6K', '')]};
    case 'browse':
      if (q['t'] == 'watch') return {'ok': true, 'more': false, 'posts': [for (final x in _posts) if (x['type'] != 'ad' && x['video'] != null) x, _post(130, 6, 9000, 'Noche Buena prep', {'video': {'thumb': pic('food'), 'src': clip('reel1.mp4'), 'kind': 'video', 'vid': 0}})]};
      final rows = {'jobs': [('Computer Technician', '₱18,000 to ₱25,000 / Month · Full Time · Tagaytay City', 'laptopfix'), ('Nursery Helper', '₱550 / Day · Part Time · Silang, Cavite', 'plant')], 'blogs': [('5 tips para bumilis ang laptop mo', 'Marites Santos · Technology', 'laptop'), ('Saan masarap kumain sa Tagaytay', 'Aira Lim · Food', 'food')]}[q['t']] ?? const <(String, String, String)>[];
      return {'ok': true, 'more': false, 'cats': [{'id': 1, 'name': 'Technology'}, {'id': 2, 'name': 'Food'}], 'items': [for (final (i, x) in rows.indexed) {'id': 700 + i, 'title': x.$1, 'sub': x.$2, 'image': pic(x.$3), 'by': _who(2 + i).name, 'avatar': pic(_who(2 + i).face), 'ago': 9000 * (i + 1), 'url': '$_site/posts/${700 + i}'}]};
    case 'games': return {'ok': true, 'more': false, 'items': const []};
    case 'ai': return {'ok': true, 'can': true, 'key': 'k', 'name': 'You', 'credits': {'left': '50', 'cost': '1'}};
    case 'notes':
      switch (q['do']) {
        case 'side': return {'ok': true, 'counts': {'all': 3, 'favorites': 1, 'late': 1, 'reminders': 0}, 'folders': [{'id': 1, 'name': 'Shop'}], 'tags': [{'id': 1, 'name': 'trabaho'}]};
        case 'list': return {'ok': true, 'more': false, 'page': 1, 'notes': [for (final n in _notes) if (q['view'] != 'favorites' || n['favorite'] == 1) if ('${n['title']}'.toLowerCase().contains('${q['q'] ?? ''}'.toLowerCase())) n]};
        case 'get': return {'ok': true, 'note': Map<String, dynamic>.from(_notes.firstWhere((n) => '${n['id']}' == q['id'], orElse: () => _notes.first))};
        case 'tasks': return {'ok': true, 'today': '2026-12-25', 'tally': {'today': 1, 'overdue': 1}, 'tasks': [{'id': 1, 'title': 'Tawagan ang supplier ng SSD', 'description': '', 'priority': 3, 'due': '2026-12-24', 'repeat': 'none', 'done_at': null}, {'id': 2, 'title': 'I-test ang bagong app', 'description': 'Lahat ng pages', 'priority': 4, 'due': '2026-12-26', 'repeat': 'none', 'done_at': null}]};
        case 'reminders': return {'ok': true, 'due': [], 'upcoming': [{'id': 1, 'title': 'Bayaran ang kuryente', 'note': 0, 'local': '2026-12-28T09:00'}]};
      }
      return {'ok': true, 'id': 1, 'version': 2, 'note': _notes.first};
    case 'photos': return {'ok': true, 'more': false, 'items': [for (final (i, n) in ['home1', 'home2', 'party', 'music', 'food', 'plant'].indexed) {'id': i, 'src': pic(n)}]};
    case 'search':
      final s = (q['q'] ?? '').toLowerCase();
      if (q['t'] == 'posts') return {'ok': true, 'more': false, 'items': [for (final x in _posts) if (x['type'] != 'ad' && '${x['text']}'.toLowerCase().contains(s)) x]};
      if (q['t'] == 'users') return {'ok': true, 'more': false, 'items': [for (final p in _people) if (p.name.toLowerCase().contains(s)) _row(p, 'friends')]};
      return {'ok': true, 'more': false, 'items': const []};
    case 'setup': return {'ok': true, 'video_cats': [{'id': 1, 'name': 'General'}, {'id': 2, 'name': 'Comedy'}, {'id': 3, 'name': 'Education'}], 'name': 'You', 'avatar': pic('f_you'), 'privacy': ['public', 'friends', 'me'], 'privacy_now': 'public', 'photos': true, 'video': true, 'reel': true, 'poll': true, 'place': true, 'story': true, 'reel_max': 60, 'sell': true, 'fee': '', 'max_photos': 10,
        'day': {'key': 'k', 'can': _can, 'days': 7, 'hours': [1, 6, 24, 168], 'song': true, 'highlights': true}, 'anonymous': true, 'schedule': true,
        'feelings': [['Feeling', 'Feeling', 'How are you feeling?'], ['Watching', 'Watching', 'What are you watching?'], ['Eating', 'Eating', 'What are you eating?'], ['Celebrating', 'Celebrating', 'What are you celebrating?'], ['Traveling To', 'Traveling To', 'Where are you going?']], 'moods': [for (final m in ['Happy', 'Loved', 'Strong', 'Sad', 'Tired', 'Sleepy']) [m, m]],
        'colors': [for (final (i, c) in [['#8E1230', '#E0762B'], ['#1D4F91', '#24B3C8'], ['#0E7A43', '#A5C93B'], ['#22252B', '#5C6673']].indexed) {'id': i + 1, 'a': c[0], 'b': c[1], 'image': '', 'ink': '#FFFFFF'}],
        'cats': [{'id': 1, 'up': 0, 'name': 'Computers'}, {'id': 2, 'up': 1, 'name': 'Laptops'}, {'id': 3, 'up': 0, 'name': 'Pets'}]};
    case 'guide': return {'ok': true, 'name': 'Laptops', 'cond': true, 'note': '', 'write': '', 'photos': 'Front, keyboard, ports and the screen turned on', 'fields': [{'k': 'brand', 'label': 'Brand', 'type': 'suggest', 'req': true, 'opts': ['Acer', 'Asus', 'HP', 'Lenovo'], 'unit': '', 'hint': ''}, {'k': 'ram', 'label': 'Memory', 'type': 'select', 'req': false, 'opts': ['4 GB', '8 GB', '16 GB'], 'unit': '', 'hint': ''}]};
    case 'page': return q['modal'] != '' ? {..._page('/sample'), 'title': 'Create'} : _page(q['path'] ?? '');
    case 'read': return _read(q);
    case 'post': return _write(q);
  }
  return {'ok': true, 'counts': {'messages': 2, 'notifs': 4}};
}

final _close = {4};
final List<Json> _high = [{'id': 1, 'title': 'Travel', 'cover': pic('car1'), 'count': 2}, {'id': 2, 'title': 'Shop', 'cover': pic('laptopfix'), 'count': 1}];
Json _read(Map<String, String> q) {
  Json f(_P p) => {'id': p.id, 'user': p.user, 'name': p.name, 'pic': pic(p.face), 'on': _close.contains(p.id)};
  final s = (q['q'] ?? '').toLowerCase();
  if (q['import'] == '1') return {'on': true, 'left': 500};
  if (q['drafts'] == '1') return {'list': [{'name': 'Epson L3210 Printer', 'price': 5500, 'status': 'old', 'quantity': 0, 'location': 'Tagaytay City', 'text': 'Walang sira, 8 months used.', 'several': false, 'cat': 0, 'cat_name': 'Printers & Scanners', 'specs': <String, String>{}, 'else': null, 'photos': <String>[], 'id': 1}, {'name': 'Toyota Vios 2015', 'price': 380000, 'status': '', 'quantity': 0, 'location': '', 'text': '', 'several': false, 'cat': 0, 'cat_name': '', 'specs': <String, String>{}, 'else': {'n': 'GoAuto', 'u': 'https://gokonek.com/goauto', 't': 'Vehicles and parts'}, 'photos': <String>[], 'id': 2}]};
  switch (q['do']) {
    case 'p_viewers': return {'ok': true, 'count': 6, 'poll': q['media_id'] == '11' ? [7, 3] : null, 'question': q['media_id'] == '11' ? 'Ano pa ang itatanim ko?' : null, 'answers': q['media_id'] == '11' ? [{'name': 'Aira Lim', 'url': '$_site/aira.lim', 'text': 'Calamansi! 🍋', 'ago': '20m'}] : [], 'people': [for (final (i, p) in _people.indexed) {'name': p.name, 'url': '$_site/${p.user}', 'pic': pic(p.face), 'react': i < 3 ? _faces[i] : null, 'replied': i == 1, 'said': i == 1 ? ['Happy for you! 🎉'] : [], 'ago': '${i * 6 + 2}m'}]};
    case 'p_counts': return {'counts': {'11': 6, '12': 6}, 'faces': {'11': ['❤️', '😂', '😮']}};
    case 'list': return {'tracks': [for (final (i, t) in ['Pasko sa Tagaytay', 'Kape sa Umaga', 'Road Trip', 'Tahanan'].indexed) if (t.toLowerCase().contains((q['query'] ?? '').toLowerCase())) {'provider': 'library', 'id': '$i', 'title': t, 'artist': 'Sample song', 'cover': pic(['music', 'food', 'car1', 'home1'][i]), 'source': clip('song.mp3')}]};
    case 'p_cf_list': return {'ok': true, 'list': [for (final p in _people) if (_close.contains(p.id)) f(p)], 'friends': [for (final p in _people) if (p.name.toLowerCase().contains(s)) f(p)]};
    case 'p_scheduled': return {'ok': true, 'items': [{'id': 77, 'at': DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000, 'close': false, 'photo': true, 'src': pic('party'), 'text': 'See you tomorrow!'}]};
    case 'hl_list': return {'highlights': _copy(_high)};
    case 'hl_items': return {'highlight': {'id': 1, 'user_id': 1, 'title': 'Highlight', 'items': [for (final (i, n) in ['car1', 'home3'].indexed) {'media_id': 700 + i, 'type': 'photo', 'src': pic(n), 'preview': pic(n), 'text': i == 0 ? 'Road trip!' : '', 'time': '2026-12-1$i 08:00:00', 'music': null}]}};
    case 'hl_archive': return {'highlights': _copy(_high), 'items': [for (final (i, n) in ['plant', 'food', 'car1', 'home3', 'party', 'music'].indexed) {'media_id': 710 + i, 'type': 'photo', 'src': pic(n), 'preview': pic(n), 'text': '', 'time': '2026-12-10'}]};
    case 'friends': return {'ok': true, 'list': [for (final p in _people) if (p.name.toLowerCase().contains(s)) f(p)]};
  }
  return {'ok': true};
}

Json _write(Map<String, String> q) {
  final path = q['path'] ?? '', act = q['do'] ?? '', id = int.tryParse(q['id'] ?? '') ?? 0;
  if (q['action'] == 'send_message') return {'conversation_key': 'a', 'message': {'role': 'assistant', 'content': 'Sample answer ito para sa mobile view. Sa totoong app, ang **GK AI** ng gokonek.com ang sasagot.'}, 'hits': {'users': [{'name': 'Marites Santos', 'picture': pic('f_marites'), 'url': '$_site/marites.santos'}]}};
  if (q['action'] == 'list_conversations') return {'conversations': [{'title': 'Paano mag-post ng laptop', 'public_key': 'a'}]};
  if (act == 'many_split') return {'ok': 1, 'left': 500, 'cut': 0, 'items': [{'title': 'Epson L3210', 'text': 'Epson L3210 5,500'}]};
  if (act == 'import' && q['draft'] == '1') return {'ok': 1, 'left': 499, 'draft': {...{'name': 'Epson L3210 Printer', 'price': 5500, 'status': 'old', 'quantity': 0, 'location': 'Tagaytay City', 'text': 'Walang sira, 8 months used.', 'several': false, 'cat': 0, 'cat_name': 'Printers & Scanners', 'specs': <String, String>{}, 'else': null, 'photos': <String>[], 'id': 1}, 'id': _next++}};
  if (act == 'import') return {'ok': 1, 'left': 19, 'item': {'name': 'Acer Aspire 5, 8 GB RAM', 'price': 18500, 'status': 'old', 'quantity': 0, 'location': 'Tagaytay City', 'text': 'Isang taon ko lang nagamit, makinis pa.\nMay kasamang charger.', 'several': false, 'cat': 0, 'specs': <String, String>{}, 'else': null, 'photos': <String>[]}};
  if (path.endsWith('/profile_privacy.php')) return {'ok': true, 'items': [for (final k in q['item'] == 'all' ? const ['bio', 'work', 'city', 'home', 'date', 'friends'] : [q['item']]) {'k': k, 'v': q['level']}]};
  if (act == 'p_vote') return {'ok': true, 'poll': q['option'] == '0' ? [12, 7] : [11, 8]};
  if (act == 'p_cf_set') { final f = int.parse(q['friend_id']!); q['on'] == '1' ? _close.add(f) : _close.remove(f); }
  if (act == 'hl_create') _high.insert(0, {'id': _next++, 'title': '${q['title']}'.isEmpty ? 'Highlights' : q['title'], 'cover': pic('party'), 'count': 1});
  if (act == 'hl_delete') _high.removeWhere((h) => h['id'] == id);
  if (act == 'hl_update') { for (final h in _high) { if (h['id'] == id) h['title'] = q['title']; } }
  if (path.endsWith('/comment.php')) {
    final voice = q['voice_note'] != null && q['voice_note'] != 'null', photo = q['photo'] != null && q['photo'] != 'null';
    final c = _com(_next++, 1, 1, q['message'] ?? '', <Json>[], {'voice': voice ? clip('song.mp3') : '', 'image': photo ? pic('party') : '', 'likes': 0});
    if (q['handle'] == 'post') { _commentsOf(id).insert(0, c); } else { for (final l in _comments.values) { for (final x in l) { if (x['id'] == id) { (x['list'] as List).add(c); x['replies'] = (x['replies'] as int) + 1; } } } }
  }
  if (act == 'delete_comment') { for (final l in _comments.values) { l.removeWhere((x) => x['id'] == id); for (final x in l) { (x['list'] as List).removeWhere((r) => r['id'] == id); } } }
  if (path.endsWith('/chat/post.php')) {
    final to = q['recipients'] == null ? 0 : int.tryParse('${(jsonDecode(q['recipients']!) as List).first}') ?? 0, cid = int.tryParse(q['conversation_id'] ?? '') ?? 200 + to;
    _msgs(cid).add(_msg(true, q['message'] ?? '', 1, {'image': q['photo'] != null ? pic('party') : '', 'voice': q['voice_note'] != null ? clip('song.mp3') : ''}));
    return {'conversation_id': cid};
  }
  if (act == 'gb_privacy') { for (final l in _chat.values) { l.removeWhere((m) => '${m['id']}' == q['message_id']); } }
  if (act == 'create' && path.contains('chat-plus')) { _chats.insert(0, {'id': _next, 'name': q['name'], 'avatar': pic('party'), 'group': true, 'uid': 0, 'online': false, 'unread': false, 'last': 'New group', 'ago': 1, 'web': false, 'link': '$_site/messages/$_next'}); _chat[_next] = [_msg(true, '👥 ${q['name']}', 1)]; return {'ok': true, 'cid': _next++}; }
  if (path.endsWith('/posts/post.php')) {
    final o = q['poll_options'] == null ? null : (jsonDecode(q['poll_options']!) as List);
    _posts.insert(0, _post(_next++, 1, 1, q['message'] ?? '', {'likes': 0, 'comments': 0, 'top': <String>[], if (q['photos'] != null) 'photos': [pic('party')], if ('${q['feeling_action']}'.isNotEmpty) 'feel': 'is ${q['feeling_action']} ${q['feeling_value']}', if (o != null) 'poll': [for (final (i, t) in o.indexed) {'id': i + 50, 'text': '$t', 'votes': 0, 'mine': false}], if (q['colored_pattern'] != null) 'color': {'a': '#8E1230', 'b': '#E0762B', 'image': '', 'ink': '#FFFFFF'}}));
  }
  if (path.endsWith('/posts/story.php') && act == 'publish') { final o = jsonDecode(q['gostory_opts'] ?? '{}') as Map; (_days.first['items'] as List).add(_day(_next, 'party', q['message'] ?? '', 1)); (_days.first['extra'] as Map)['$_next'] = {'mine': true, 'close': o['audience'] == 'close', 'st': o['stickers'] ?? {}, if (q['gostory_music'] != null) 'song': _song('Pasko sa Tagaytay', 'Sample song')}; _next++; }
  if (act == 'delete_post' ) _posts.removeWhere((p) => p['id'] == id);
  return {'ok': true};
}
