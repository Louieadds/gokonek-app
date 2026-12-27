import 'package:gokonek_app/native/api.dart';

/// Listings of GoBusiness for the tests, answered the way gkapp/feed.php does with v=2.
class BusinessSample {
  final String Function(String) say;
  BusinessSample(this.say);
  final asked = <Map<String, String>>[];
  static const _l = [('Coffee shop', 650000, 'Cavite', 'Food & Beverage', 'business-for-sale', 'For sale', true), ('Computer repair shop', 420000, 'Laguna', 'Services', 'takeover', 'Takeover', false), ('Milk tea brand', 750000, 'Cavite', 'Food & Beverage', 'franchise', 'Franchise', false), ('Laundry chain', 1500000, 'Batangas', 'Services', 'franchise', 'Franchise', true)];
  Json? answer(String a, Map<String, String> q) {
    if (a != 'module' || q['m'] != 'gobusiness') return null;
    asked.add({...q});
    num n(String k) => num.tryParse(q[k] ?? '') ?? 0;
    final l = [for (final x in _l) if ((q['type'] ?? x.$5) == x.$5 && (q['location'] ?? x.$3) == x.$3 && (q['sector'] ?? x.$4) == x.$4 && x.$2 >= n('price_min') && (n('price_max') == 0 || x.$2 <= n('price_max')) && (q['verified'] != '1' || x.$7) && x.$1.toLowerCase().contains((q['q'] ?? '').toLowerCase())) x];
    if (q['sort'] == 'price-low') l.sort((x, y) => x.$2.compareTo(y.$2));
    return {
      'ok': true, 'more': false, 'total': l.length,
      'items': [for (final x in l) {'title': say(x.$1), 'price': '₱${x.$2}', 'sub': say('${x.$3} · ${x.$4}'), 'image': '', 'badge': x.$6, 'verified': x.$7, 'featured': x.$7, 'sample': true, 'url': 'https://gokonek.com/gobusiness/listing/GB-${x.$2}'}],
      'choices': {'type': [{'v': 'business-for-sale', 'name': 'For sale', 'n': 1}, {'v': 'takeover', 'name': 'Takeover', 'n': 1}, {'v': 'franchise', 'name': 'Franchise', 'n': 2}], 'sector': [{'v': 'Food & Beverage', 'name': 'Food & Beverage'}, {'v': 'Services', 'name': 'Services'}], 'place': ['Batangas', 'Cavite', 'Laguna'], 'price': [500000, 1000000, 2000000], 'sort': [{'v': 'latest', 'name': 'Newest first'}, {'v': 'price-low', 'name': 'Lowest amount'}]},
    };
  }
}
