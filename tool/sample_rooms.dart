// Made-up content for GoMatch, Group Chat and Live Map: for the automatic tests and the mobile view. Nobody here is real.
import 'dart:convert';

import 'package:gokonek_app/native/api.dart';

import 'sample_jobs.dart';

class RoomSample {
  final String Function(String) pic;
  final String Function(String) say; // the tests put very long words here
  RoomSample(this.pic, this.say);

  String _t(int ago, {bool utc = true}) { final d = DateTime.now().toUtc().subtract(Duration(seconds: ago)); return d.toIso8601String().split('.').first.replaceFirst('T', ' '); }
  var _n = 500;

  Json person(int id, String name, int age, String face, String city, String far, String about, [Json more = const {}]) => {'id': id, 'name': say(name), 'age': age, 'verified': id.isEven, 'city': say(city), 'distance': far, 'intention': 'Something serious', 'bio': say(about), 'interests': [{'label': 'Travel', 'shared': true}, {'label': 'Coffee', 'shared': false}, {'label': say('Plants & gardening'), 'shared': false}], 'prompts': [{'q': 'A green flag for me is…', 'a': say('Mabait sa waiter.')}], 'photos': [pic(face), pic('party')], 'active_recently': id.isOdd, ...more};
  late final List<Json> people = [
    person(41, 'Aira', 26, 'f_aira', 'Makati', '~5 km away', 'Mahilig sa road trip, kape at mga lumang pelikula.'),
    person(42, 'Marites', 29, 'f_marites', 'Tagaytay', 'Less than 2 km away', 'May maliit na shop. Naghahanap ng taong masipag at masayahin.'),
    person(43, 'Paolo', 28, 'f_paolo', 'Silang', '~11 km away', 'Weekend na magluluto, weekday na engineer.'),
    person(44, 'Ben', 31, 'f_ben', 'Dasmariñas', '~18 km away', 'Tahimik pero marunong makinig.'),
  ];
  late final List<Json> chats = [{'match_id': 7, 'name': say('Aira'), 'photo': pic('f_aira'), 'last': say('Kape tayo sa Sabado?'), 'last_kind': 'text', 'last_mine': false, 'at': _t(300), 'unread': 1, 'new_match': false}, {'match_id': 8, 'name': say('Ben'), 'photo': pic('f_ben'), 'last': '', 'last_kind': 'text', 'last_mine': false, 'at': _t(9000), 'unread': 0, 'new_match': true}];
  late final List<Json> talk = [{'id': 1, 'mine': false, 'body': say('Hi! Taga-Tagaytay ka rin pala.'), 'at': _t(4000)}, {'id': 2, 'mine': true, 'body': say('Oo, dito na ako lumaki. Ikaw?'), 'at': _t(3000)}, {'id': 3, 'mine': false, 'body': say('Kape tayo sa Sabado?'), 'at': _t(300)}];

  static const _genders = {'1': 'Male', '2': 'Female', '3': 'Other'}, _want = {'serious': 'Something serious', 'casual': 'Something casual', 'friends': 'New friends', 'unsure': 'Still figuring it out'}, _why = {'fake': 'Fake profile', 'scam': 'Suspected scam', 'other': 'Something else'};
  Json get _privacy => {'hide_from_friends': 1, 'incognito': 0, 'hide_age': 0, 'hide_distance': 0, 'show_active': 1, 'msg_first': 0, 'verified_msgs': 0};
  Json get _profile => {'exists': true, 'status': 'setup', 'basics': {'display_name': say('You'), 'birthdate': '1996-05-02', 'birth_locked': true, 'age': 30, 'gender_id': 1, 'intention': 'serious', 'city': say('Tagaytay City'), 'has_location': true, 'verified': 'none'}, 'photos': [{'id': 1, 'url': pic('f_you'), 'thumb': pic('f_you'), 'status': 'approved', 'note': ''}, {'id': 2, 'url': pic('car1'), 'thumb': pic('car1'), 'status': 'pending', 'note': ''}], 'about': {'bio': say('Mahilig sa halaman at computer.'), 'interests': [1, 2], 'prompts': {'1': say('Sunset sa Taal.')}}, 'privacy': _privacy, 'completeness': 70, 'underage_locked': false};
  Json get _safety => {'status': 'active', 'privacy': _privacy, 'hidden_words': '', 'verified': false, 'blocked': [{'id': 9, 'name': say('Blocked member'), 'picture': ''}], 'reports': [{'id': 1, 'reason': 'Fake profile', 'name': 'A GoMatch member', 'done': false, 'at': _t(90000)}], 'verify': {'enabled': true, 'status': 'none', 'pose': {'title': say('Hand on your cheek'), 'text': say('Touch your left cheek with your left hand.')}, 'reason': null, 'blocker': null}, 'appeal': {'on': true, 'can': false, 'last': null}};

