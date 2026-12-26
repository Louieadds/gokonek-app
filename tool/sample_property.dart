// Made-up GoProperty listings: for the automatic tests and the mobile view.
import 'package:gokonek_app/native/api.dart';

class PropertySample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  PropertySample(this.pic, this.say);

  final asked = <Map<String, String>>[]; // every question of the app, for the tests
  static const _site = 'https://gokonek.com';
  Json _p(int id, String t, String price, int n, String obj, String cat, String town, int beds, double km, String img, {bool star = false}) => {'id': id, 'title': say(t), 'price': price, 'n': n, 'obj': obj, 'cat': cat, 'beds': beds, 'far': km, 'sub': say('$town${beds > 0 ? ' · $beds BR' : ''}'), 'image': pic(img), 'badge': _obj[obj]!, 'verified': id.isEven, 'featured': star, 'url': '$_site/goproperty/listing/$id'};
  static const _obj = {'for-sale': 'For Sale', 'for-rent': 'For Rent', 'pre-selling': 'Pre-Selling', 'foreclosed-property': 'Foreclosed', 'assume-balance-pasalo': 'Pasalo'};
  static const _cat = {'residential': 'Residential', 'land-and-lots': 'Land and Lots', 'commercial': 'Commercial', 'agricultural-and-farm': 'Farm'};
  late final List<Json> all = [
    _p(1, '1BR Condo, furnished', '₱28,000 /mo', 28000, 'for-rent', 'residential', 'Makati City', 1, 52, 'home1', star: true),
    _p(2, '3BR House and lot', '₱5,800,000', 5800000, 'for-sale', 'residential', 'Silang, Cavite', 3, 11.4, 'home2'),
    _p(3, 'Lot, 300 sqm, overlooking', '₱3,600,000', 3600000, 'for-sale', 'land-and-lots', 'Tagaytay City', 0, 0.8, 'home3'),
    _p(4, 'Studio near SM', '₱12,500 /mo', 12500, 'for-rent', 'residential', 'Dasmariñas', 1, 24, 'home4'),
    _p(5, 'Townhouse, 2 storey', '₱3,200,000', 3200000, 'pre-selling', 'residential', 'General Trias', 2, 31, 'home5'),
    _p(6, 'Commercial space', '₱45,000 /mo', 45000, 'for-rent', 'commercial', 'Tagaytay City', 0, 2.3, 'home6'),
  ];
  late final List<Json> mine = [
    {...all[1], 'id': 21, 'status': 'active', 'edit': '$_site/goproperty/post/21'}, {...all[2], 'id': 22, 'status': 'draft', 'edit': '$_site/goproperty/post/22'},
    {...all[4], 'id': 23, 'status': 'draft', 'edit': '$_site/goproperty/post/23'}, {...all[5], 'id': 24, 'status': 'pending', 'edit': '$_site/goproperty/post/24'}, {...all[3], 'id': 25, 'status': 'sold', 'edit': '$_site/goproperty/post/25'},
  ];
  static const _places = [('Tagaytay City, Cavite', 14.1153, 120.9621), ('Silang, Cavite', 14.2306, 120.975), ('Makati City, Metro Manila', 14.5547, 121.0244), ('Dasmariñas, Cavite', 14.3294, 120.9367)];

  Json? answer(String a, Map<String, String> q) {
    if (a == 'module' && q['m'] == 'goproperty') {
      asked.add({...q});
      if (q['mine'] == '1') {
        final l = [for (final x in mine) if ((q['status'] ?? '').isEmpty || x['status'] == q['status']) {...x}], n = <String, int>{};
        for (final x in mine) { n['${x['status']}'] = (n['${x['status']}'] ?? 0) + 1; }
        return {'ok': true, 'items': l, 'more': false, 'counts': n};
      }
      final obj = [for (final e in q.entries) if (e.key.startsWith('obj[')) e.value], cat = [for (final e in q.entries) if (e.key.startsWith('cat[')) e.value], near = q['lat'] != null, km = int.tryParse(q['km'] ?? '') ?? 0;
      num n(String k) => num.tryParse(q[k] ?? '') ?? 0;
      final l = [for (final x in all) if ((obj.isEmpty || obj.contains(x['obj'])) && (cat.isEmpty || cat.contains(x['cat'])) && (x['n'] as int) >= n('pmin') && (n('pmax') == 0 || (x['n'] as int) <= n('pmax')) && (x['beds'] as int) >= n('beds') && (q['verified'] != '1' || x['verified'] == true) && (!near || km == 0 || (x['far'] as num) <= km) && '${x['title']} ${x['sub']}'.toLowerCase().contains((q['q'] ?? '').toLowerCase())) {...x, 'km': near ? x['far'] : null}];
      if (near && (q['sort'] ?? '').isEmpty) l.sort((x, y) => (x['far'] as num).compareTo(y['far'] as num));
      if (q['sort'] == 'price_low') l.sort((x, y) => (x['n'] as int).compareTo(y['n'] as int));
      if (q['sort'] == 'price_high') l.sort((x, y) => (y['n'] as int).compareTo(x['n'] as int));
      return {'ok': true, 'items': l, 'more': false, 'total': l.length, 'pin': near ? {'lat': 1, 'lng': 1, 'label': q['place'], 'km': km} : null, 'choices': {
        'obj': [for (final e in _obj.entries) {'v': e.key, 'name': say(e.value)}], 'cat': [for (final e in _cat.entries) {'v': e.key, 'name': say(e.value)}], 'price': [5000, 10000, 20000, 50000, 1000000, 3000000, 5000000, 10000000], 'km': [2, 5, 10, 20, 50]}};
    }
    if (a == 'read' && '${q['path']}'.endsWith('/api/places')) { final w = '${q['q']}'.toLowerCase(); return {'ok': true, 'items': [if (w != 'tagaytay') for (final (l, lat, lng) in _places) if (l.toLowerCase().contains(w)) {'label': say(l), 'type': 'city', 'lat': lat, 'lng': lng, 'city_id': 1}]}; }
    if (a == 'read' && '${q['path']}'.endsWith('/api/place_near')) return {'ok': true, 'label': say('Tagaytay City, Cavite'), 'city_id': 35};
    if (a == 'property') {
      asked.add({...q});
      if (q['do'] == 'publish_many') {
        var n = 0;
        for (final x in mine) { if (x['status'] == 'draft' && (q['mode'] == 'all' || '${x['id']}' == q['one'])) { if (x['id'] == 23) continue; x['status'] = 'active'; n++; } }
        return {'say': [if (n > 0) ['s', '$n published.'], if (q['mode'] == 'all' || q['one'] == '23') ['w', '1 still in drafts: Add at least one photo (1)']]};
      }
      final x = mine.firstWhere((x) => '${x['id']}' == q['id']);
      x['status'] = q['do'] == 'sold' ? 'sold' : 'draft';
      return {'say': [['s', q['do'] == 'sold' ? 'Marked as sold / taken. It no longer shows in search.' : 'Listing moved to drafts.']]};
    }
    return null;
  }
}
