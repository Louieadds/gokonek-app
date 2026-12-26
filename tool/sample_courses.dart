// Made-up courses and enrollees: for the automatic tests. Nobody here is real.
import 'package:gokonek_app/native/api.dart';

class CourseSample {
  final String Function(String) say; // the tests put very long words here
  CourseSample(this.say);

  static const _labels = {'new': 'New', 'confirmed': 'Confirmed', 'declined': 'Declined'};
  static const _opts = {'mode': [['inperson', 'Face-to-face'], ['online', 'Online'], ['hybrid', 'Online and face-to-face']], 'level': [['beginner', 'Beginner'], ['advanced', 'Advanced']]};
  bool short = false;
  Json _app(String s, [String note = '']) => {'status': s, 'label': _labels[s], 'note': say(note), 'ago': 7200};
  Json _course(int id, String title, String fee, [Json more = const {}]) => {'id': id, 'title': say(title), 'by': say('Sample Training Center'), 'image': '', 'fee': fee, 'free': fee == 'Free', 'date': 'Jan 16 - Feb 13, 2027', 'schedule': say('Saturdays, 9am to 4pm'), 'mode': 'Face-to-face', 'place': say('Tagaytay City, Cavite'), 'level': 'Beginner', 'certificate': true, 'sample': false, 'state': '', 'left': 10, 'days': 20, 'ago': 9000, 'mine': false, 'app': null, 'people': 0, 'fresh': 0, 'saved': false, 'url': 'https://gokonek.com/posts/$id', ...more};
  late final List<Json> _all = [
    _course(800, 'Laptop Repair', '₱3,500'),
    _course(801, 'Conversational English', 'Free', {'sample': true, 'left': null, 'days': null, 'date': 'Start anytime', 'mode': 'Online', 'place': ''}),
    _course(802, 'Cupcake Baking', '₱1,200', {'app': _app('confirmed', 'Magdala ng apron.')}),
    _course(803, 'My Class', '₱500', {'mine': true, 'people': 2, 'fresh': 1}),
  ];
  late final List<Json> _people = [
    for (final (i, (n, s)) in const [('Aira Lim', 'new'), ('Paolo Reyes', 'confirmed')].indexed) {'id': i + 1, 'uid': 4 + i, 'profile': 'https://gokonek.com/sample', 'avatar': '', 'verified': i == 0, 'name': say(n), 'place': say('Silang, Cavite'), 'phone': '0900 000 000$i', 'email': 'sample$i@example.com', 'app': _app(s), 'ago': 5000},
  ];

  Json? answer(String a, Map<String, String> q) {
    if (a == 'post') return _write(q);
    if (a != 'courses') return null;
    final x = _all.where((c) => '${c['id']}' == q['id']).firstOrNull;
    switch (q['t']) {
      case 'list':
        final v = q['view'] ?? '';
        final l = [for (final c in _all) if (v == 'enrolled' ? c['app'] != null : v == 'manage' ? c['mine'] == true : true) if (q['tab'] != 'free' || c['free'] == true) c];
        return {'ok': true, 'items': l, 'total': l.length, 'more': false, 'no_place': q['tab'] == 'nearby', 'can_post': true, 'art': '', 'cats': [{'id': 40, 'name': say('Information Technology'), 'count': 1}], 'opts': _opts};
      case 'course':
        if (x == null) return {'ok': false, 'error': 'This course is no longer available.'};
        final mine = x['mine'] == true;
        return {'ok': true, 'course': {...x, 'text': say('Hands-on training.'), 'learn': say('Open a laptop safely'), 'needs': say('Notebook'), 'facts': [['Date', x['date']], ['Schedule', x['schedule']]], 'own': mine, 'can_enroll': !mine && x['app'] == null && x['sample'] != true, 'available': x['state'] == '', 'author': {'name': say('Marites Santos'), 'avatar': '', 'profile': '', 'uid': 2, 'verified': true}, 'message': !mine, 'comments': 3, 'can_delete': mine}};
      case 'enroll': return {'ok': true, 'title': x!['title'], 'by': x['by'], 'fee': x['fee'], 'free': false, 'name': 'Sample Member', 'phone': '', 'email': 'sample@example.com'};
      case 'form': return {'ok': true, 'web': false, 'now': {'mode': 'inperson', 'fees_currency': '15', if (x != null) ...{'title': x['title'], 'category': '40', 'location': 'Silang', 'fees': '500', 'description': 'Isang araw na klase para sa mga baguhan.'}}, 'cover': '', 'opts': _opts, 'cats': const [['40', 'Information Technology'], ['29', 'Cooking & Baking']], 'currencies': const [['15', '₱ (PHP)']], 'today': '2026-12-26', 'cost': x == null ? '₱100.00' : '', 'balance': short ? '₱20.00' : '₱500.00', 'short': short};
      case 'people':
        return {'ok': true, 'title': say('My Class'), 'chat': true, 'more': false, 'total': _people.length, 'steps': [for (final e in _labels.entries) [e.key, e.value, _people.where((p) => (p['app'] as Map)['status'] == e.key).length]], 'items': [for (final p in _people) if (q['step'] == null || (p['app'] as Map)['status'] == q['step']) p]};
    }
    return {'ok': false};
  }

  Json? _write(Map<String, String> q) {
    final p = q['path'] ?? '';
    if (!p.contains('/course.php?do=')) return null;
    final u = Uri.parse(p);
    switch (u.queryParameters['do']) {
      case 'apply': _all.firstWhere((x) => '${x['id']}' == u.queryParameters['post_id'])['app'] = {..._app('new'), 'label': 'Waiting for confirmation'}; return {'message': 'Done'};
      case 'publish': _all.insert(0, _course(860, q['title'] ?? '', '₱${q['fees']}', {'mine': true})); return {'go': 'https://gokonek.com/posts/860'};
      case 'status': _people.firstWhere((x) => '${x['id']}' == q['id'])['app'] = _app(q['status']!, q['note'] ?? ''); return {'ok': true, 'sent': q['status'] != 'new', 'open': ''};
    }
    return {'ok': true};
  }
}