  Json matchPage(Map<String, String> q) => {
        'ok': true, 'key': 'k', 'title': 'GoMatch', 'status': 'active', 'has': true, 'min_age': 18, 'badges': {'likes': 3, 'matches': 1, 'chat': 1}, 'premium': true,
        'cfg': switch (q['t']) {
          'chat' => {'max': 1000, 'photos': {'mb': 8}, 'calls': {'video': true}, 'reasons': _why},
          'settings' => {'state': _safety, 'first_move': 'choice', 'verified_chat': true, 'hidden_words_on': true},
          'profile' => {'state': _profile, 'interests': [for (final (i, l) in ['Travel', 'Coffee', 'Music', 'Plants & gardening', 'Technology', 'Food & cooking'].indexed) {'id': i + 1, 'label': l}], 'prompts': [{'id': 1, 'q': say('My perfect date is…')}, {'id': 2, 'q': 'A green flag for me is…'}], 'genders': _genders, 'intentions': _want, 'min_age': 18, 'min_photos': 2, 'max_photos': 6, 'photo_approval': true, 'limits': {'bio': 500, 'prompt': 200, 'prompts': 3, 'interests_min': 3, 'interests_max': 10}},
          _ => {'state': 'ready', 'sample': false, 'cards': [for (final p in people) {...p}], 'remaining': {'likes': 20, 'superlikes': 1, 'rewinds': 1}, 'filters': {'age_min': 21, 'age_max': 45, 'min_allowed': 18, 'genders': [2], 'intentions': ['serious'], 'verified_only': false, 'city': '', 'max_km': 25, 'active_days': 0, 'interests': []}, 'filter_rules': {'distance': true, 'interests': true, 'active': true, 'has_location': true, 'distances': [0, 5, 10, 25, 50], 'active_days': [0, 1, 7], 'max_interests': 10}, 'interest_list': [{'id': 1, 'label': 'Travel'}, {'id': 2, 'label': 'Coffee'}], 'genders': _genders, 'intentions': _want, 'reasons': _why, 'superlike_message': true},
        },
      };

  Json match(Map<String, String> q) {
    switch (q['do']) {
      case 'cards': return {'ok': true, 'cards': [], 'remaining': {'superlikes': 1}};
      case 'like' || 'superlike' || 'pass': return {'ok': true, 'matched': q['do'] == 'like' && q['target'] == '41', 'match': {'id': 7, 'name': say('Aira'), 'photo': pic('f_aira')}, 'remaining': {'likes': 19, 'superlikes': 1}};
      case 'likes_received': return {'ok': true, 'total': 3, 'visible': true, 'more': false, 'items': [{...people[1], 'like_type': 'superlike'}, {...people[2], 'like_type': 'like'}]};
      case 'likes_sent': return {'ok': true, 'total': 1, 'more': false, 'items': [people[3]]};
      case 'matches_list': return {'ok': true, 'total': 2, 'new': 1, 'more': false, 'items': [{...people[0], 'match_id': 7, 'is_new': true}, {...people[3], 'match_id': 8, 'is_new': false}]};
      case 'chat_threads': return {'ok': true, 'items': chats};
      case 'chat_messages': final a = int.tryParse(q['after'] ?? '') ?? 0; return {'ok': true, 'items': [for (final m in talk) if ((m['id'] as int) > a) {...m}], 'more': false, 'seen_upto': 2, 'gate': {'can': true, 'code': 'ok', 'text': ''}, if (q['peer'] != null) 'peer': {'name': say('Aira'), 'photo': pic('f_aira'), 'card': people[0], 'matched_at': _t(90000), 'paused': false}};
      case 'chat_send': final m = <String, dynamic>{'id': _n++, 'mine': true, 'body': q['body'], 'at': _t(0)}; talk.add(m); return {'ok': true, 'message': {...m, 'gate': {'can': true}}};
      case 'chat_photo': final m = <String, dynamic>{'id': _n++, 'mine': true, 'body': '', 'img': pic('party'), 'at': _t(0)}; talk.add(m); return {'ok': true, 'message': {...m}};
      case 'privacy_set': return {'ok': true, 'privacy': {..._privacy, '${q['key']}': q['on'] == '1' ? 1 : 0}, 'message': 'Saved.'};
      case 'verify_start' || 'verify_submit': return {'ok': true, 'verify': {'enabled': true, 'status': 'pending'}};
    }
    return {'ok': true, 'message': 'Saved.'};
  }

