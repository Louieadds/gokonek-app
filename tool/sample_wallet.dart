// A made-up wallet and made-up files: for the automatic tests and the mobile view. No money moves here.
import 'package:gokonek_app/native/api.dart';

class WalletSample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  WalletSample(this.pic, this.say);

  num balance = 1250.5;
  Map<String, String>? sent; // what Send Money sent last
  late final List<Json> _people = [
    {'id': 41, 'name': say('Aira Sample'), 'user': 'aira.sample', 'pic': pic('f_aira'), 'verified': true},
    {'id': 43, 'name': say('Paolo Sample'), 'user': 'paolo.sample', 'pic': pic('f_paolo'), 'verified': false},
  ];
  Json _f(int id, String type, int bytes, String size, String where, String act, {int post = 0, int n = 1, bool can = true, String note = ''}) => {'id': id, 'type': type, 'bytes': bytes, 'size': size, 'date': 'Dec ${id % 28 + 1}, 2026', 'can': can, 'act': act, 'where': say(where), 'note': say(note), 'post': post, 'n': n, 'pic': type == 'photo' ? pic('laptop') : '', 'link': post > 0 ? 'https://gokonek.com/posts/$post' : ''};
  late final List<Json> files = [
    _f(1, 'video', 88080384, '84 MB', 'Video post', 'post', post: 101, note: 'Deletes the whole post'),
    _f(2, 'photo', 5242880, '5 MB', 'Photo post', 'photo', post: 102, n: 2, note: '1 of 2 photos'),
    _f(3, 'photo', 4194304, '4 MB', 'Photo post', 'photo', post: 102, n: 2, note: '1 of 2 photos'),
    _f(4, 'photo', 3145728, '3 MB', 'Never posted', 'file', note: 'Not used anywhere'),
    _f(5, 'photo', 1048576, '1 MB', 'Profile photo', '', can: false, note: 'In use as your profile photo'),
  ];

  Json? answer(String a, Map<String, String> q) {
    if (a == 'wallet') {
      if (q['t'] == 'total') return {'ok': true, 'amount': num.parse(q['amount']!), 'total': num.parse(q['amount']!) * 1.03};
      if (q['t'] == 'find') return {'ok': true, 'list': [for (final p in _people) if ('${p['name']} ${p['user']}'.toLowerCase().contains(q['q']!.toLowerCase())) p]};
      return {'ok': true, 'balance': balance, 'symbol': '₱', 'send': true, 'max': 0, 'demo': false, 'paypal': true, 'pay': {'methods': ['qrph', 'gcash'], 'min': 50, 'max': 50000, 'fee': 2, 'token': 't', 'test': false}};
    }
    if (a == 'storage') {
      if (q['do'] == 'list') return {'ok': true, 'items': files, 'total': files.length};
      final ids = [for (final x in q['ids']!.split(',')) int.parse(x)], gone = files.where((f) => ids.contains(f['id'])).toList();
      files.removeWhere(gone.contains);
      return {'ok': true, 'done': ids, 'failed': [], 'freed': gone.fold<num>(0, (s, f) => s + (f['bytes'] as num))};
    }
    if (a == 'post') {
      final p = '${q['path']}';
      if (p.contains('do=wallet_transfer')) { sent = {...q}; balance -= num.parse(q['amount']!); return {}; }
      if (p.contains('/gkpay/checkout.php')) return {'ok': true, 'url': 'https://gokonek.com/gkpay/pay.php?ref=SAMPLE'};
      if (p.contains('/payments/paypal.php')) return {'link': 'https://www.paypal.com/sample'};
    }
    return null;
  }

  /// The questions of the sign-up page, as the website has them.
  Json get signUp => {'web': false, 'social': ['google'], 'fields': [
        for (final (n, l, t) in const [('first_name', 'First name', 'text'), ('last_name', 'Last name', 'text'), ('username', 'Username', 'text'), ('email', 'Email', 'email'), ('password', 'Password', 'password')]) {'n': n, 'label': say(l), 'type': t, 'req': true, 'v': ''},
        {'n': 'gender', 'label': 'Gender', 'type': 'pick', 'req': true, 'v': '1', 'opts': [['1', 'Male'], ['2', 'Female'], ['3', 'Other']]},
        {'n': 'privacy_agree', 'label': 'I agree to the Terms and Privacy Policy', 'type': 'yes', 'on': 'on', 'req': true, 'v': false},
      ]};
}
