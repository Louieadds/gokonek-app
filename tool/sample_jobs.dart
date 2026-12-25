// Made-up jobs, companies and applicants: for the automatic tests and the mobile view. Nobody here is real.
import 'package:gokonek_app/native/api.dart';

class JobSample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  JobSample(this.pic, this.say);

  static const _labels = {'new': 'New', 'shortlisted': 'Shortlisted', 'interview': 'Interview', 'hired': 'Hired', 'rejected': 'Not selected'};
  static const _type = [['full_time', 'Full Time'], ['part_time', 'Part Time'], ['contract', 'Contract'], ['internship', 'Internship']], _setup = [['onsite', 'On-site'], ['remote', 'Work from home'], ['hybrid', 'Hybrid']], _exp = [['none', 'No experience needed'], ['1_2', '1 to 2 years'], ['3_5', '3 to 5 years']];
  static const _cats = [['42', 'Information Technology'], ['77', 'Information Technology › IT Support & Helpdesk'], ['47', 'Hospitality & Food Services'], ['48', 'Retail & Merchandising'], ['51', 'Agriculture & Forestry']];
  var _next = 760;

  Json _app(String s, {String at = '', String place = '', String note = ''}) => {'status': s, 'label': _labels[s], 'note': say(note), 'when': at.isEmpty ? '' : 'Mon, Dec 28, 2026, 2:00 PM', 'at': at, 'place': at.isEmpty ? '' : say(place), 'link': place.startsWith('http'), 'ago': 7200};
  Json _job(int id, String title, int co, String pay, String per, String place, String type, String setup, String exp, [Json more = const {}]) => {'id': id, 'title': say(title), 'company': say(co == 1 ? 'Sample Computer Store' : 'Sample Coffee Shop'), 'company_id': co, 'image': pic(co == 1 ? 'laptopfix' : 'food'), 'pay': pay, 'per': per, 'place': say(place), 'type': type, 'setup': setup, 'exp': exp, 'urgent': false, 'sample': false, 'state': '', 'days': null, 'ago': 9000 * (id - 699), 'mine': false, 'app': null, 'people': 0, 'fresh': 0, 'saved': false, 'url': 'https://gokonek.com/posts/$id', ...more};
  late final List<Json> _jobs = [
    _job(700, 'Computer Technician', 1, '₱18,000 - ₱25,000', 'Month', 'Tagaytay City, Cavite', 'Full Time', 'On-site', '1 to 2 years', {'urgent': true, 'days': 9}),
    _job(701, 'Barista', 2, '₱80 - ₱95', 'Hour', 'Tagaytay City, Cavite', 'Part Time', 'On-site', 'No experience needed', {'sample': true}),
    _job(702, 'Online Shop Assistant', 1, '', 'Month', 'Anywhere', 'Full Time', 'Work from home', '', {'app': _app('interview', at: '2026-12-28T14:00', place: 'https://meet.example.com/abc', note: 'Dalhin ang resume at valid ID.')}),
    _job(703, 'Store Cashier', 1, '₱600', 'Day', 'Silang, Cavite', 'Full Time', 'On-site', 'No experience needed', {'mine': true, 'people': 3, 'fresh': 1}),
  ];
  late final List<Json> _companies = [
    {'id': 1, 'name': say('Sample Computer Store'), 'logo': pic('laptopfix'), 'industry': say('Information Technology'), 'place': say('Tagaytay City, Cavite'), 'jobs': 3, 'sample': false},
    {'id': 2, 'name': say('Sample Coffee Shop'), 'logo': pic('food'), 'industry': say('Hospitality & Food Services'), 'place': say('Tagaytay City, Cavite'), 'jobs': 1, 'sample': true},
  ];
  late final List<Json> _people = [
    for (final (i, (n, f, s)) in const [('Aira Lim', 'f_aira', 'new'), ('Paolo Reyes', 'f_paolo', 'shortlisted'), ('Ben Garcia', 'f_ben', 'interview')].indexed)
      {'id': i + 1, 'uid': 4 + i, 'profile': 'https://gokonek.com/sample', 'avatar': pic(f), 'verified': i == 0, 'name': say(n), 'place': say('Silang, Cavite'), 'phone': '0900 000 000$i', 'email': 'sample$i@example.com', 'work': say('Cashier, Sample Grocery'), 'years': '2023 to 2025', 'did': say('Kaha, bilang ng stock at resibo.'), 'answers': [[say('Kailan ka pwedeng magsimula?'), say('Sa Lunes po.')]], 'cv': i == 1 ? '' : 'https://gokonek.com/sample.pdf', 'app': _app(s, at: s == 'interview' ? '2026-12-28T14:00' : '', place: 'Sample Computer Store, Tagaytay', note: ''), 'ago': 5000 * (i + 1)},
  ];
  final List<Json> _alerts = [{'id': 1, 'text': 'cashier · Cavite'}];
  Json _opts() => {'type': _type, 'setup': _setup, 'experience': _exp, 'education': const [['high_school', 'High school'], ['college', 'College graduate']], 'per': const [['per_hour', 'Per Hour'], ['per_day', 'Per Day'], ['per_month', 'Per Month']], 'benefits': const [['gov', 'SSS, PhilHealth, Pag-IBIG'], ['13th', '13th month pay'], ['meals', 'Free meals']]};

  Json? answer(String a, Map<String, String> q) {
    if (a == 'post') return _write(q);
    final x = a == 'comments' ? _jobs.where((j) => '${j['id']}' == q['id']).firstOrNull : null;
    if (x != null) return {'ok': true, 'more': false, 'comments': <Json>[], 'post': {'id': x['id'], 'type': 'job', 'url': x['url'], 'name': say('Marites Santos'), 'avatar': pic('f_marites'), 'profile': '', 'uid': 2, 'verified': true, 'ago': x['ago'], 'privacy': 'public', 'locked': false, 'text': say('Mag-aayos ng laptop, desktop at printer.'), 'photos': <String>[], 'video': null, 'card': {'title': x['title'], 'sub': 'Job', 'image': '', 'url': x['url']}, 'group': '', 'origin': null, 'likes': 3, 'top': ['like'], 'mine': '', 'comments': 0, 'shares': 0, 'comments_off': false, 'saved': false, 'own': false}};
    if (a != 'jobs') return null;
    final id = int.tryParse(q['id'] ?? '') ?? 0;
    switch (q['t']) {
      case 'list':
        final v = q['view'] ?? '', s = (q['query'] ?? '').toLowerCase(), setups = {for (final x in _setup) x[0]: x[1]}, types = {for (final x in _type) x[0]: x[1]};
        final l = [for (final x in _jobs) if (v == 'applied' ? x['app'] != null : v == 'manage' ? x['mine'] == true : x['state'] == '') if (s.isEmpty || '${x['title']}${x['company']}${x['place']}'.toLowerCase().contains(s)) if (q['company'] == null || '${x['company_id']}' == q['company']) if (q['tab'] != 'urgent' || x['urgent'] == true) if (q['tab'] != 'remote' || x['setup'] == 'Work from home') if (q['tab'] != 'noexp' || '${x['exp']}'.startsWith('No')) if (q['tab'] != 'part' || x['type'] == 'Part Time') if (q['type'] == null || x['type'] == types[q['type']]) if (q['setup'] == null || x['setup'] == setups[q['setup']]) if (q['place'] == null || '${x['place']}'.toLowerCase().contains(q['place']!.toLowerCase())) x];
        return {'ok': true, 'items': l, 'total': l.length, 'more': false, 'no_place': false, 'can_post': true, 'companies': _companies.take(1).toList(), 'cats': const [{'id': 42, 'name': 'Information Technology', 'count': 3}, {'id': 47, 'name': 'Hospitality & Food Services', 'count': 1}], 'opts': _opts(), 'alerts': _alerts.length, 'art': ''};
      case 'job':
        final x = _jobs.where((j) => j['id'] == id).firstOrNull;
        if (x == null) return {'ok': false, 'error': 'This job is no longer available.'};
        final mine = x['mine'] == true;
        return {'ok': true, 'job': {...x, 'cover': '', 'text': say('Mag-aayos ng laptop, desktop at printer.\n\nWorking days and hours:\nLunes hanggang Sabado, 9 AM to 6 PM.'), 'needs': say('Marunong sa basic hardware at software\nMay resume at NBI clearance'), 'benefits': ['SSS, PhilHealth, Pag-IBIG', '13th month pay', say('Free meals')], 'facts': [['Location', x['place']], ['Job type', x['type']], ['Work setup', x['setup']], ['Openings', '2'], ['Last day to apply', 'Jan 3, 2027']], 'own': mine, 'can_apply': !mine && x['app'] == null && x['sample'] != true, 'open': x['state'] == '', 'available': x['state'] == '', 'author': {'name': say(mine ? 'You' : 'Marites Santos'), 'avatar': pic(mine ? 'f_you' : 'f_marites'), 'profile': '', 'uid': mine ? 1 : 2, 'verified': true}, 'message': !mine, 'comments': 4, 'can_delete': mine}};
      case 'apply': return {'ok': true, 'title': say('Computer Technician'), 'company': say('Sample Computer Store'), 'name': 'Sample Member', 'phone': '', 'email': 'sample@example.com', 'questions': [{'n': 1, 'title': say('Kailan ka pwedeng magsimula?'), 'kind': 'free_text', 'opts': []}, {'n': 2, 'title': say('May sarili ka bang tools?'), 'kind': 'yes_no_question', 'opts': []}], 'files': ['pdf', 'docx', 'txt'], 'max': 5120};
      case 'form':
        final x = _jobs.where((j) => j['id'] == id).firstOrNull;
        return {'ok': true, 'web': false, 'now': {'type': 'full_time', 'work_setup': 'onsite', 'pay_salary_per': 'per_month', 'company_id': '1', 'salary_minimum_currency': '15', if (x != null) ...{'title': x['title'], 'category': '48', 'location': x['place'], 'salary_minimum': '600', 'description': 'Kaha at pag-aayos ng tindahan, Lunes hanggang Sabado.', 'question_1_title': say('Kailan ka pwedeng magsimula?'), 'question_1_type': 'multiple_choice', 'question_1_choices': 'Ngayon\nSa isang linggo'}}, 'benefits': ['gov'], 'cover': '', 'opts': _opts(), 'cats': _cats, 'companies': [['1', say('Sample Computer Store')]], 'currencies': const [['15', '₱ (PHP)'], ['1', r'$ (USD)']], 'today': '2026-12-25', 'cost': ''};
      case 'people':
        final n = {for (final k in _labels.keys) k: _people.where((p) => (p['app'] as Map)['status'] == k).length};
        return {'ok': true, 'title': say('Store Cashier'), 'chat': true, 'more': false, 'total': _people.length, 'steps': [for (final e in _labels.entries) [e.key, e.value, n[e.key]]], 'items': [for (final p in _people) if (q['step'] == null || (p['app'] as Map)['status'] == q['step']) p]};
      case 'companies': return {'ok': true, 'items': _companies, 'total': _companies.length, 'more': false, 'can_post': true};
      case 'company': return {'ok': true, 'company': {..._companies.firstWhere((c) => c['id'] == id, orElse: () => _companies.first), 'about': say('Nag-aayos at nagbebenta ng laptop, desktop at printer.\n\nBukas 9 AM to 6 PM.'), 'size': '1 to 10 people', 'site': 'https://example.com', 'site_text': say('example.com'), 'mine': id == 1, 'by': say('Marites Santos'), 'by_url': 'https://gokonek.com/sample', 'by_ok': true, 'uid': 2, 'message': id == 1, 'url': ''}};
      case 'company_form': return {'ok': true, 'now': {'name': id > 0 ? _companies.first['name'] : '', 'category_id': id > 0 ? '42' : ''}, 'logo': '', 'cats': _cats, 'sizes': const [['1_10', '1 to 10 people'], ['11_50', '11 to 50 people']]};
      case 'alerts': return {'ok': true, 'items': _alerts, 'cats': _cats, 'opts': _opts(), 'more': false};
    }
    return {'ok': false};
  }

  Json? _write(Map<String, String> q) {
    final p = q['path'] ?? '', id = int.tryParse(q['id'] ?? '') ?? 0, job = _jobs.where((x) => x['id'] == id).firstOrNull;
    if (p.endsWith('/reaction.php') && job != null) {
      switch (q['do']) {
        case 'closed_post': job['state'] = 'Closed';
        case 'unclosed_post': job['state'] = '';
        case 'save_post': job['saved'] = true;
        case 'unsave_post': job['saved'] = false;
        case 'delete_post': _jobs.remove(job);
      }
      return {'ok': true};
    }
    if (!p.contains('/job.php?do=')) return null;
    final u = Uri.parse(p), act = u.queryParameters['do'];
    switch (act) {
      case 'apply': _jobs.firstWhere((x) => '${x['id']}' == u.queryParameters['post_id'])['app'] = {..._app('new'), 'label': 'Applied', 'ago': 1}; return {'message': 'Done'};
      case 'publish':
        final n = _next++, hide = q['salary_hidden'] == '1';
        _jobs.insert(0, _job(n, q['title'] ?? '', 1, hide ? '' : '₱${q['salary_minimum']}', 'Month', q['location'] ?? '', 'Full Time', 'On-site', '', {'mine': true, 'ago': 1, 'urgent': q['urgent'] == '1'}));
        return {'go': 'https://gokonek.com/posts/$n'};
      case 'status':
        if (q['status'] == 'interview' && (q['at'] ?? '').isEmpty) return {'ok': false, 'message': 'Choose the date and time of the interview'};
        _people.firstWhere((x) => x['id'] == id)['app'] = _app(q['status']!, at: q['at'] ?? '', place: q['place'] ?? '', note: q['note'] ?? '');
        return {'ok': true, 'sent': q['status'] != 'new', 'open': q['status'] == 'hired' ? 'closed' : ''};
      case 'company_save': return {'go': 'https://gokonek.com/jobs?company=1'};
      case 'alert_save':
        if (_alerts.length >= 5) return {'message': 'You can have up to 5 alerts. Remove one first.'};
        _alerts.insert(0, {'id': _next++, 'text': (q['query'] ?? '').isEmpty ? 'All new jobs' : q['query']});
        return {'template': ''};
      case 'alert_delete': _alerts.removeWhere((x) => x['id'] == id); return {'template': ''};
    }
    return {'ok': true};
  }
}