  Json rooms() => {'ok': true, 'uid': 1, 'key': 'k', 'now': _t(0), 'can': {'group': true, 'channel': true, 'topics': true, 'folders': true, 'private': true}, 'max': 4000, 'reactions': ['like', 'love', 'haha', 'yay', 'wow', 'sad', 'angry'], 'every': 3000};
  Json _room(int id, String type, String title, String photo, String last, int ago, int unread, String role, [Json more = const {}]) => {'chat_id': id, 'type': type, 'title': say(title), 'description': say('Dito tayo mag-usap tungkol sa mga lakad at balita.'), 'photo': photo.isEmpty ? '' : pic(photo), 'preview': say(last), 'unread': unread, 'is_pinned': id == 61, 'is_archived': false, 'last_message_at': _t(ago), 'member_count': 24, 'my_role': role, 'my_notifications': 'all', 'can_voice': true, 'can_video': true, 'typing': id == 62 ? [{'name': 'Jun'}] : [], 'rooms': {'voice': [], 'video': []}, 'can_manage_topics': role == 'owner', 'can_manage_roles': role == 'owner', 'can_manage_settings': role == 'owner', ...more};
  late final List<Json> list = [_room(61, 'group', 'Tagaytay Riders', 'car1', 'Paolo: Sino ang sasama bukas?', 200, 3, 'owner'), _room(62, 'group', 'OJT Batch 2027', '', 'Salamat po!', 1500, 0, 'member'), _room(63, 'channel', 'GoKonek Balita', 'party', 'May bagong features ang app', 8000, 1, 'subscriber', {'member_count': 1240})];
  Json _msg(int id, int by, String name, String face, String text, int ago, [Json more = const {}]) => {'message_id': id, 'chat_id': 61, 'topic_id': null, 'user_id': by, 'message': say(text), 'media_type': '', 'media_src': '', 'is_edited': false, 'is_forward': false, 'created_at': _t(ago), 'user': {'user_id': by, 'name': say(name), 'picture': pic(face), 'verified': by.isEven}, 'reply': null, 'reactions': {}, 'i_reaction': '', ...more};
  late final Map<int, List<Json>> msgs = {
    61: [
      _msg(1, 2, 'Marites Santos', 'f_marites', 'Good morning! Tuloy ba ang ride bukas?', 9000, {'reactions': {'like': 4, 'love': 1}, 'i_reaction': 'like'}),
      _msg(2, 1, 'You', 'f_you', 'Tuloy! 6 AM sa Olivarez.', 8000, {'reply': {'message_id': 1, 'name': say('Marites Santos'), 'message': say('Good morning! Tuloy ba ang ride bukas?')}}),
      _msg(3, 5, 'Paolo Reyes', 'f_paolo', '', 7000, {'media_type': 'photo', 'media_src': pic('car1')}),
      _msg(4, 5, 'Paolo Reyes', 'f_paolo', '', 6900, {'media_type': 'voice', 'media_src': 'x'}),
      _msg(5, 5, 'Paolo Reyes', 'f_paolo', 'Sino ang sasama bukas?', 200),
    ],
    62: [_msg(11, 3, 'Jun Dela Cruz', 'f_jun', 'Salamat po!', 1500)],
    63: [_msg(21, 4, 'GoKonek', 'party', 'May bagong features ang app: GoMatch, Group Chat at Live Map.', 8000, {'media_type': 'photo', 'media_src': pic('party'), 'reactions': {'love': 32, 'yay': 11}})],
  };
  Json _info(int id) => {'error': false, 'chat': {...list.firstWhere((x) => x['chat_id'] == id, orElse: () => list.first)}, 'topics': id == 61 ? [{'topic_id': 1, 'title': say('Ruta'), 'message_count': 12}, {'topic_id': 2, 'title': say('Piyesa'), 'message_count': 4}] : [], 'members': [{'user_id': 1, 'name': say('You'), 'picture': pic('f_you'), 'verified': false, 'role': id == 61 ? 'owner' : 'member'}, {'user_id': 2, 'name': say('Marites Santos'), 'picture': pic('f_marites'), 'verified': true, 'role': 'admin'}, {'user_id': 5, 'name': say('Paolo Reyes'), 'picture': pic('f_paolo'), 'verified': false, 'role': 'member'}], 'stats': {'messages': 318}};

