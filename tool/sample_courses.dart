// Made-up courses and enrollees: for the automatic tests. Nobody here is real.
import 'package:gokonek_app/native/api.dart';

class CourseSample {
  final String Function(String) say; // the tests put very long words here
  CourseSample(this.say);

  static const _labels = {'new': 'New', 'confirmed': 'Confirmed', 'finished': 'Finished', 'declined': 'Declined'};
  static const _opts = {'mode': [['inperson', 'Face-to-face'], ['online', 'Online'], ['hybrid', 'Online and face-to-face']], 'level': [['beginner', 'Beginner'], ['advanced', 'Advanced']]};
  bool short = false;
  late final Json _center = {'id': 1, 'name': say('Sample Training Center'), 'logo': '', 'field': say('Information Technology'), 'place': say('Tagaytay City, Cavite'), 'courses': 3, 'stars': 4.5, 'reviews': 2};
  final List<Json> _alerts = [{'id': 1, 'text': 'baking · Cavite'}];
  Json? _mine;
  Json _review(int id, String name, int stars, String text, {String reply = '', bool mine = false}) => {'id': id, 'name': say(name), 'avatar': '', 'verified': true, 'profile': 'https://gokonek.com/sample', 'stars': stars, 'text': say(text), 'reply': say(reply), 'course': say('Laptop Repair'), 'ago': 9000, 'mine': mine, 'can_reply': !mine, 'can_delete': mine};
  late final List<Json> _reviews = [_review(1, 'Aira Lim', 5, 'Ang linaw magturo.', reply: 'Salamat!'), _review(2, 'Paolo Reyes', 4, 'Maganda.')];
  static const _payLabels = {'due': 'To pay: ₱1,200', 'sent': 'Payment being checked', 'paid': 'Fully paid', 'wait': 'Pay after your slot is confirmed'};
  Json _pay(String k) => {'key': k, 'label': _payLabels[k], 'can': k == 'due'};
  Json _payment(int id, String status) => {'id': id, 'app': 2, 'no': 'CP-0000$id', 'name': say('Paolo Reyes'), 'avatar': '', 'amount': '₱1,200', 'method': 'GCash', 'ref': '1234567890', 'status': status, 'label': const {'sent': 'To check', 'paid': 'Paid', 'returned': 'Returned'}[status], 'note': status == 'returned' ? say('Hindi dumating') : '', 'date': 'Dec 26, 2026', 'balance': status == 'returned' ? '' : 'With balance: ₱500', 'full': false, 'file': status == 'sent' ? 'https://gokonek.com/x' : '', 'record': status == 'paid' ? 'https://gokonek.com/r' : ''};
  late final List<Json> _payments = [_payment(1, 'sent')];
  String _cert = 'ready', _rule = 'paid';
  late final List<Json> _less = [_lesson(1, 'Mga gamit', 'video', {'free': true, 'minutes': 12, 'done': true}), _lesson(2, 'Pagbukas ng laptop', 'text', {'quiz_n': 2}), _lesson(3, 'Checklist', 'file', {'about': 'PDF, 1.2 MB', 'draft': true})];
  Json quiz({bool teacher = false}) => {'n': 2, 'pass': 70, 'need': 2, 'v': 'abc', 'member': !teacher, 'teacher': teacher, 'passed': false, 'left': 5, 'best': teacher ? null : 50, 'tries': 1, 'items': [
    {'no': 1, 'q': say('Ano ang unang gagawin?'), 'a': [say('Patayin ang laptop'), say('Buksan ang takip')], 'ok': teacher ? 0 : null},
    {'no': 2, 'q': say('Ano ang gamit?'), 'a': [say('Martilyo'), say('Screwdriver'), say('Lagare')], 'ok': teacher ? 1 : null},
  ]};
  Json _lesson(int no, String title, String kind, [Json more = const {}]) => {'id': no, 'no': no, 'title': say(title), 'kind': kind, 'minutes': 0, 'about': '', 'free': false, 'draft': false, 'locked': false, 'done': false, ...more};
  late final List<Json> _notices = [{'id': 1, 'text': say('Bukas 10am na tayo. Link: https://meet.example.com/abc.'), 'to': '', 'ago': 60}];
  Json _app(String s, [String note = '']) => {'done': 1, 'notices': s == 'new' ? 0 : 1, 'notice': say('Bukas 10am na tayo.'), 'lessons': say('1 of 3 lessons finished'), 'cert': s == 'finished' ? {'key': 'given', 'label': 'Certificate given', 'code': '7KQ2MXW9PA'} : null, 'id': s == 'confirmed' ? 1 : 3, 'pay': _pay(s == 'confirmed' ? 'due' : s == 'finished' ? 'paid' : 'wait'), 'status': s, 'label': _labels[s], 'note': say(note), 'ago': 7200};
  Json _course(int id, String title, String fee, [Json more = const {}]) => {'id': id, 'title': say(title), 'by': say('Sample Training Center'), 'center_id': 1, 'logo': '', 'stars': id == 800 ? 4.5 : 0, 'reviews': id == 800 ? 2 : 0, 'can_review': false, 'reviewed': false, 'image': '', 'fee': fee, 'free': fee == 'Free', 'date': 'Jan 16 - Feb 13, 2027', 'schedule': say('Saturdays, 9am to 4pm'), 'mode': 'Face-to-face', 'place': say('Tagaytay City, Cavite'), 'level': 'Beginner', 'certificate': true, 'sample': false, 'state': '', 'left': 10, 'days': 20, 'ago': 9000, 'mine': false, 'app': null, 'people': 0, 'fresh': 0, 'saved': false, 'url': 'https://gokonek.com/posts/$id', ...more};
  late final List<Json> _all = [
    _course(800, 'Laptop Repair', '₱3,500'),
    _course(801, 'Conversational English', 'Free', {'sample': true, 'left': null, 'days': null, 'date': 'Start anytime', 'mode': 'Online', 'place': ''}),
    _course(802, 'Cupcake Baking', '₱1,200', {'lessons': 3, 'titles': [{'id': 1, 'title': say('Mga gamit'), 'free': true, 'video': true}, {'id': 2, 'title': say('Resipe'), 'free': false, 'video': false}], 'app': _app('confirmed', 'Magdala ng apron.')}),
    _course(804, 'Basic Accounting', '₱800', {'app': _app('finished'), 'state': 'Enrollment is over', 'can_review': true}),
    _course(803, 'My Class', '₱500', {'mine': true, 'people': 2, 'fresh': 1, 'pays': true, 'pay_new': 1}),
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
        return {'ok': true, 'items': l, 'total': l.length, 'more': false, 'no_place': q['tab'] == 'nearby', 'centers': [_center], 'alerts': _alerts.length, 'can_post': true, 'art': '', 'cats': [{'id': 40, 'name': say('Information Technology'), 'count': 1}], 'opts': _opts};
      case 'course':
        if (x == null) return {'ok': false, 'error': 'This course is no longer available.'};
        final mine = x['mine'] == true;
        return {'ok': true, 'course': {...x, 'text': say('Hands-on training.'), 'learn': say('Open a laptop safely'), 'needs': say('Notebook'), 'facts': [['Date', x['date']], ['Schedule', x['schedule']]], 'own': mine, 'can_enroll': !mine && x['app'] == null && x['sample'] != true, 'available': x['state'] == '', 'author': {'name': say('Marites Santos'), 'avatar': '', 'profile': '', 'uid': 2, 'verified': true}, 'message': !mine, 'comments': 3, 'can_delete': mine}};
      case 'centers': return {'ok': true, 'items': [_center], 'total': 1, 'more': false, 'can_post': true};
      case 'center': return {'ok': true, 'center': {..._center, 'about': say('Nagtuturo ng computer repair.'), 'site': 'https://example.com', 'site_text': say('example.com'), 'mine': true, 'by': say('Marites Santos'), 'by_url': 'https://gokonek.com/sample', 'uid': 2, 'message': true, 'latest': _reviews}};
      case 'center_form': return {'ok': true, 'now': {'name': q['id'] == null ? '' : _center['name']}, 'cats': const [['40', 'Information Technology']]};
      case 'alerts': return {'ok': true, 'items': _alerts, 'cats': const [['29', 'Cooking & Baking']], 'opts': _opts};
      case 'reviews':
        final l = [if (_mine != null) _mine!, ..._reviews];
        return {'ok': true, 'title': x!['title'], 'stars': 4.5, 'total': l.length, 'can': x['can_review'], 'my': _mine == null ? null : {'id': 9, 'stars': _mine!['stars'], 'text': _mine!['text']}, 'items': l, 'more': false};
      case 'enroll': return {'ok': true, 'title': x!['title'], 'by': x['by'], 'fee': x['fee'], 'free': false, 'name': 'Sample Member', 'phone': '', 'email': 'sample@example.com'};
      case 'form' when q['copy'] != null:
        return {...?answer('courses', {'t': 'form', 'id': q['copy']!}), 'cost': '₱100.00', 'copy': 803, 'lessons': 3, 'place': const ['page', 5]};
      case 'form': return {'ok': true, 'web': false, 'now': {'mode': 'inperson', 'fees_currency': '15', if (x != null) ...{'title': x['title'], 'category': '40', 'location': 'Silang', 'fees': '500', 'description': 'Isang araw na klase para sa mga baguhan.'}}, 'cover': '', 'opts': _opts, 'cats': const [['40', 'Information Technology'], ['29', 'Cooking & Baking']], 'centers': [['1', say('Sample Training Center')]], 'currencies': const [['15', '₱ (PHP)']], 'today': '2026-12-26', 'cost': x == null ? '₱100.00' : '', 'balance': short ? '₱20.00' : '₱500.00', 'short': short};
      case 'notices':
        final t = q['id'] == '803';
        return {'ok': true, 'title': x!['title'], 'teacher': t, 'groups': [if (t) ...[['confirmed', say('Confirmed'), 0], ['new', say('Waiting for confirmation'), 2], ['all', say('Everyone, except declined'), 3]]], 'quick': [if (t) ['No class', 'There is no class on ']], 'items': q['id'] == '801' ? const [] : [for (final e in _notices) {...e, if (t) 'to': say('Sent to 2 enrollees (Confirmed)')}]};
      case 'lessons':
        final t = q['id'] == '803', shut = q['id'] == '800', l = [for (final e in _less) if (t || e['draft'] != true) {...e, if (shut) ...{'locked': e['free'] != true, 'done': false}}];
        return {'ok': true, 'title': x!['title'], 'teacher': t, 'member': !t && !shut, 'open': !shut, 'key': shut ? 'enroll' : '', 'why': shut ? say('Enroll in this course to open the lessons.') : '', 'app': 1, 'can_enroll': shut, 'done': l.where((e) => e['done'] == true).length, 'of': l.length, 'rule': t ? _rule : '', 'rules': [['paid', say('After the course fee is fully paid')], ['confirmed', say('As soon as I confirm the enrollee')]], 'items': q['id'] == '801' ? const [] : l, 'people': [if (t) {'name': say('Paolo Reyes'), 'done': 1, 'of': 3, 'percent': 33, 'quiz': say('Quizzes passed: 1 of 2, average 80%'), 'last': 'Dec 26, 2026'}], 'export': 'https://gokonek.com/e='};
      case 'lesson':
        final l = _less.firstWhere((e) => '${e['id']}' == q['id']);
        return {'ok': true, ...l, 'post': 802, 'course': say('Cupcake Baking'), 'teacher': l['id'] == 3, 'member': l['id'] != 3, 'text': say('Basahin muna ito.'), 'video': l['id'] == 1 ? {'state': 'ready', 'src': 'https://gokonek.com/v.m3u8', 'thumb': ''} : l['id'] == 3 ? {'state': 'wait', 'src': '', 'thumb': ''} : null, 'at': 40, 'youtube': l['id'] == 2 ? 'dQw4w9WgXcQ' : '', 'file': l['id'] == 2 ? null : {'name': say('Checklist.pdf'), 'about': 'PDF, 1.2 MB', 'url': 'https://gokonek.com/f'}, 'next': l['id'] == 1 ? 2 : 0, 'quiz': l['id'] == 1 ? null : quiz(teacher: l['id'] == 3)};
      case 'lesson_form': return {'ok': true, 'post': 803, 'can_video': true, 'files': const ['pdf', 'docx', 'pptx', 'xlsx'], 'max': 50, 'quiz': q['id'] == null ? const [] : [{'q': say('Ano ang gamit?'), 'a': [say('Martilyo'), say('Screwdriver')], 'ok': 1}], 'pass': 70, 'passes': const [50, 70, 100], 'ai': {'on': true, 'left': 30}, 'now': q['id'] == null ? null : {'title': 'Mga gamit', 'text': say('Basahin'), 'video': 'videos/a.m3u8', 'youtube': '', 'file': say('Checklist.pdf'), 'free': true, 'draft': false}};
      case 'cert': return {'ok': true, 'on': q['code'] != 'OLD', 'facts': [['Name', say('Paolo Reyes')], ['Course', say('Cupcake Baking')], ['Certificate no.', 'GK-7KQ2M-XW9PA']], 'center': 1, 'image': q['code'] == 'OLD' ? '' : 'https://gokonek.com/x', 'url': 'https://gokonek.com/courses?verify=7KQ2MXW9PA', 'pdf': 'https://gokonek.com/p'};
      case 'cert_form': return {'ok': true, 'title': say('My Class'), 'who': say('Paolo Reyes'), 'name': 'Paolo Reyes', 'key': _cert, 'label': _cert == 'given' ? 'Certificate given' : 'Certificate not given yet', 'code': '7KQ2MXW9PA', 'image': '', 'pdf': 'https://gokonek.com/p', 'balance': _cert == 'given' ? '' : '₱500'};
      case 'pay':
        final t = q['id'] == '2', k = !t ? 'due' : _payments.any((p) => p['status'] == 'sent') ? 'sent' : _payments.any((p) => p['status'] == 'paid') ? 'paid' : 'due';
        return {'ok': true, 'id': 1, 'course': 802, 'teacher': t, 'title': say('Cupcake Baking'), 'with': say('Paolo Reyes'), 'uid': 4, 'chat': true, 'pay': _pay(k), 'fee': '₱1,200', 'paid': k == 'paid' ? '₱1,200' : '₱0', 'left': k == 'paid' ? '₱0' : '₱1,200', 'amount': k == 'paid' ? '0' : '1200', 'sign': '₱', 'send': k == 'due', 'how': say('GCash 0900 000 0000'), 'qr': '', 'no_how': t, 'methods': [['gcash', 'GCash'], ['bank', 'Bank'], if (t) ['cash', 'Cash']], 'items': t ? _payments : const []};
      case 'payments':
        return {'ok': true, 'title': say('My Class'), 'received': '₱10,000', 'waiting': '₱1,200', 'left': '₱1,200', 'total': _payments.length, 'no_how': true, 'steps': [for (final s in const ['sent', 'paid', 'returned']) [s, s == 'sent' ? 'To check' : s == 'paid' ? 'Paid' : 'Returned', _payments.where((p) => p['status'] == s).length]], 'people': [{'id': 2, 'name': say('Paolo Reyes'), 'pay': _pay('sent')}], 'items': [for (final p in _payments) if (q['step'] == null || p['status'] == q['step']) p], 'more': false, 'export': 'https://gokonek.com/e='};
      case 'people':
        return {'ok': true, 'certs': 1, 'title': say('My Class'), 'chat': true, 'more': false, 'total': _people.length, 'steps': [for (final e in _labels.entries) [e.key, e.value, _people.where((p) => (p['app'] as Map)['status'] == e.key).length]], 'items': [for (final p in _people) if (q['step'] == null || (p['app'] as Map)['status'] == q['step']) p]};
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
      case 'review_save': _mine = _review(9, 'Sample Member', int.parse(q['rating']!), q['text'] ?? '', mine: true); return {'template': ''};
      case 'review_delete': _mine = null; return {'template': ''};
      case 'review_reply': _reviews.firstWhere((r) => '${r['id']}' == q['id'])['reply'] = q['text']; return {'template': ''};
      case 'center_save': return {'go': 'https://gokonek.com/courses?center=1'};
      case 'alert_save': if ((q['query'] ?? '') == 'baking') return {'message': 'You already have this alert'}; _alerts.insert(0, {'id': 2, 'text': q['query']}); return {'template': ''};
      case 'alert_delete': _alerts.removeWhere((x) => '${x['id']}' == q['id']); return {'template': ''};
      case 'notice_send': _notices.insert(0, {'id': 2, 'text': q['text'], 'to': '', 'ago': 0}); return {'ok': true, 'n': 2};
      case 'notice_delete': _notices.removeWhere((e) => '${e['id']}' == q['id']); return {'ok': true};
      case 'lesson_mark': final l = _less.firstWhere((e) => '${e['id']}' == q['id']); if (q['done'] != null) l['done'] = q['done'] == '1'; return {'ok': true, 'done': _less.where((e) => e['done'] == true).length, 'of': 2};
      case 'quiz_ai': return {'ok': true, 'left': 29, 'quiz': [{'q': say('Ano ang papatayin muna?'), 'a': [say('Ang ilaw'), say('Ang laptop')], 'ok': 1}]};
      case 'quiz_send':
        final a = q['answers'], ok = a == '[0,1]';
        if (ok) _less.firstWhere((e) => '${e['id']}' == q['id'])['done'] = true;
        return {'ok': true, 'passed': ok, 'score': ok ? 2 : 1, 'total': 2, 'need': 2, 'wrong': ok ? const [] : const [1], 'left': 4, 'right': ok ? const [0, 1] : const [], 'done': 2, 'of': 2};
      case 'lesson_save': _less.add(_lesson(4, q['title']!, 'text')); return {'ok': true, 'id': 4, 'go': 'https://gokonek.com/courses?lessons=803&lesson=4'};
      case 'lesson_delete': _less.removeWhere((e) => '${e['id']}' == q['id']); return {'ok': true};
      case 'lesson_move': _less.insert(0, _less.removeAt(1)); return {'ok': true};
      case 'lessons_rule': _rule = q['rule']!; return {'ok': true, 'message': 'Saved.'};
      case 'cert_give': _cert = 'given'; return {'ok': true, 'template': ''};
      case 'cert_cancel': _cert = 'cancelled'; return {'ok': true, 'template': ''};
      case 'cert_all': return {'ok': true, 'n': 1};
      case 'pay_set': final i = _payments.indexWhere((p) => '${p['id']}' == q['payment']); _payments[i] = _payment(i + 1, q['status']!); return {'ok': true, 'template': ''};
      case 'pay_send': _payments.insert(0, _payment(_payments.length + 1, 'paid')); return {'ok': true, 'template': ''};
      case 'status': _people.firstWhere((x) => '${x['id']}' == q['id'])['app'] = _app(q['status']!, q['note'] ?? ''); return {'ok': true, 'sent': q['status'] != 'new', 'open': ''};
    }
    return {'ok': true};
  }
}