  Json room(Map<String, String> q) {
    final id = int.tryParse(q['chat_id'] ?? '') ?? 61, l = msgs.putIfAbsent(id, () => []);
    switch (q['do']) {
      case 'list_chats': return {'error': false, 'chats': q['archived'] != null ? [] : [for (final x in list) {...x}], 'folders': []};
      case 'get_chat' || 'update_chat_settings':
        for (final x in list) { if (x['chat_id'] == id) { if (q['title'] != null) x['title'] = q['title']; if (q['description'] != null) x['description'] = q['description']; } }
        return _info(id);
      case 'list_messages': return {'error': false, 'messages': q['before_id'] != null ? [] : [for (final m in l) {...m}]};
      case 'poll': return {'error': false, 'messages': [for (final m in l) if ((m['message_id'] as int) > (int.tryParse(q['after_id'] ?? '') ?? 0)) {...m}], 'typing': []};
      case 'send_message': final m = _msg(_n++, 1, 'You', 'f_you', '', 0, {'message': q['message'], 'media_type': q['media_type'] ?? '', 'media_src': q['media_type'] == 'photo' ? pic('party') : 'x'}); l.add(m); return {'error': false, 'message_row': {...m}};
      case 'edit_message' || 'react_message' || 'forward_message':
        for (final a in msgs.values) { for (final m in a) { if ('${m['message_id']}' == q['message_id']) { if (q['do'] == 'edit_message') { m['message'] = q['message']; m['is_edited'] = true; } if (q['do'] == 'react_message') { final off = m['i_reaction'] == q['reaction']; m['i_reaction'] = off ? '' : q['reaction']; m['reactions'] = off ? <String, dynamic>{} : <String, dynamic>{'${q['reaction']}': 1}; } return {'error': false, 'message_row': {...m}}; } } }
        return {'error': false};
      case 'delete_message': for (final a in msgs.values) { a.removeWhere((m) => '${m['message_id']}' == q['message_id']); } return {'error': false};
      case 'create_group' || 'create_channel': final r = _room(_n++, q['do'] == 'create_group' ? 'group' : 'channel', '${q['title']}', '', '', 0, 0, 'owner', {'title': q['title'], 'preview': '', 'member_count': 1}); list.insert(0, r); return {'error': false, 'chat': {...r}};
      case 'create_topic': return {'error': false, 'topic': {'topic_id': _n++, 'title': q['title'], 'message_count': 0}};
      case 'set_chat_notifications': return {'error': false, 'notifications': q['notifications']};
      case 'set_member_role': return {'error': false, 'members': _info(id)['members']};
    }
    return {'error': false};
  }

  var _on = true;
  var _see = 'followers';
  Json mapPage() => {'ok': true, 'uid': 1, 'key': 'k', 'on': _on, 'see': _see, 'lat': 14.115, 'lng': 120.962, 'browse': true, 'sees': {'public': 'Everyone', 'followers': 'My Followers', 'following': 'People I Follow', 'mutual': 'Mutual Followers'}, 'filters': {'all': 'Everyone', 'following': 'People I Follow', 'followers': 'Followers'}, 'tiles': '', 'every': 30, 'directions': true, 'now': _t(0)};
  Json _pin(int id, String name, String face, double a, double b) => {'user_id': id, 'user_name': 'u$id', 'name': say(name), 'picture': pic(face), 'verified': id.isEven, 'latitude': a, 'longitude': b, 'updated_at': _t(id * 90), 'is_self': id == 1, 'i_follow': id == 2, 'can_chat': id != 1, 'directions_url': 'https://www.google.com/maps/dir/?api=1&destination=$a,$b'};
  Json map(Map<String, String> q) {
    switch (q['do']) {
      case 'get_locations': return {'error': false, 'can_browse': true, 'data': [if (_on) _pin(1, 'You', 'f_you', 14.115, 120.962), _pin(2, 'Marites Santos', 'f_marites', 14.128, 120.955), if (q['filter'] == 'all') _pin(4, 'Aira Lim', 'f_aira', 14.102, 120.981), if (q['filter'] == 'all') _pin(5, 'Paolo Reyes', 'f_paolo', 14.139, 120.985)]};
      case 'save_preferences': _on = q['sharing_enabled'] == '1'; _see = q['visibility'] ?? _see; return {'error': false, 'data': {'sharing_enabled': _on, 'visibility': _see, 'can_browse': true}};
    }
    return {'error': false};
  }

  String _d(int days) => DateTime.now().add(Duration(days: days)).toIso8601String().split('T').first;
  late Json _res = {'ok': true, 'saved': true, 'version': 1, 'photo': pic('f_you'), 'public': {'on': 1, 'search': 0, 'blocked': 0, 'url': 'https://gokonek.com/portfolio/you'}, 'works': [{'id': 1, 'title': say('Computer shop system'), 'category': say('Website'), 'year': '2026', 'client': say('Sample client'), 'link': '', 'details': say('POS at inventory.'), 'photos': [{'id': 1, 'url': pic('laptopfix'), 'thumb': pic('laptopfix')}, {'id': 2, 'url': pic('laptop'), 'thumb': pic('laptop')}]}],
    'data': {'name': say('Sample Member'), 'headline': say('Computer technician'), 'phone': '0900 000 0000', 'email': 'sample@example.com', 'address': say('Tagaytay City'), 'website': '', 'summary': say('Nag-aayos ng laptop at printer.'), 'skills': ['Laptop repair', say('Printer repair'), 'Networking'], 'languages': ['Filipino', 'English'], 'jobs': [{'role': say('Technician'), 'company': say('Sample Computer Shop'), 'place': '', 'from': '2022-05', 'to': '', 'now': true, 'details': 'Repair'}], 'education': [{'course': say('BS Information Technology'), 'school': say('Sample College'), 'from': '2018', 'to': '2022', 'now': false, 'details': ''}], 'certs': [{'name': say('Computer Systems Servicing NC II'), 'by': 'TESDA', 'year': '2021'}], 'refs': [], 'look': {'style': 'modern', 'color': 'blue'}, 'show': {'phone': false, 'email': false, 'history': true}}};
  final List<Json> _spent = [];
  Json? plan(Map<String, String> q) {
    switch (q['do']) {
      case 'cal_feed': return {'ok': true, 'today': _d(0), 'items': [
        {'type': 'holiday', 'day': '${DateTime.now().year}-12-25', 'title': 'Christmas Day'}, {'type': 'event', 'day': _d(0), 'time': '14:00', 'title': say('Meeting sa shop'), 'place': say('Olivarez Plaza'), 'event': {'id': 1, 'title': say('Meeting sa shop'), 'place': '', 'details': '', 'start': '${_d(0)}T14:00', 'end': '${_d(0)}T15:00', 'all_day': 0, 'repeat': 'weekly', 'until': null, 'color': 'blue', 'remind': '60'}},
        {'type': 'task', 'day': _d(0), 'title': say('Mag-order ng parts'), 'done': 1}, {'type': 'bill', 'day': _d(3), 'title': say('Internet'), 'amount': 1699.0}, {'type': 'birthday', 'day': _d(5), 'title': say("Aira Lim's birthday"), 'url': 'https://gokonek.com/aira.lim'}, {'type': 'reminder', 'day': _d(1), 'time': '09:00', 'title': say('Tawagan ang supplier')}]};
      case 'cal_save' || 'cal_delete': return {'ok': true};
      case 'bud_entry': _spent.insert(0, {'id': _n++, 'kind': q['kind'], 'amount': double.tryParse(q['amount'] ?? '') ?? 0, 'category': q['category'], 'note': q['note'], 'day': _d(0), 'files': []}); return {'ok': true, 'id': 1};
      case 'bud_month':
        final all = [..._spent, {'id': 1, 'kind': 'expense', 'amount': 350.5, 'category': say('Food'), 'note': say('Tanghalian'), 'day': _d(0), 'files': [{'id': 1, 'name': say('resibo.jpg'), 'url': '/x'}]}, {'id': 2, 'kind': 'expense', 'amount': 1200, 'category': say('Transport'), 'note': '', 'day': _d(-1), 'files': []}, {'id': 3, 'kind': 'income', 'amount': 25000, 'category': say('Salary'), 'note': '', 'day': _d(-2), 'files': []}];
        num sum(String k) => all.where((x) => x['kind'] == k).fold<num>(0, (a, x) => a + (x['amount'] as num));
        return {'ok': true, 'month': q['month'], 'today': _d(0), 'total': {'income': sum('income'), 'expense': sum('expense')}, 'trend': [for (var i = 0; i < 6; i++) ['2026-${'${i + 7}'.padLeft(2, '0')}', 20000 + i * 1500, 14000 + i * 900]], 'categories': [{'name': say('Transport'), 'sum': 1200.0}, {'name': say('Food'), 'sum': 350.5}], 'limits': [{'name': say('Food'), 'amount': 300.0}], 'entries': all,
          'bills': [{'id': 1, 'name': say('Internet'), 'amount': 1699.0, 'category': 'Bills', 'due': _d(3), 'repeat': 'monthly', 'remind': '3', 'active': 1}, {'id': 2, 'name': say('Kuryente'), 'amount': 2350.75, 'category': 'Bills', 'due': _d(-2), 'repeat': 'monthly', 'remind': 'none', 'active': 1}], 'goals': [{'id': 1, 'name': say('Bagong laptop'), 'target': 40000.0, 'saved': 12500.0, 'by': _d(120)}], 'debts': [{'id': 1, 'person': say('Paolo'), 'direction': 'owed', 'amount': 1500.0, 'paid': 500.0, 'due': _d(9), 'note': ''}, {'id': 2, 'person': say('Ben'), 'direction': 'owe', 'amount': 800.0, 'paid': 800.0, 'due': null, 'note': ''}], 'used': [say('Food')]};
      case 'res_get': return _res;
      case 'res_save': return _res = {..._res, 'version': (_res['version'] as int) + 1, 'data': jsonDecode(q['data']!)};
      case 'res_public': return _res = {..._res, 'public': {...(_res['public'] as Map), 'on': q['on'] == '1' ? 1 : 0, 'search': q['search'] == '1' ? 1 : 0}};
    }
    return '${q['do']}'.startsWith(RegExp('bud_|res_')) ? {'ok': true} : null;
  }

  late final _jobs = JobSample(pic, say);
  Json? answer(String a, Map<String, String> q) => _jobs.answer(a, q) ?? switch (a) { 'gomatch' => matchPage(q), 'match' => match(q), 'rooms' => rooms(), 'room' => room(q), 'livemap' => mapPage(), 'map' => map(q), 'notes' => plan(q), _ => null };
}
