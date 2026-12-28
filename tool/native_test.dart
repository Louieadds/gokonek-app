import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'package:gokonek_app/native/mystore.dart';
import 'package:gokonek_app/native/game.dart';
import 'package:gokonek_app/native/files.dart';
import 'package:gokonek_app/config.dart';
import 'package:gokonek_app/store_rules.dart';
import 'package:gokonek_app/updater.dart';
import 'package:gokonek_app/native/account.dart';
import 'package:gokonek_app/native/ads.dart';
import 'package:gokonek_app/native/ai_image.dart';
import 'package:gokonek_app/native/menu.dart';
import 'package:gokonek_app/native/groupadmin.dart';
import 'package:gokonek_app/native/live.dart';
import 'package:gokonek_app/native/rtc.dart';
import 'package:gokonek_app/native/talk.dart';
import 'package:gokonek_app/native/tickets.dart';
import 'package:gokonek_app/native/ahead.dart';
import 'package:gokonek_app/native/api.dart';
import 'package:gokonek_app/native/ai.dart';
import 'package:gokonek_app/native/browse.dart';
import 'package:gokonek_app/native/business.dart';
import 'package:gokonek_app/native/chat.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gokonek_app/native/courses.dart';
import 'package:gokonek_app/native/events.dart';
import 'package:gokonek_app/native/jobs.dart';
import 'package:gokonek_app/native/notes.dart';
import 'package:gokonek_app/native/people.dart';
import 'package:gokonek_app/native/compose.dart';
import 'package:gokonek_app/native/day.dart';
import 'package:gokonek_app/native/explore.dart';
import 'package:gokonek_app/native/extras.dart';
import 'package:gokonek_app/native/form.dart';
import 'package:gokonek_app/native/funding.dart';
import 'package:gokonek_app/native/pagecare.dart';
import 'package:gokonek_app/native/pages.dart';
import 'package:gokonek_app/native/spaceedit.dart';
import 'package:gokonek_app/native/import.dart';
import 'package:gokonek_app/native/many.dart';
import 'package:gokonek_app/native/share_in.dart';
import 'package:gokonek_app/native/more.dart';
import 'package:gokonek_app/native/site.dart';
import 'package:gokonek_app/native/stars.dart';
import 'package:gokonek_app/native/keep.dart';
import 'package:gokonek_app/native/layer.dart';
import 'package:gokonek_app/native/look.dart';
import 'package:gokonek_app/native/lists.dart';
import 'package:gokonek_app/native/post.dart';
import 'package:gokonek_app/native/profile.dart';
import 'package:gokonek_app/native/property.dart';
import 'package:gokonek_app/native/widgets.dart';
import 'package:gokonek_app/native/sign.dart';
import 'package:gokonek_app/native/wallet.dart';
import 'package:gokonek_app/native/livemap.dart';
import 'package:gokonek_app/native/match.dart';
import 'package:gokonek_app/native/plan.dart';
import 'package:gokonek_app/native/rooms.dart';

import 'sample_account.dart';
import 'sample_courses.dart';
import 'sample_pages.dart';
import 'sample_rooms.dart';
import 'sample_wallet.dart';

const long = 'A very long name that does not fit on a small phone at all, really not, Sample Member the Third';
Json post(int id, [Json more = const {}]) => {
      'id': id, 'type': '', 'url': 'https://gokonek.com/posts/$id', 'name': id == 1 ? long : 'Sample Member', 'avatar': '', 'profile': '', 'uid': 9, 'verified': true, 'ago': 4000, 'privacy': 'public', 'locked': false,
      'text': 'Post number $id\n${'words ' * 80}', 'photos': <String>[], 'video': null, 'card': null, 'group': '', 'origin': null, 'likes': 1234, 'top': ['like', 'love'], 'mine': '', 'comments': 12, 'shares': 1, 'comments_off': false, 'saved': false, 'own': false, ...more,
    };
Json listing(int i) => {'id': i, 'title': 'Listing $i $long', 'price': '₱1,250,000.00 + ₱25,000 /mo', 'sub': long, 'image': '', 'badge': 'For Sale', 'verified': true, 'url': 'https://gokonek.com/goauto/listing/$i'};
Json message(int i, [Json more = const {}]) => {'id': i, 'me': i.isEven, 'name': 'Ana', 'avatar': '', 'ago': 60, 'text': 'Message $i', 'image': '', 'video': '', 'voice': '', 'product': null, 'locked': false, ...more};
Json comment(int i, [List list = const []]) => {'id': i, 'name': 'Ana', 'avatar': '', 'profile': '', 'uid': 5, 'verified': false, 'text': 'Comment $i', 'image': '', 'voice': '', 'ago': 5, 'likes': 3, 'mine': '', 'can_delete': true, 'replies': list.length + 1, 'list': list};
Json event(int i, [Json more = const {}]) => {'id': i, 'title': '$long $i', 'price': 'Free or ₱1,250.00', 'free': false, 'when': 'Sat, Dec 27 · 9:00 AM', 'sub': '', 'place': long, 'online': false, 'month': 'Dec', 'day': '27', 'date': '2026-12-27', 'last': '2026-12-28', 'group': 'music', 'word': 'Music and arts', 'image': '', 'host': long, 'host_pic': '', 'host_url': 'https://gokonek.com/goevents/host/u1', 'host_ok': true, 'pro': true, 'going': '1,250 going', 'faces': ['', '', ''], 'saved': false, 'act': 'Get tickets', 'act_kind': '', 'soon': 'Tomorrow', 'km': '12 km', 'few': 3, 'badge': 'Sample', 'url': 'https://gokonek.com/goevents/event/$i-x', ...more};
Json eventPage(int i) => event(i, {'about': long * 6, 'when_long': long, 'address': long, 'photos': ['', ''], 'lat': 14.1, 'lng': 120.9, 'join': 'https://example.com', 'notes': long, 'state': i == 2 ? 'going' : '', 'label': 'Live', 'cancelled': '', 'draft': false, 'ended': false, 'closed': '', 'left': 5, 'capacity': 50, 'guests': 1, 'guests_max': 3, 'approval': true, 'waitlist': true, 'register': true, 'wait': 0, 'invited': long,
      'ticketed': i == 3, 'types': [{'id': 1, 'name': long, 'price': '₱250', 'text': long, 'perks': [long], 'closed': '', 'max': 5, 'min': 1, 'donation': true, 'least': 50}, {'id': 2, 'name': 'VIP', 'price': '₱1', 'text': '', 'perks': [], 'closed': long, 'max': 0, 'min': 1, 'donation': false, 'least': 0}], 'pass': '', 'manage': 'https://gokonek.com/goevents/manage/1', 'edit': 'https://gokonek.com/goevents/edit/1', 'list': true, 'calendar': 'https://example.com', 'category': long, 'facts': [['House rules', long]]});
const plus = {'key': 'k', 'can': {'viewers': true, 'reactions': true, 'replies': true, 'close': true, 'schedule': true, 'poll': true, 'question': true, 'mention': true, 'link': true}, 'faces': ['❤️', '😂', '😮', '😢', '👏', '🔥'], 'quick': ['Happy for you! 🎉', long], 'quick18': ['Sexy! 🔥']};
List<Json> days({bool mine = false}) => [{'id': 'user_1', 'name': long, 'avatar': '', 'mine': mine, 'items': [{'id': 1, 'type': 'photo', 'src': '', 'preview': '', 'text': long, 'ago': 5, 'secs': 60}, {'id': 2, 'type': 'photo', 'src': '', 'preview': '', 'text': '', 'ago': 5, 'secs': 60}],
  'extra': {'1': {'mine': mine, 'close': true, 'st': {'poll': {'q': long, 'a': long, 'b': 'No'}, 'question': {'q': long}, 'mention': [{'u': 'ana'}], 'link': {'url': 'https://example.com', 'label': long}}, 'song': {'title': long, 'artist': long, 'src': '', 'at': 0}}, '2': {'st': []}}}];
const product = {'name': 'Laptop', 'price': '₱9,000', 'place': 'Tagaytay', 'category': 'Computers', 'status': 'new', 'sold': false, 'store': 'https://gokonek.com/market?seller=ana'};

const faces = [['like', '👍', 'Like'], ['love', '❤️', 'Love'], ['super', '🌟', 'Superlike'], ['haha', '😂', 'Haha'], ['wow', '😮', 'Wow'], ['sad', '😢', 'Sad'], ['angry', '😡', 'Angry'], ['yay', '🥳', 'Yay'], ['fire', '🔥', 'Fire'], ['clap', '👏', 'Clap'], ['adore', '😍', 'Adore'], ['care', '🤗', 'Care'], ['pray', '🙏', 'Thank you'], ['hundred', '💯', '100'], ['cool', '😎', 'Cool']];

var extra = RoomSample((_) => '', (_) => long);
var lessons = CourseSample((_) => long);
var shop = PagesSample((_) => '', (_) => long);

Future<Json> sample(String a, Map<String, String> q) async {
  final more = lessons.answer(a, q) ?? shop.answer(a, q) ?? extra.answer(a, q);
  if (more != null) return more;
  final page = int.parse(q['page'] ?? '0');
  switch (a) {
    case 'home':
      return {
        'ok': true, 'uid': 7, 'me': {'avatar': '', 'name': 'Lou'}, 'counts': {'messages': 3, 'notifs': 120}, 'more': page < 1,
        'story': plus, 'stories': [{'id': 'user_1', 'name': long, 'avatar': '', 'items': [{'id': 1, 'type': 'photo', 'src': '', 'preview': '', 'text': 'Hi', 'ago': 5, 'secs': 5}]}],
        'posts': page > 0 ? [post(100)] : [
          post(1), post(2, {'photos': ['', '', '', '', '']}), post(3, {'video': {'thumb': '', 'src': 'x', 'kind': 'video', 'vid': 1}}),
          {'type': 'ad', 'ad': 5, 'token': 't', 'name': 'Shop', 'avatar': '', 'verified': true, 'site': 'example.com', 'why': ['Everyone'], 'text': 'Buy', 'title': long, 'image': '', 'video': '', 'url': 'https://example.com', 'cta': 'Learn More'},
          {'type': 'ad', 'ad': 6, 'token': 'u', 'post': post(50)},
          post(4, {'locked': true}), post(8, {'text': 'Short words', 'color': {'id': 1, 'a': '#112233', 'b': '#445566', 'image': '', 'ink': '#FFFFFF'}, 'feel': long, 'place': long}), post(9, {'poll': [{'id': 1, 'text': long, 'votes': 3, 'mine': true}, {'id': 2, 'text': 'No', 'votes': 0, 'mine': false}]}), post(10, {'audio': 'x'}), post(5, {'origin': post(6)}), post(7, {'card': {'title': 'Laptop', 'sub': '₱9,000', 'image': '', 'url': 'https://gokonek.com/posts/7'}, 'product': product}),
        ],
      };
    case 'reels': return {'ok': true, 'items': [post(20, {'video': {'thumb': '', 'src': '', 'kind': 'reel', 'vid': 1}}), {'type': 'ad', 'ad': 5, 'token': 'r', 'name': 'Shop', 'avatar': '', 'title': 'T', 'text': 'x', 'url': 'https://example.com', 'video': {'src': '', 'thumb': ''}, 'cta': 'Shop Now'}], 'more': false};
    case 'chats': return {'ok': true, 'items': [for (var i = 1; i < 4; i++) {'id': i, 'name': long, 'avatar': '', 'group': i == 3, 'uid': 9, 'online': true, 'unread': i == 1, 'last': long, 'ago': 90, 'web': false, 'link': 'https://gokonek.com/messages/$i'}], 'more': false};
    case 'chat': return {'ok': true, if (q['id'] == '204') 'care': shop.bar(), 'chat': {'id': q['id'] == '204' ? 204 : 1, 'name': long, 'avatar': '', 'group': true, 'uid': 9, 'online': true, 'web': false, 'link': 'https://gokonek.com/messages/1'}, 'typing': 'Ana', 'seen': 'Ana', 'more': false, 'reacts': faces, 'messages': [message(1, {'react': 'love', 'marks': [['❤️', 3], ['🌟', 1]]}), message(2), message(3, {'text': '', 'image': 'x'}), message(4, {'text': '', 'video': 'x'}), message(5, {'text': '', 'voice': 'x'}), message(6, {'product': {'id': 7, 'name': 'Laptop', 'price': '₱9,000', 'image': ''}}), message(7, {'text': '📎 $long.pdf', 'file': {'url': 'https://gokonek.com/f', 'name': '$long.pdf', 'size': 2500000}}), message(8, {'text': '📍 My location\nhttps://www.google.com/maps?q=14.100000,120.960000'})]};
    case 'comments': return {'ok': true, 'post': post(int.parse(q['id']!), q['id'] == '7' ? {'product': product} : {}), 'comments': [if (q['id'] == '11') {...comment(3), 'can_delete': false, 'can_edit': false, 'hidden': false, 'care': {'page': 11, 'user': 9, 'admin': true, 'team': false}} else ...[comment(1, [comment(2)]), comment(3)]], 'more': false};
    case 'profile': return {'ok': true, 'user': {'id': 9, 'username': 'ana', 'name': long, 'avatar': '', 'cover': '', 'verified': true, 'bio': 'Hello', 'friends': 5, 'followers': 1200, 'posts': 3, 'rel': 'asked', 'friends_on': true, 'following': true, 'chat_web': false, 'url': 'https://gokonek.com/ana'}, 'posts': [post(30)], 'more': false};
    case 'notifs': return {'ok': true, 'items': [{'id': 1, 'name': long, 'avatar': '', 'text': 'liked your post', 'ago': 5, 'unread': true, 'url': 'https://gokonek.com/posts/1'}], 'requests': [{'id': 4, 'name': long, 'avatar': ''}], 'more': false};
    case 'market': return {'ok': true, 'items': [for (var i = 1; i < 8; i++) listing(i)], 'cats': [{'id': 1, 'name': 'Cars'}], 'more': false};
    case 'module' when q['m'] == 'goevents':
      if (q['id'] != null) return {'ok': true, 'event': eventPage(int.parse(q['id']!)), 'token': 't', 'flash': [], 'items': [event(8), event(9)], 'more': false};
      return {'ok': true, 'token': 't', 'items': [event(1), event(2, {'act': 'Going', 'act_kind': 'mine', 'few': 0}), event(3, {'act': 'Ended', 'act_kind': 'off', 'online': true, 'label': long})], 'more': false, 'total': 3, 'near': true, 'art': '', 'invites': 2, 'featured': [event(4)], 'nearby': [event(5), event(6)], 'days': [for (var i = 0; i < 14; i++) {'d': '2026-12-${i + 10}', 'w': i == 0 ? 'Today' : 'Sat', 'n': i + 10, 'has': i % 4}], 'groups': [{'slug': 'music', 'name': long, 'pic': '', 'count': 4}]};
    case 'browse': return {'ok': true, 'more': false, 'posts': [post(70, {'video': {'thumb': '', 'src': 'x', 'kind': 'video', 'vid': 1}})], 'cats': [{'id': 1, 'name': long}], 'items': [for (var i = 1; i < 4; i++) {'id': i, 'title': long, 'sub': long, 'image': i == 2 ? 'x' : '', 'by': long, 'avatar': '', 'ago': 500, 'url': 'https://gokonek.com/posts/$i'}]};
    case 'mystore': return {'ok': true, 'cover': '', 'items': [for (var i = 1; i < 4; i++) {'id': i, 'title': 'Item $i', 'sub': '₱100', 'image': ''}]};
    case 'games': return q['id'] != null ? {'ok': true, 'id': 1, 'title': 'Snake', 'about': 'Eat and grow', 'image': '', 'slug': 'snake', 'play': 'https://gokonek.com/content/games/play.html?g=snake&v=3', 'url': 'https://gokonek.com/games/1/', 'board': {'rows': [{'place': 1, 'name': 'Ana Reyes', 'picture': '', 'url': 'https://gokonek.com/ana', 'best': 1200, 'me': true}], 'best': 1200, 'rank': 1}} : {'ok': true, 'more': false, 'items': [{'id': 1, 'title': long, 'sub': long, 'image': '', 'url': 'https://gokonek.com/games/1/x'}]};
    case 'ai': return {'ok': true, 'can': true, 'key': 'k', 'name': 'Lou', 'credits': {'left': '50', 'cost': '1'}};
    case 'notes':
      final note = {'id': 1, 'title': long, 'text': long, 'items': [[0, long, 1], [1, 'B', 0]], 'total': 2, 'done': 1, 'img': '', 'color': 'yellow', 'priority': 2, 'due': '2026-12-30', 'pinned': 1, 'favorite': 1, 'version': 3, 'deleted_at': null};
      switch (q['do']) {
        case 'side': return {'ok': true, 'counts': {'all': 2, 'favorites': 1, 'late': 3, 'reminders': 1}, 'folders': [{'id': 1, 'name': long}], 'tags': [{'id': 1, 'name': 'work'}]};
        case 'list': return {'ok': true, 'notes': [note, {...note, 'id': 2, 'color': 'white', 'title': ''}], 'more': true, 'page': 1};
        case 'get': return {'ok': true, 'note': {...note, 'body': q['id'] == '2' ? '<p>See <a href="x">this</a></p>' : '<h2>Buy</h2><ul class="gn-check"><li data-done="1">Rice &amp; eggs</li><li>Milk</li></ul><p>One<br>Two</p><ul><li>dot</li></ul>'}};
        case 'tasks': return {'ok': true, 'today': '2026-12-25', 'tally': {'today': 1, 'overdue': 1}, 'tasks': [{'id': 1, 'title': long, 'description': long, 'priority': 4, 'due': '2026-12-01', 'repeat': 'none', 'done_at': null}]};
        case 'reminders': return {'ok': true, 'due': [{'id': 1, 'title': long, 'note': 1, 'local': '2026-12-25T09:00'}], 'upcoming': [{'id': 2, 'title': 'B', 'note': 0, 'local': '2026-12-26T09:00'}]};
      }
      return {'ok': true, 'id': 1, 'version': 4, 'note': note};
    case 'module': return {'ok': true, 'items': [for (var i = 1; i < 8; i++) listing(i)], 'more': false};
  }
  if (a == 'read') {
    if (q['import'] == '1') return {'on': true, 'left': 5};
    switch (q['do']) {
      case 'p_viewers': return {'ok': true, 'count': 1, 'people': [{'name': long, 'url': '', 'pic': '', 'react': '❤️', 'replied': true, 'said': ['Sexy! 🔥', long], 'ago': '5m'}], 'poll': [3, 1], 'question': long, 'answers': [{'name': long, 'url': '', 'text': long, 'ago': '1h'}]};
      case 'p_counts': return {'counts': {'1': 5}, 'faces': {'1': ['❤️', '🔥']}};
      case 'list': return {'tracks': [{'provider': 'itunes', 'id': '5', 'title': long, 'artist': long, 'cover': '', 'source': ''}]};
      case 'p_cf_list': return {'ok': true, 'list': [{'id': 1, 'name': long, 'pic': '', 'on': true}], 'friends': [{'id': 2, 'name': long, 'pic': '', 'on': false}]};
      case 'p_scheduled': return {'ok': true, 'items': [{'id': 1, 'at': 1800000000, 'close': true, 'photo': true, 'src': '', 'text': long}]};
      case 'hl_list': return {'highlights': [{'id': 1, 'title': long, 'cover': '', 'count': 2}]};
      case 'hl_archive': return {'items': [{'media_id': 1, 'type': 'video', 'src': '', 'preview': '', 'text': '', 'time': '2026-12-01'}, {'media_id': 2, 'type': 'photo', 'src': '', 'preview': 'x', 'text': '', 'time': '2026-12-01'}], 'highlights': []};
      case 'friends': return {'ok': true, 'list': [{'id': 1, 'user': 'ana', 'name': long, 'pic': ''}]};
    }
    return {'ok': true};
  }
  if (a == 'post') return q['do'] == 'p_vote' ? {'ok': true, 'poll': [3, 2]} : {'ok': true};
  if (a == 'replies') return {'ok': true, 'items': [comment(21), comment(22)], 'more': false};
  if (a == 'who') return {'ok': true, 'more': false, 'items': [{'id': 1, 'kind': 'user', 'title': long, 'sub': long, 'image': '', 'verified': true, 'state': 'none', 'url': '', 'reaction': 'love'}]};
  if (a == 'page') {
    final form = {
      'kind': 'site', 'url': 'https://gokonek.com/includes/ajax/users/settings.php?edit=x', 'title': long, 'files': false,
      'buttons': [{'n': '', 'v': '', 'label': 'Save Changes'}, {'n': 'quick', 'v': 'a', 'label': long}, {'n': 'quick', 'v': 'b', 'label': 'Two'}],
      'fields': [
        for (final t in ['text', 'long', 'number', 'email', 'password', 'date', 'time', 'datetime-local', 'tel']) {'n': t, 'type': t, 'label': '$t $long', 'v': '', 'req': true},
        {'n': 'yes', 'type': 'yes', 'label': long, 'v': true}, {'n': 'pick', 'type': 'pick', 'label': 'Pick', 'v': 'b', 'opts': [['a', 'A'], ['b', long]]},
        {'n': 'many[]', 'type': 'many', 'label': 'Many', 'v': ['a'], 'opts': [['a', 'A'], ['b', long]]}, {'n': 'file', 'type': 'file', 'label': long, 'v': '', 'many': true}, {'n': 'h', 'type': 'hidden', 'v': '1'},
      ],
    };
    if (q['modal'] != '') return {'ok': true, 'title': 'Create', 'blocks': [{'t': 'form', 'v': form}]};
    final items = [for (var i = 0; i < 5; i++) {'title': long, 'sub': long, 'image': 'x', 'badge': 'For Sale', 'url': 'https://gokonek.com/goauto/listing/$i', if (i == 1) 'btn': {'v': 'Like', 'post': 'https://gokonek.com/x', 'body': {'id': '1'}}}];
    final all = [
      {'t': 'h', 'v': long, 'l': 1}, {'t': 'p', 'v': long}, {'t': 'p', 'v': long, 'url': 'https://gokonek.com/x'}, {'t': 'tags', 'v': ['New', long]}, {'t': 'photos', 'v': ['x', 'y']}, {'t': 'cover', 'v': 'https://gokonek.com/x.jpg', 'h': 90}, {'t': 'cover', 'v': ''},
      {'t': 'btn', 'v': 'Message seller', 'main': true, 'form': form}, {'t': 'btn', 'v': long, 'main': false, 'url': 'https://gokonek.com/x'}, {'t': 'btn', 'v': 'Link', 'link': true, 'url': 'https://gokonek.com/x'},
      {'t': 'kv', 'v': [['Year', '2021'], [long, long]]}, {'t': 'ul', 'v': [{'v': long, 'url': ''}]}, {'t': 'links', 'v': [{'v': 'One', 'url': 'https://gokonek.com/x'}]},
      {'t': 'table', 'v': [{'c': ['ID', 'Amount'], 'head': true, 'url': ''}, {'c': ['1', long], 'head': false, 'url': 'https://gokonek.com/x'}]}, {'t': 'list', 'v': items}, {'t': 'list', 'v': [items.first]},
      {'t': 'video', 'v': 'x', 'thumb': ''}, {'t': 'form', 'v': form}, {'t': 'form', 'v': {...form, 'kind': 'get'}},
      {'t': 'hero', 'icon': 'crown', 'color': '#B45309', 'v': long, 'sub': long, 'btn': {'v': long, 'url': 'https://gokonek.com/x'}}, {'t': 'empty', 'icon': 'ticket', 'v': long, 'sub': long}, {'t': 'none', 'v': long},
      {'t': 'plan', 'v': long, 'price': long, 'from': 'Dec 9, 2026', 'end': 'Apr 8, 2027', 'left': long, 'pct': 80}, {'t': 'plans', 'v': [{'v': long, 'price': '₱12,499.00', 'per': 'for 120 days', 'yes': [for (var i = 0; i < 9; i++) long], 'no': [long], 'btn': 'x'}]},
      {'t': 'meters', 'v': [{'v': long, 'sub': long, 'used': 120000, 'of': 200000, 'icon': 'flag', 'url': ''}]}, {'t': 'stats', 'v': [{'v': '73,973,000,000', 'l': long, 'icon': 'eye'}, {'v': '1', 'l': 'x'}]},
      for (final k in ['bar', 'line', 'share']) {'t': 'chart', 'k': k, 'labels': [long, 'b', 'c'], 'series': [{'n': 'One', 'v': [1200000, 0, 3.5]}, {'n': 'Two', 'v': [1, 2, 3]}]}, {'t': 'checks', 'v': [{'v': long, 'ok': true}, {'v': long, 'ok': false}]},
      {'t': 'rows', 'v': [{'title': long, 'sub': long, 'icon': 'ticket', 'status': 'In progress', 'url': 'https://gokonek.com/x'}, {'title': long, 'value': '-₱1,250,000.00', 'unit': 'Reactions', 'image': 'x', 'round': true, 'good': false}]},
      {'t': 'wallet', 'v': '₱1,000,045,000.44', 'btns': [for (var i = 0; i < 5; i++) {'v': long, 'icon': 'send', 'url': ''}]}, {'t': 'chips', 'v': [{'v': long, 'url': 'https://gokonek.com/x', 'on': true}, {'v': 'Two', 'url': 'https://gokonek.com/y'}]}, {'t': 'find', 'v': long, 'url': 'https://gokonek.com/x', 'n': 'query'},
      {'t': 'badges', 'v': [{'title': long, 'emoji': '💙', 'color': '#dbeafe', 'pill': long, 'price': '\$3.00', 'php': '₱189.00', 'note': long, 'btn': {'v': 'Add to cart', 'url': ''}}, {'title': 'x', 'icon': 'award', 'price': '\$3.00', 'state': 'In cart'}]},
      {'t': 'cart', 'total': '\$3.00', 'php': '₱189.00', 'url': 'x', 'v': [{'title': long, 'sub': long, 'price': '\$3.00', 'q': 2, 'less': {}, 'plus': {}, 'cut': {}}]},
    ];
    return {'ok': true, 'title': 'Page › $long', 'blocks': [...all, {'t': 'card', 'v': all}, {'t': 'note', 'v': all}, {'t': 'more', 'title': long, 'v': all}]};
  }
  if (a == 'setup') return {'ok': true, 'name': long, 'avatar': '', 'privacy': ['public', 'friends', 'me'], 'privacy_now': 'friends', 'photos': true, 'video': true, 'reel': true, 'poll': true, 'place': true, 'story': true, 'day': {...plus, 'days': 7, 'hours': [1, 6, 24, 168], 'song': true, 'highlights': true}, 'feelings': [['Feeling', 'Feeling', 'How are you feeling?']], 'moods': [['Happy', 'Happy']], 'colors': [{'id': 1, 'a': '#112233', 'b': '', 'image': '', 'ink': '#FFFFFF'}], 'anonymous': true, 'schedule': true, 'reel_max': 60, 'sell': true, 'fee': '', 'max_photos': 10, 'cats': [{'id': 1, 'up': 0, 'name': 'Computers'}, {'id': 2, 'up': 1, 'name': long}]};
  if (a == 'guide') return {'ok': true, 'name': 'Laptop', 'cond': true, 'note': '', 'write': '', 'photos': long, 'fields': [{'k': 'brand', 'label': 'Brand', 'type': 'suggest', 'req': true, 'opts': ['Acer'], 'unit': '', 'hint': long}, {'k': 'd', 'label': 'Delivery', 'type': 'multi', 'req': false, 'opts': ['Pick up', long], 'unit': '', 'hint': ''}]};
  if (a == 'posts' || a == 'space') return {'ok': true, 'space': {'id': 1, 'kind': 'group', 'title': long, 'about': long, 'cover': '', 'avatar': '', 'count': 5, 'state': '', 'privacy': 'closed', 'asks': 2, 'waits': 2, 'admin': true, 'open': true, 'paid': false, 'verified': false, 'post': true, 'url': 'https://gokonek.com/groups/x'}, 'posts': [post(40)], 'more': false};
  if (a == 'group_blocked') return {'ok': true, 'uid': 3, 'id': 4, 'privacy': 'closed', 'more': false, 'items': [{'id': 31, 'name': long, 'username': 'x', 'image': '', 'verified': true, 'by': long, 'ago': 4000}]};
  if (a == 'group_history') return {'ok': true, 'uid': 3, 'id': 4, 'privacy': 'closed', 'more': false, 'items': [{'id': 2, 'action': 'decline', 'name': long, 'image': '', 'text': 'declined the request of Ben Cruz', 'note': long, 'ago': 400}, {'id': 1, 'action': 'rules', 'name': long, 'image': '', 'text': 'changed the rules and questions', 'note': '', 'ago': 90000}]};
  if (a == 'group_appeals') return {'ok': true, 'uid': 3, 'more': false, 'email': 'be*****@g****.com', 'items': [{'id': 7, 'open': false, 'title': long, 'name': 'x', 'image': '', 'days': 30}, {'id': 8, 'open': true, 'title': 'Two', 'name': 'y', 'image': '', 'days': 2}]};
  if (a == 'group_members') return {'ok': true, 'uid': 3, 'id': 4, 'title': long, 'privacy': 'closed', 'count': 1200, 'more': false, 'items': [for (final (i, n) in ['owner', 'admin', 'member'].indexed) {'id': 20 + i, 'name': i == 2 ? 'Ben Cruz' : long, 'username': n, 'image': '', 'verified': true, 'owner': i == 0, 'admin': i < 2}]};
  if (a == 'group_pending') return {'ok': true, 'id': 4, 'title': long, 'me': 'mod', 'more': false, 'items': [post(71), post(72)]};
  if (a == 'group_requests') return {'ok': true, 'id': 4, 'title': long, 'privacy': 'closed', 'reasons': [long, 'We are full right now.'], 'more': false, 'items': [{'id': 9, 'name': long, 'username': 'ana', 'image': '', 'verified': true, 'agreed': true, 'answers': [[long, long]]}, {'id': 10, 'name': long, 'username': 'ben', 'image': '', 'verified': false, 'agreed': false, 'answers': []}]};
  if (a == 'group_new') return {'ok': true, 'address': 'laptop.repair2', 'country': '174', 'language': '1', 'categories': [['19', long], ['20', 'Local Community']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
  if (a == 'group_edit') return {'ok': true, 'id': 4, 'title': long, 'name': 'x', 'about': long, 'privacy': 'closed', 'privacy_was': 'closed', 'category': '19', 'country': '174', 'language': '1', 'chat': false, 'publish': true, 'approve': true, 'avatar': '', 'cover': '', 'own_avatar': true, 'own_cover': false, 'asks': 2, 'waits': 1, 'owner': true, 'can_chat': true, 'can_earn': true, 'categories': [['19', long], ['20', 'Local Community']], 'countries': [['174', 'Philippines']], 'languages': [['1', 'English']]};
  if (a == 'group_settings') return {'ok': true, 'id': 4, 'title': long, 'privacy': 'closed', 'rules': ['Be kind', long], 'questions': [long], 'site': [long, long], 'sets': [{'name': 'Community', 'rules': ['Be kind', 'Help others']}]};
  if (a == 'group_rules') return {'ok': true, 'title': long, 'privacy': 'closed', 'join': true, 'rules': [for (var i = 0; i < 8; i++) long], 'questions': [long, 'Where are you from?']};
  if (a == 'photos') return {'ok': true, 'items': [{'id': 1, 'src': ''}], 'more': false};
  if (a == 'search' && q['t'] == 'posts') return {'ok': true, 'items': [post(41)], 'more': false};
  if (['people', 'groups', 'pages', 'search'].contains(a)) return {'ok': true, 'more': false, 'items': [for (final (i, st) in ['none', 'asked', 'asked_me', 'friends', 'follow', 'following'].indexed) {'id': i + 1, 'kind': a == 'groups' ? 'group' : 'user', 'title': long, 'sub': long, 'image': '', 'verified': true, 'state': a == 'groups' ? '' : st, 'url': 'https://gokonek.com/x$i'}]};
  return {'ok': true, 'counts': {'messages': 1, 'notifs': 2}};
}

double tester(WidgetTester t, String s) => t.getTopLeft(find.text(s)).dy;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    extra = RoomSample((_) => '', (_) => long);
    shop = PagesSample((_) => '', (_) => long);
    Native.as.value = {};
    FundingSend.forget();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    GkApi.sample = sample;
  });

  Future<void> settle(WidgetTester t) async { for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 400)); } }
  void small(WidgetTester t) { t.view.physicalSize = const Size(720, 1400); t.view.devicePixelRatio = 2; addTearDown(t.view.reset); }

  testWidgets('Home, Reels and Messages', (t) async {
    small(t);
    var on = false;
    Widget app(int tab) => MaterialApp(theme: gkTheme(false), home: Scaffold(body: NativeLayer(key: const ValueKey('l'), visible: true, tab: tab, onAvailable: (v) => on = v)));
    await t.pumpWidget(app(0));
    await settle(t);
    expect(on, true);
    expect(find.text('My highlights'), findsNothing); // highlights live on the profile
    expect(find.text('Stories'), findsOneWidget);
    for (var i = 0; i < 4 && find.textContaining('Post number 1').evaluate().isEmpty; i++) { await t.drag(find.byType(CustomScrollView).first, const Offset(0, -300)); await t.pump(const Duration(milliseconds: 300)); }
    expect(find.textContaining('Post number 1'), findsWidgets);
    await t.pump(const Duration(seconds: 3)); // the other tabs load ahead
    for (var i = 0; i < 8; i++) { await t.drag(find.byType(CustomScrollView).first, const Offset(0, -900)); await t.pump(const Duration(milliseconds: 300)); }
    expect(t.takeException(), isNull);
    await t.pumpWidget(app(1));
    await settle(t);
    expect(find.textContaining('Post number 20'), findsOneWidget);
    await t.pumpWidget(app(2));
    await settle(t);
    expect(find.text('Messages'), findsOneWidget);
    expect(NativeLayerState.show(Uri.parse('https://gokonek.com/posts/7')), true);
    await settle(t);
    expect(find.text('Message seller'), findsOneWidget);
    // what stays on the website, and what opens in the app
    for (final u in ['/signout', '/admincp', '/goproperty/admin', '/market/cart']) { expect(NativeLayerState.show(Uri.parse('https://gokonek.com$u')), false, reason: u); }
    for (final u in ['/chat?create=group', '/courses?verify=', '/?x=1', '/started', '/games/1/snake', '/games?query=x', '/share?url=https%3A%2F%2Fgokonek.com%2Fblogs', '/market?mine=1&arrange=1', '/market?mine=1&tools=1', '/goproperty/import', '/goproperty/plans/x', '/gobusiness/gopera', '/gonotes#/note/5', '/gonotes#/settings', '/gomatch/premium', '/messages/new/x', '/posts/7?reaction=like', '/includes/ajax/users/withdraw-proof.php?type=wallet&id=1', '/gobusiness', '/gobusiness?type=franchise&price_max=1000000', '/goproperty', '/goproperty/search?obj%5B0%5D=for-sale', '/goproperty/find?gps=1', '/goproperty/dashboard', '/goproperty/dashboard/listings', '/messages?view=new&uid=9', '/wallet/send', '/wallet/add', '/settings/storage?free=1', '/gonotes#/budget', '/gonotes#/calendar', '/gonotes#/resume', '/gomatch', '/gomatch/chat/7', '/gomatch/likes', '/gomatch/settings', '/chat', '/chat?chat=61', '/live-map', '/courses?view=enrolled', '/courses?view=centers', '/courses?center=1', '/courses?payments=803', '/courses?lessons=803', '/courses?lessons=803&lesson=2', '/courses?verify=7KQ2MXW9PA', '/courses?tab=free', '/courses/category/40/it', '/my/courses', '/wallet', '/goauto/post', '/goevents/create', '/goproperty/post', '/goevents', '/goevents/event/5-x', '/goevents/browse?when=today', '/people', '/watch', '/jobs', '/jobs?view=manage', '/jobs?company=1', '/jobs?tab=urgent', '/jobs/category/42/it', '/my/jobs', '/games', '/ai-chat', '/gonotes', '/gonotes#/tasks', '/settings/privacy', '/goauto/listing/5/x', '/groups', '/groups/abc', '/pages/abc', '/people/friend_requests', '/saved', '/search?query=laptop', '/some.member', '/blogs/5/title', '/goproperty/search?q=lot', '/courses?notices=803']) { expect(NativeLayerState.show(Uri.parse('https://gokonek.com$u')), true, reason: u); await settle(t); }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('My Day: react, vote, answer, reply, viewers', (t) async {
    small(t);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: StoryPage(days(), 0, plus: plus)));
    await settle(t);
    await t.tap(find.byTooltip('React 🔥'));
    await settle(t);
    await t.ensureVisible(find.widgetWithText(FilledButton, 'No'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'No'));
    await settle(t);
    expect(find.text('60%'), findsOneWidget);
    await t.ensureVisible(find.text('Type your answer…'));
    await settle(t);
    await t.tap(find.text('Type your answer…'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'Yes');
    await t.tap(find.text('Send'));
    await settle(t);
    expect(find.text('Answer sent'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Nice');
    await t.tap(find.byTooltip('Send reply'));
    for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 300)); }
    expect(find.text('Reply sent to Messages'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: StoryPage(days(mine: true), 0, plus: plus, key: const ValueKey('mine'))));
    await settle(t);
    await t.tap(find.text('5 viewers  ❤️🔥'));
    await settle(t);
    await t.scrollUntilVisible(find.text('Sexy! 🔥'), 120, scrollable: find.byType(Scrollable).last); // the owner reads the reply itself
    await t.drag(find.byType(ListView).last, const Offset(0, -900));
    await settle(t);
    expect(find.text('Only you can see this list.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Chat: react to a message, change it, take it off', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    var mine = '';
    Json state() => {'react': mine, 'marks': [for (final f in faces) if (f[0] == mine) [f[1], 1]]};
    GkApi.sample = (a, q) async {
      if (a == 'chat') return {...await sample(a, q), 'messages': [message(1, state())]};
      if (a == 'post' && q['do'] == 'react') { sent.add(q); mine = q['reaction']!; return {'state': {'mine': mine, 'marks': state()['marks']}}; }
      return sample(a, q);
    };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const ChatPage(chat: 1, to: 9, name: 'Ana')));
    await settle(t);
    Future<void> pick(String name) async { await t.longPress(find.text('Message 1')); await settle(t); await t.tap(find.byTooltip(name)); await settle(t); }
    await pick('Superlike');
    expect(find.text('🌟'), findsOneWidget);
    await pick('Love');
    expect(find.text('❤️'), findsNWidgets(2)); // the message and the one-tap row
    expect(find.text('🌟'), findsNothing);
    await pick('Love');
    expect(find.text('❤️'), findsOneWidget);
    expect([for (final q in sent) '${q['message_id']}:${q['reaction']}'], ['1:super', '1:love', '1:']);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Chat: Like, one-tap emoji, location and files', (t) async {
    small(t);
    final sent = <String>[], opened = <String>[];
    GkApi.sample = (a, q) async {
      if (a == 'chat') return {...await sample(a, q), 'messages': [message(1, {'text': '📎 Resume.pdf', 'file': {'url': 'https://gokonek.com/f', 'name': 'Resume.pdf', 'size': 2500000}}), message(2, {'text': '📍 My location\nhttps://www.google.com/maps?q=14.100000,120.960000'}), message(3, {'text': '📍 My location\nhttps://www.google.com/maps?q=14.2,121.0'})]};
      if (a == 'post' && '${q['path']}'.endsWith('/chat/post.php')) { sent.add('${q['message']}'); return {'conversation_id': 1}; }
      return sample(a, q);
    };
    Native.outside = opened.add;
    Native.open = opened.add;
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const ChatPage(chat: 1, to: 9, name: 'Ana')));
    await settle(t);
    await t.tap(find.text('Resume.pdf'));
    await t.tap(find.text('Open in Maps')); // your own
    expect(opened, ['https://gokonek.com/f', 'https://www.google.com/maps?q=14.100000,120.960000']);
    await t.tap(find.text('Tap to go there')); // a friend's: asks first
    await settle(t);
    expect(find.text('Heading to Ana’s location'), findsOneWidget);
    await t.tap(find.text('Continue'));
    await settle(t);
    expect(opened.last, 'https://www.google.com/maps/dir/?api=1&destination=14.2,121.0');
    await t.tap(find.byTooltip('Like'));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('quick ❤️')));
    await settle(t);
    await t.enterText(find.byType(TextField), 'Hi ');
    await t.pump();
    await t.tap(find.byKey(const ValueKey('quick ❤️'))); // writing: it joins the text
    await t.pump();
    expect(find.byTooltip('Like'), findsNothing);
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    await t.tap(find.text('Location'));
    await settle(t);
    await t.tap(find.text('Share'));
    await settle(t);
    expect(sent, ['👍', '❤️', 'Hi ❤️', '📍 My location\nhttps://www.google.com/maps?q=14.100000,120.960000']);
    expect(find.text('File'), findsOneWidget);
    expect(t.takeException(), isNull);
    Native.outside = (_) {};
    Native.open = (_) {};
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Chat: a safety line under a message that asks for money', (t) async {
    small(t);
    const line = 'Be careful: meet and see the item first before you pay.';
    GkApi.sample = (a, q) async => a == 'chat' ? {...await sample(a, q), 'messages': [message(1, {'text': 'Gcash muna po', 'warn': line}), message(3), message(2, {'warn': line})]} : sample(a, q);
    await t.pumpWidget(MaterialApp(theme: gkTheme(true), home: const ChatPage(chat: 1, to: 9, name: 'Ana')));
    await settle(t);
    expect(find.text(line), findsOneWidget); // not under your own message
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Seller Dashboard, badges, bank transfers and blocking', (t) async {
    small(t);
    GkApi.submitted = {};
    GkApi.sample = (a, q) async { return a == 'page' ? accountSample(q['path']!) ?? await sample(a, q) : sample(a, q); };
    for (final (p, x) in const [('/market?mine=1', 'Mark as sold'), ('/sample/badges', 'Post 100 times'), ('/settings/bank', 'Added to wallet'), ('/settings/blocking', 'Unblock')]) {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(true), home: SitePage(p)));
      await settle(t);
      await t.scrollUntilVisible(find.text(x), 80, scrollable: find.byType(Scrollable).first);
      expect(t.takeException(), isNull, reason: p);
    }
    await t.drag(find.byType(Scrollable).first, const Offset(0, 2000)); await settle(t);
    await t.enterText(find.byType(TextField), 'ana'); await t.testTextInput.receiveAction(TextInputAction.search); await settle(t);
    await t.ensureVisible(find.text('Block')); await t.tap(find.text('Block')); await settle(t);
    await t.tap(find.text('Block').last); await settle(t);
    expect(GkApi.submitted['do'], ['block']);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Headers: the pictures and words of the website', (t) async {
    small(t);
    shop = PagesSample((_) => 'https://gokonek.com/x.jpg', (s) => s);
    await Heads.load();
    final auto = modules.firstWhere((m) => m.url.contains('goauto')), services = modules.firstWhere((m) => m.url.contains('goservices'));
    for (final (w, photo, art) in [(ModulePage('goauto', auto) as Widget, true, false), (const PropertyPage(home: true), true, false), (const MarketPage(), false, true), (const PeoplePage(), false, true), (const SpacesPage(), false, true), (const PagesPage(), false, true), (const BrowsePage('watch'), false, true), (const BrowsePage('blogs'), false, true), (const GamesPage(), false, true)]) {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: w)); await settle(t);
      expect(find.byKey(const ValueKey('head photo')), photo ? findsOneWidget : findsNothing, reason: '$w');
      expect(find.byKey(const ValueKey('head art')), art ? findsOneWidget : findsNothing, reason: '$w');
      expect(t.takeException(), isNull, reason: '$w');
    }
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: ModulePage('goservices', services))); await settle(t);
    expect(find.text('Laptop repair'), findsWidgets);
    Heads.now.value = {};
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Pages: find, near me, get a quote and message', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    final asked = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'pages') asked.add(q); return sample(a, q); };
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const PagesPage()));
    await settle(t);
    await t.scrollUntilVisible(find.text('Cavite Car Owners'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Closed, opens tomorrow 7:00 AM'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Nearby'), -200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    expect(asked.any((q) => q.containsKey('lat')), false); // the place is asked only when Nearby is tapped
    await t.tap(find.text('Nearby')); await settle(t);
    expect(asked.last['tab'], 'near');
    expect(asked.last['lat'], '14.1');
    expect(find.text('Near you'), findsOneWidget);
    await t.pumpWidget(const SizedBox()); // or the key keeps the page before
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const SpacePage('page', 'sample12')));
    await settle(t);
    await t.scrollUntilVisible(find.text('Get a quote'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    expect(find.text('Quote requests'), findsNothing); // only for the team
    await t.tap(find.text('Get a quote')); await settle(t);
    await t.tap(find.text('Send request')); await settle(t);
    expect(shop.sent.where((q) => q['path']!.contains('do=quote&')), isEmpty);
    await t.enterText(find.byType(TextField).first, 'Bagong gulong po, apat'); await t.pump();
    await t.tap(find.text('Send request')); await settle(t);
    expect(shop.sent.last['path'], contains('do=quote&id=12'));
    expect(shop.sent.last['details'], 'Bagong gulong po, apat');
    await t.tap(find.text('Message').first); await settle(t);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(shop.sent.any((q) => q['path']!.contains('do=chat&id=12')), true);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Pages: requests, details and team of my page', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    Future<void> open(Widget w) async { await t.pumpWidget(const SizedBox()); await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: Native.nav, theme: gkTheme(false), home: w)); await settle(t); }
    await open(const PageRequestsPage('sample11'));
    await t.tap(find.byTooltip('Change status')); await settle(t);
    await t.tap(find.text('Done').last); await settle(t);
    expect(shop.sent.last['state'], 'done');
    expect(find.text('New (0)'), findsOneWidget);
    await open(const PageDetailsPage('sample11'));
    await t.tap(find.text('Save Changes')); await settle(t);
    final d = shop.sent.last; // everything goes along, because the website clears what is missing
    expect([d['phone'], d['location'], d['whatsapp'], d['quote'], d['mode'], d['lat'], d['open[1]'], d['from[1]'], d['to[5]'], d['open[7]'], d['s_name[0]'], d['q[0]'], d['a[0]']], ['0917 000 0000', 'Tagaytay City', '639170000000', '1', 'days', '14.1', '1', '07:00', '20:00', null, 'Kapeng barako', 'May delivery ba?', 'Opo.']);
    await open(const PageTeamPage('sample11'));
    await t.scrollUntilVisible(find.widgetWithText(FilledButton, 'Invite'), 150, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Invite')); await settle(t);
    await t.tap(find.text('Moderator').last); await settle(t);
    expect(shop.sent.lastWhere((q) => q['path']!.contains('do=team&'))['role'], 'moderator');
    await t.scrollUntilVisible(find.text('Waiting for their answer (1)'), -150, scrollable: find.byType(Scrollable).first); await settle(t); // nobody is on a team before saying yes
    await t.tap(find.text('Take back')); await settle(t);
    await t.tap(find.text('Take back').last); await settle(t);
    expect(shop.sent.any((q) => q['path']!.contains('do=invite_cancel') && q['user'] == '3'), true);
    await t.scrollUntilVisible(find.text('On the team (3)'), -150, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Pages: hidden comments, blocked people, replies, and an invitation to the team', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    Future<void> open(Widget w) async { await t.pumpWidget(const SizedBox()); await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: Native.nav, theme: gkTheme(false), home: w)); await settle(t); }
    await open(const PageManagePage('sample11'));
    await t.tap(find.text('Show')); await settle(t);
    final shown = shop.sent.lastWhere((q) => q['path']!.contains('do=comment'));
    expect([shown['comment'], shown['hide']], ['1031', '']);
    expect(find.text('No hidden comments'), findsOneWidget);
    await open(const PageManagePage('sample11', show: 'people'));
    await t.tap(find.text('Unblock')); await settle(t);
    expect(shop.sent.lastWhere((q) => q['path']!.contains('do=block'))['days'], '-1');
    expect(find.text('Unblock'), findsNothing);
    await open(const PageManagePage('sample11', show: 'replies'));
    await t.tap(find.text('Save Changes')); await settle(t);
    expect([for (final k in const ['auto', 'text', 'words', 'replies[0]']) shop.sent.last[k]], ['closed', 'Hi {name}, sarado pa po kami.', 'followers\nutang', 'Opo, available pa po.']);
    // the one who was invited says yes on the page itself
    await open(const SpacePage('page', 'sample12'));
    expect(find.text('Paolo Sample invited you to be Editor'), findsOneWidget);
    await t.tap(find.text('Accept')); await settle(t);
    expect(shop.sent.lastWhere((q) => q['path']!.contains('do=invite_answer'))['yes'], '1');
    expect(find.text('Accept'), findsNothing);
    await open(const SpacePage('page', 'sample13'));
    await t.tap(find.text('Appeal to GoKonek')); await settle(t);
    await t.enterText(find.byType(TextField).first, 'Ako po ang gumawa ng page na ito.');
    await t.tap(find.text('Send code')); await settle(t);
    await t.enterText(find.byType(TextField).last, '123456');
    await t.tap(find.text('Send appeal')); await settle(t);
    expect([shop.sent.last['path']!.contains('do=appeal_send&id=13'), shop.sent.last['code']], [true, '123456']);
    // the password goes along only with the offer
    await open(const PageOwnerPage(11, 'Kape', [{'id': 6, 'name': 'Mika Sample'}]));
    await t.tap(find.text('Offer the page')); await settle(t);
    expect(shop.sent.any((q) => q['path']!.contains('do=owner_offer')), false);
    // the menu of a comment on a post of the page
    await open(const PostPage(id: 11));
    await t.scrollUntilVisible(find.text('Comment 3'), 200, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300)); await settle(t);
    await t.tap(find.byTooltip('More').last); await settle(t);
    await t.tap(find.text('Hide comment')); await settle(t);
    expect([shop.sent.last['comment'], shop.sent.last['hide']], ['3', '1']);
    expect(find.text('Hidden from others'), findsOneWidget);
    // above a chat of the page: a saved reply goes into the message box, and is not sent by itself
    final n = shop.sent.length;
    await open(const ChatPage(chat: 204, name: 'Aira'));
    await t.tap(find.text('Saved replies')); await settle(t);
    await t.tap(find.text('Opo, available pa po.')); await settle(t);
    expect(find.widgetWithText(TextField, 'Opo, available pa po.'), findsOneWidget);
    expect(shop.sent.length, n);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Use GoKonek as a page, and switch back', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    final posts = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post' && q['path']!.endsWith('/posts/post.php')) posts.add(q); return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: NativeLayer(visible: true, tab: 0, onAvailable: (_) {}))));
    await settle(t);
    chooseAs(Native.nav.currentContext!); await settle(t);
    await t.tap(find.text('Kape at Tinapay')); await settle(t);
    expect(find.text('You are using GoKonek as Kape at Tinapay'), findsOneWidget);
    Native.push(const ComposePage(text: 'Bukas na kami')); await settle(t);
    expect(find.text('Post as Kape at Tinapay'), findsOneWidget);
    await t.tap(find.text('Post').last); await settle(t);
    expect([posts.last['handle'], posts.last['id'], posts.last['privacy']], ['page', '11', 'public']);
    await t.pump(const Duration(seconds: 4)); await settle(t); // the word "Posted" stands over the bar for a moment
    await t.tap(find.text('Switch back')); await settle(t);
    expect(find.textContaining('You are using GoKonek as'), findsNothing);
    Native.push(const ComposePage(text: 'Ako ulit')); await settle(t);
    await t.tap(find.text('Post').last); await settle(t);
    expect([posts.last['handle'], posts.last['id']], ['me', null]);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  test('Pictures of the next posts are loaded before they are needed, two at a time', () async {
    final got = <String>[];
    var now = 0, most = 0;
    Ahead.fetch = (u) async { now++; if (now > most) most = now; await Future<void>.delayed(const Duration(milliseconds: 1)); got.add(u); now--; };
    final l = [for (var i = 0; i < 9; i++) <String, dynamic>{'id': i, 'avatar': 'https://x.co/a.jpg', 'photos': ['https://x.co/$i.jpg'], if (i == 2) 'video': {'thumb': 'https://x.co/v.jpg', 'src': 'https://x.co/v.m3u8'}}];
    Ahead.after(l, 0);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(got.toSet(), {'https://x.co/a.jpg', 'https://x.co/v.jpg', for (var i = 1; i < 6; i++) 'https://x.co/$i.jpg'});
    expect(got.length, got.toSet().length);
    expect(most, 2);
    Ahead.after(l, 8);
    Ahead.fetch = null;
  });

  testWidgets('Own video: title and category', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async {
      if (a == 'setup') return {'ok': true, 'video_cats': [{'id': 1, 'name': 'General'}, {'id': 3, 'name': 'Education'}]};
      if (a == 'post' && q['path'] == '/includes/ajax/gk-watch.php') { sent.add(q); return {'ok': true}; }
      return sample(a, q);
    };
    Setup.now = {'ok': true, 'video_cats': [{'id': 1, 'name': 'General'}, {'id': 3, 'name': 'Education'}]};
    final p = <String, dynamic>{'id': 77, 'type': 'video', 'own': true, 'name': 'Lou', 'avatar': '', 'text': 'Hello', 'url': 'https://gokonek.com/posts/77', 'group': '', 'ago': 5, 'video': {'thumb': '', 'src': '', 'kind': 'video', 'title': 'Old', 'cat': 'General', 'cat_id': 1}};
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: SingleChildScrollView(child: PostCard(p, changed: () {})))));
    await settle(t);
    await t.tap(find.byIcon(Icons.more_horiz).first); await settle(t);
    await t.tap(find.text('Video title and category')); await settle(t);
    await t.enterText(find.byType(TextField).last, 'Paano mag-ayos ng laptop');
    await t.tap(find.text('Next')); await settle(t);
    await t.tap(find.text('Education')); await settle(t);
    expect([sent.single['id'], sent.single['title'], sent.single['category']], ['77', 'Paano mag-ayos ng laptop', '3']);
    expect((p['video'] as Map)['cat'], 'Education');
    Setup.now = {};
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Invite: text one friend picked from the contacts of the phone', (t) async {
    small(t);
    final went = <String>[], old = Native.launch;
    Native.launch = (u) async { went.add(u); return true; };
    Native.pickContact = () async => {'number': '0917 000-0000', 'name': 'Sample Friend'};
    GkApi.sample = (a, q) async => a == 'people' ? {...await sample(a, q), 'requests': 0, 'link': 'https://gokonek.com/you?ref=you'} : sample(a, q);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PeoplePage())); await settle(t);
    await t.tap(find.text('Invite Friends')); await settle(t);
    await t.ensureVisible(find.text('Text a friend from my contacts')); await settle(t);
    await t.tap(find.text('Text a friend from my contacts')); await settle(t);
    expect(went.single, startsWith('sms:09170000000?body=Join%20me%20on%20GoKonek'));
    Native.launch = old;
    Native.pickContact = null;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Funding: the box of a request, and a donation that asks first', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const PostPage(id: 951)));
    await settle(t);
    expect(find.text('For Lola Sample'), findsOneWidget);
    expect(find.text('Report this request'), findsOneWidget);
    await t.tap(find.text('Donate')); await settle(t);
    final go = find.widgetWithText(FilledButton, 'Donate');
    await t.enterText(find.byType(TextField), '5000'); await t.pump();
    expect(find.text('You only have ₱1,250.50 in your wallet'), findsOneWidget);
    await t.enterText(find.byType(TextField), '200'); await t.pump();
    expect(find.text('₱180.00 goes to the request, ₱20.00 to GoKonek.'), findsOneWidget);
    await t.scrollUntilVisible(go, 100, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.tap(go); await settle(t);
    expect(find.text('Donate ₱200.00 to Lola Sample?'), findsOneWidget);
    await t.tap(find.text('Cancel')); await settle(t);
    expect(shop.sent, isEmpty);
    await t.tap(go); await settle(t);
    expect(find.textContaining('97% of your donation comes back'), findsWidgets);
    await t.tap(find.widgetWithText(FilledButton, 'Donate').last); await settle(t);
    expect([shop.sent.single['post_id'], shop.sent.single['amount'], shop.sent.single['refund_fee']], ['951', '200.00', '3']); // the donor was told what a refund costs
    // the one who was helped shows where the money went, and never without a picture
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const PostPage(id: 956)));
    await settle(t);
    final cut = find.text('Delete update');
    await t.scrollUntilVisible(cut, 100, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.tap(cut); await settle(t);
    await t.tap(find.text('Delete')); await settle(t);
    expect([shop.sent.last['do'], shop.sent.last['id']], ['delete', '7']);
    final had = shop.sent.length;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const FundingUpdatePage(956)));
    await settle(t);
    await t.enterText(find.byType(TextField), 'Nabili na po ang wheelchair.');
    await t.tap(find.text('Post update')); await settle(t);
    expect(find.text('Add at least 1 picture, like a receipt.'), findsOneWidget);
    expect(shop.sent.length, had);
    // paused: nobody can donate
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const PostPage(id: 952)));
    await settle(t);
    expect(find.text('Donate'), findsNothing);
    expect(find.textContaining('Donations are paused'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Funding: a request is checked first, then sent with its files', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    Future<void> open(Widget w) async { await t.pumpWidget(const SizedBox()); await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: Native.nav, theme: gkTheme(false), home: w)); await settle(t); }
    await open(const FundingFormPage());
    await t.tap(find.text('Send for checking')); await settle(t);
    expect(shop.sent, isEmpty);
    await open(const FundingFormPage(id: 954)); // an edit keeps the papers and the video that were sent before
    await t.scrollUntilVisible(find.byType(SwitchListTile), 300, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.tap(find.byType(Switch)); await settle(t);
    await t.tap(find.text('Send again for checking')); await settle(t);
    expect([for (final q in shop.sent) q['dry']], ['1', null]);
    expect([shop.sent.last['handle'], shop.sent.last['id'], shop.sent.last['amount'], shop.sent.last['agree'], shop.sent.last['place'], shop.sent.last['permit_no']], ['funding', '954', '8000', '1', 'hospital', 'SB-2026-001']);
    expect(FundingSend.now.value, isNull);
    await open(const FundingFormPage()); // the ready cover follows what the request is for
    await t.scrollUntilVisible(find.text('What is it for? *'), 100, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.drag(find.byType(ListView).first, const Offset(0, 120)); await settle(t);
    await t.tap(find.text('What is it for? *'), warnIfMissed: false); await settle(t);
    await t.tap(find.text('Calamity').last); await settle(t);
    expect(find.descendant(of: find.byType(InputDecorator), matching: find.text('Calamity')), findsOneWidget);
    await t.scrollUntilVisible(find.text('Change photo'), 200, scrollable: find.byType(Scrollable).first);
    shop.verified = false;
    await open(const FundingFormPage());
    expect(find.text('Get Verified first'), findsOneWidget);
    await open(const FundingPage(mine: true));
    await t.scrollUntilVisible(find.textContaining('The bill is not readable'), 200, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Withdraw: GCash is checked, and the amount is asked first', (t) async {
    small(t);
    shop = PagesSample((_) => '', (s) => s);
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const WithdrawPage('wallet')));
    await settle(t);
    for (final p in const ['/wallet/payments', '/settings/funding', '/settings/monetization/payments']) {
      expect(NativeLayerState.show(Uri.parse('https://gokonek.com$p')), true); await settle(t);
      expect(find.byType(WithdrawPage), findsOneWidget, reason: p);
      expect(find.byType(SitePage), findsNothing, reason: p);
      Native.nav.currentState!.pop(); await settle(t);
    }
    final go = find.widgetWithText(FilledButton, 'Withdraw');
    await t.enterText(find.byType(TextField).first, '50'); await t.pump();
    expect(find.text('The least you can withdraw is ₱100.00'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '250'); await t.pump();
    await t.scrollUntilVisible(find.widgetWithText(TextField, 'GCash account name *'), 100, scrollable: find.byType(Scrollable).first); await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'GCash number *'), '12345');
    await t.enterText(find.widgetWithText(TextField, 'GCash account name *'), 'Sample Member'); await t.pump();
    await t.tap(go); await settle(t);
    expect(shop.sent, isEmpty);
    await t.enterText(find.widgetWithText(TextField, 'GCash number *'), '0917 123 4567'); await t.pump();
    await t.tap(go); await settle(t);
    expect(find.text('Withdraw ₱250.00?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Withdraw').last); await settle(t);
    expect([shop.sent.single['amount'], shop.sent.single['method'], shop.sent.single['gcash_number'], shop.sent.single['gcash_name']], ['250.00', 'custom', '0917 123 4567', 'Sample Member']);
    await t.scrollUntilVisible(find.textContaining('Wrong number'), 200, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Watch: upload a video', (t) async {
    small(t);
    GkApi.sample = sample;
    await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: Native.nav, theme: gkTheme(false), home: const BrowsePage('watch')));
    await settle(t);
    await t.tap(find.text('Upload video').last); await settle(t);
    expect(find.byType(ComposePage), findsOneWidget);
    expect(find.text('Choose a video'), findsOneWidget);
    expect(find.text('Record a video'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Chat: an opened picture has Download in its menu', (t) async {
    small(t);
    GkApi.sample = (a, q) async => a == 'chat' ? {...await sample(a, q), 'messages': [message(1, {'text': 'With a picture', 'image': 'https://gokonek.com/x.jpg'}), message(2)]} : sample(a, q);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const ChatPage(chat: 1, to: 9, name: 'Ana')));
    await settle(t);
    await t.longPress(find.text('Message 2')); await settle(t);
    await t.tapAt(const Offset(20, 20)); await settle(t);
    // holding gives no download any more: it is in the small menu of the opened picture
    await t.longPress(find.text('With a picture')); await settle(t);
    expect(find.textContaining('Download'), findsNothing);
    await t.tapAt(const Offset(20, 20)); await settle(t);
    await t.tap(find.byType(PhotoGrid)); await settle(t);
    await t.tap(find.byTooltip('Picture options')); await settle(t);
    await t.tap(find.text('Download')); await settle(t);
    expect(find.text('Saved to your gallery'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('My account: every page opens, settings can be searched, tabs open in place', (t) async {
    small(t);
    final opened = <String>[];
    GkApi.sample = (a, q) async => a == 'page' ? accountSample(q['path']!) ?? await sample(a, q) : sample(a, q);
    // the menu's own link on a phone has something behind the address: it must still open the whole list
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const Scaffold()))));
    expect(NativeLayerState.show(Uri.parse('https://gokonek.com/settings?show_categories')), true); await settle(t);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(NativeLayerState.show(Uri.parse('https://gokonek.com/content/plugins/gk-ai-reply/seller.php')), true); await settle(t);
    expect(find.text('AI auto-reply is ON'), findsOneWidget);
    Native.open = opened.add;
    Future<void> open(Widget w) async { await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: w)); await settle(t); }
    await open(const SettingsPage());
    expect(find.text('Name and basic info'), findsOneWidget);
    expect(find.text('More'), findsNothing); // the website's pages all have a plain name
    await t.enterText(find.byType(TextField), 'password'); await settle(t);
    expect(find.text('Name and basic info'), findsNothing);
    await t.tap(find.text('Password')); await settle(t);
    expect(opened, ['https://gokonek.com/settings/security/password']);
    for (final p in ['/settings?form=1', '/settings/profile', '/settings/storage', '/settings/security/sessions', '/settings/blocking', '/settings/privacy', '/content/plugins/gk-ai-reply/seller.php', '/settings/membership', '/packages', '/statistics', '/support', '/badge-store', '/wallet', '/contacts', '/static/privacy']) {
      await open(SitePage(p));
      expect(t.takeException(), isNull, reason: p);
      expect(find.textContaining('Back To Settings'), findsNothing);
      for (var i = 0; i < 8; i++) { await t.drag(find.byType(ListView).first, const Offset(0, -500), warnIfMissed: false); await t.pump(const Duration(milliseconds: 200)); }
      expect(t.takeException(), isNull, reason: p);
    }
    await open(const SitePage('/support'));
    expect(find.text('I cannot add funds with GCash'), findsOneWidget);
    final solved = find.widgetWithText(ChoiceChip, 'Solved');
    await t.dragUntilVisible(solved, find.ancestor(of: find.widgetWithText(ChoiceChip, 'Open'), matching: find.byType(ListView)).first, const Offset(-60, 0)); await settle(t);
    await t.ensureVisible(solved); await settle(t);
    await t.tap(solved); await settle(t);
    expect(find.text('No tickets here'), findsOneWidget);
    expect(find.text('I cannot add funds with GCash'), findsNothing);
    Native.open = (_) {};
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Chat: unsend, delete for me, delete all, report spam, block, links', (t) async {
    small(t);
    final sent = <String>[], opened = <String>[];
    GkApi.sample = (a, q) async {
      if (a == 'chat') return {...await sample(a, q), 'key': 'k', 'tools': true, 'chat': {'id': 1, 'name': 'Ana', 'avatar': '', 'group': false, 'uid': 9, 'online': true, 'web': false, 'link': 'https://gokonek.com/messages/1'}, 'messages': [message(1), message(2, {'unsend': 4102444800}), message(3, {'text': 'https://gokonek.com/market'})]};
      if (a == 'post' && '${q['path']}'.endsWith('/chat/actions.php') && q['action'] != null) { sent.add('${q['do']} ${q['action']} ${q['message_id'] ?? ''}'.trim()); return {'gb_ok': true}; }
      return sample(a, q);
    };
    Native.open = opened.add;
    Future<void> open() async { await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: const Scaffold())); final n = t.state<NavigatorState>(find.byType(Navigator)); n.push(MaterialPageRoute<void>(builder: (_) => const ChatPage(chat: 1, to: 9, name: 'Ana'))); await settle(t); }
    Future<void> hold(String text, String pick, [String? yes]) async {
      await t.longPress(find.text(text)); await settle(t);
      await t.ensureVisible(find.text(pick)); await t.tap(find.text(pick)); await settle(t);
      if (yes != null) { await t.tap(find.widgetWithText(FilledButton, yes)); await settle(t); }
    }
    await open();
    await t.tap(find.text('https://gokonek.com/market', findRichText: true));
    expect(opened, ['https://gokonek.com/market']);
    await t.longPress(find.text('Message 2')); await settle(t);
    expect(find.text('Report spam'), findsNothing); // your own
    expect(find.text('Block'), findsNothing);
    await t.tap(find.text('Unsend for everyone')); await settle(t);
    await hold('Message 1', 'Report spam', 'Report');
    await hold('Message 1', 'Delete for me');
    await open();
    await hold('Message 1', 'Block', 'Block');
    expect(find.byType(ChatPage), findsNothing);
    await open();
    await hold('Message 1', 'Delete all', 'Delete all');
    expect(find.byType(ChatPage), findsNothing);
    expect(sent, ['gb_privacy unsend 2', 'gk_message report 1', 'gk_message hide 1', 'gb_privacy block', 'gk_message clear']);
    expect(t.takeException(), isNull);
    Native.open = (_) {};
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('My Day: the picture and name open the profile; a highlight opens', (t) async {
    small(t);
    GkApi.sample = (a, q) async => q['do'] == 'hl_items' ? {'highlight': {'id': 1, 'user_id': 9, 'title': 'Trip', 'items': [{'media_id': 1000000077, 'type': 'photo', 'src': '', 'preview': '', 'text': 'Hello highlight', 'time': '', 'music': null}]}} : q['do'] == 'hl_list' ? {'highlights': [{'id': 1, 'title': 'Trip', 'cover': '', 'count': 1}]} : sample(a, q);
    dayWatched.clear();
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: StoryPage([{...days().first, 'uid': 9}], 0, plus: plus)));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('who')));
    await settle(t);
    expect(find.byType(ProfilePage), findsOneWidget);
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: const ProfilePage(id: 9)));
    await settle(t);
    await t.scrollUntilVisible(find.text('Trip'), 100, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Trip'));
    await settle(t);
    await t.tap(find.text('Trip'));
    await settle(t);
    expect(find.text('Hello highlight'), findsOneWidget);
    expect(find.byTooltip('React 🌟'), findsNothing); // the website did not say that this member can
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('My Day and highlights: Superlike and Happy New Year, with a tap or held for 2 seconds', (t) async {
    small(t);
    partyClock = () => DateTime.utc(2026, 12, 28);
    addTearDown(() => partyClock = DateTime.now);
    final sent = <String>[];
    var own = false;
    GkApi.sample = (a, q) async {
      if (q['do'] == 'p_react') { sent.add('${q['emoji']} ${q['media_id']} ${q['hl']}'); return {'ok': true}; }
      if (q['do'] == 'p_viewers') return {'ok': true, 'count': 2, 'answers': [], 'people': [{'name': 'Ana', 'url': '/ana', 'pic': '', 'react': '🌟', 'ago': '1m'}, {'name': 'Ben', 'url': '/ben', 'pic': '', 'react': null, 'ago': '2m'}]};
      if (q['do'] == 'hl_items') return {'owner': own, 'can': !own, 'faces': ['❤️', '🌟', '🎆'], 'highlight': {'id': 4, 'user_id': 9, 'title': 'Trip', 'items': [{'media_id': 1000000077, 'type': 'photo', 'src': '', 'preview': '', 'text': 'Hello highlight', 'time': '', 'music': null, 'react': null, 'sent': own ? ['🌟'] : []}]}};
      if (q['do'] == 'hl_list') return {'highlights': [{'id': 4, 'title': 'Trip', 'cover': '', 'count': 1}]};
      return sample(a, q);
    };
    Future<void> hold(int ms) async { final g = await t.startGesture(const Offset(180, 250)); await t.pump(const Duration(milliseconds: 600)); await t.pump(Duration(milliseconds: ms - 600)); await g.up(); await t.pump(const Duration(milliseconds: 50)); }
    Future<void> open() async {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: Scaffold(body: Highlights(9, name: 'Ana', avatar: '', mine: own))));
      await settle(t);
      await t.tap(find.text('Trip')); await t.pump(); await t.pump(const Duration(milliseconds: 500));
    }
    // My Day: a short hold is only a pause, 2 seconds is a Superlike
    dayWatched.clear();
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: StoryPage([{...days().first, 'uid': 9}], 0, plus: {...plus, 'faces': ['❤️', '🌟', '🎆']})));
    await t.pump(const Duration(milliseconds: 500));
    await hold(1500);
    expect(sent, isEmpty);
    await hold(2200);
    expect(sent.single, startsWith('🌟'));
    expect(sent.single, endsWith('null'));
    await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 8));
    sent.clear();
    // a highlight of a friend
    await open();
    await hold(2200);
    expect(sent, ['🌟 1000000077 4']);
    await t.tap(find.byTooltip('React 🎆')); await t.pump(const Duration(milliseconds: 100));
    expect(sent.last, '🎆 1000000077 4');
    await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 9));
    // my own: who reacted, and nothing to react with
    own = true;
    await open();
    expect(find.byTooltip('React 🌟'), findsNothing);
    await t.tap(find.textContaining('Reactions')); await t.pump(); await t.pump(const Duration(milliseconds: 600));
    expect(find.text('1 reaction'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Ben'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 9));
    StarSeen.reset();
  });

  testWidgets('My profile: who can see each line', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    var see = <Json>[for (final k in const ['work', 'city', 'bio']) {'k': k, 'name': k == 'bio' ? long : 'The $k', 'v': 'public'}];
    GkApi.sample = (a, q) async {
      if (a == 'post' && '${q['path']}'.endsWith('/profile_privacy.php')) {
        sent.add(q);
        see = [for (final x in see) {...x, if (q['item'] == 'all' || q['item'] == x['k']) 'v': q['level']}];
        return {'ok': true, 'items': see};
      }
      final j = await sample(a, q);
      return a != 'profile' ? j : {...j, 'user': <String, dynamic>{...(j['user'] as Map), 'rel': 'me', 'about': [['work', 'Owner at', long, 'work', 'public'], ['city', 'Lives in', 'Tagaytay City', 'city', 'public']], 'see': see}};
    };
    await t.pumpWidget(MaterialApp(key: UniqueKey(), navigatorKey: Native.nav, theme: gkTheme(true), home: const ProfilePage(id: 9)));
    await settle(t);
    final all = find.byType(Scrollable).first, b = find.byTooltip('The city: Public. Change who can see it');
    await t.scrollUntilVisible(b, 80, scrollable: all); await t.ensureVisible(b); await settle(t);
    await t.tap(b); await settle(t);
    await t.tap(find.text('Only me')); await settle(t);
    expect(sent.single, containsPair('item', 'city'));
    expect(sent.single, containsPair('level', 'me'));
    expect(find.byTooltip('The city: Only me. Change who can see it'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.ensureVisible(find.text('Who can see my info')); await settle(t);
    await t.tap(find.text('Who can see my info')); await settle(t);
    expect(find.text('Set all at once'), findsOneWidget);
    await t.tap(find.text('Friends').first); await settle(t);
    expect(sent.last, containsPair('item', 'all'));
    expect(see.every((x) => x['v'] == 'friends'), isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('My profile: My Day, about, friends, highlights, photos and reels', (t) async {
    small(t);
    GkApi.sample = (a, q) async {
      if (a != 'profile') return sample(a, q);
      if (q['f'] == 'reel') return {'ok': true, 'more': false, 'posts': [post(20, {'video': {'thumb': '', 'src': '', 'kind': 'reel', 'vid': 1}})]};
      final j = await sample(a, q);
      return {...j, 'user': <String, dynamic>{...(j['user'] as Map), 'rel': 'me', 'about': [['work', 'Owner at', long], ['city', 'Lives in', 'Tagaytay City'], ['date', 'Joined', 'October 2026']], 'people': [for (var i = 1; i < 6; i++) {'id': i, 'title': long, 'image': ''}], 'day': {...days(mine: true).first, 'uid': 9}, 'story': plus}};
    };
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(true), home: const ProfilePage(id: 9)));
    await settle(t);
    expect(t.takeException(), isNull);
    for (final x in ['Change cover', 'Change photo']) { expect(find.byTooltip(x), findsOneWidget); }
    await t.tap(find.byKey(const ValueKey('face')));
    await settle(t);
    await t.tap(find.text('See My Day'));
    await settle(t);
    expect(find.byType(StoryPage), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await settle(t);
    final all = find.byType(Scrollable).first;
    for (final x in ['About', 'Friends', 'Highlights', "What's on your mind?"]) { await t.scrollUntilVisible(find.text(x), 80, scrollable: all); }
    await t.drag(all, const Offset(0, 3000));
    await settle(t);
    await t.ensureVisible(find.text('Reels'));
    await t.tap(find.text('Reels'));
    await settle(t);
    await t.scrollUntilVisible(find.byIcon(Icons.play_circle_fill), 80, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await settle(t);
    await t.ensureVisible(find.text('Photos'));
    await t.tap(find.text('Photos'));
    await settle(t);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('Menu: one Settings', (t) async {
    small(t);
    late BuildContext at;
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) { at = c; return const Scaffold(); })));
    showAppMenu(at, links: const [MenuLink('Settings', Icons.settings, 'https://gokonek.com/settings/')], open: (_) {}, dark: ValueNotifier(false), onDark: () {});
    await settle(t);
    await t.scrollUntilVisible(find.text('Settings'), 120, scrollable: find.byType(Scrollable).last);
    expect(find.text('Settings'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Share a post to other apps', (t) async {
    small(t);
    GkApi.sample = sample;
    final went = <String>[];
    Native.launch = (u) async { went.add(u); return !u.startsWith('viber'); };
    Native.shareText = (x) async { went.add('all: ${x.split('\n').last}'); return true; };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PostPage(id: 2)));
    await settle(t);
    Future<void> to(String app) async { await t.tap(find.byTooltip('Share')); await settle(t); await t.ensureVisible(find.text(app)); await settle(t); await t.tap(find.text(app)); await settle(t); }
    for (final app in ['Facebook', 'Messenger', 'WhatsApp', 'More apps', 'Viber']) { await to(app); }
    expect(find.textContaining('Viber is not on this phone'), findsOneWidget);
    expect(went.first, 'https://www.facebook.com/sharer/sharer.php?u=https%3A%2F%2Fgokonek.com%2Fposts%2F2');
    expect(went[1], startsWith('fb-messenger://share/?link=https%3A'));
    expect(went[3], 'all: https://gokonek.com/posts/2');
    expect(went.length, 5);
    expect(canShare('https://gokonek.com/blogs/12/title'), isTrue);
    expect(canShare('https://gokonek.com/goauto/listing/5'), isTrue);
    expect(canShare('https://gokonek.com/goproperty/dashboard'), isFalse);
    expect(canShare('https://gokonek.com/settings/profile'), isFalse);
    expect(t.takeException(), isNull);
    Native.launch = (_) async => true;
    Native.shareText = (_) async => true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('An opened picture: a small menu with Download, and Delete for its owner', (t) async {
    small(t);
    final sent = <String>[];
    GkApi.sample = (a, q) async { if (a == 'post') sent.add('${q['do']} ${q['id']}'); return sample(a, q); };
    final p = <String, dynamic>{'id': 72, 'type': 'photos', 'name': 'Ana', 'avatar': '', 'text': '', 'own': true, 'photos': ['https://gokonek.com/a.jpg', 'https://gokonek.com/b.jpg'], 'pics': [501, 502], 'likes': 0, 'comments': 0, 'shares': 0, 'mine': '', 'ago': 5};
    var hidden = false;
    Future<void> card() async { await t.pumpWidget(const SizedBox()); await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: SingleChildScrollView(child: PostCard(p, changed: () {}, onHidden: () => hidden = true))))); await settle(t); }
    await card();
    expect(find.byTooltip('Picture options'), findsNothing); // nothing on the picture on the wall
    await t.tapAt(t.getTopLeft(find.byType(PhotoGrid)) + const Offset(40, 40)); await settle(t);
    await t.tap(find.byTooltip('Picture options').first); await settle(t);
    expect(find.text('Download'), findsOneWidget);
    await t.tap(find.text('Delete')); await settle(t);
    expect(find.text('Delete this picture?'), findsOneWidget);
    await t.tap(find.text('Cancel')); await settle(t);
    expect(sent, isEmpty);
    await t.tap(find.byTooltip('Picture options').first); await settle(t);
    await t.tap(find.text('Delete')); await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Delete')); await settle(t);
    expect(sent, ['delete_photo 501']);
    expect(p['photos'], ['https://gokonek.com/b.jpg']);
    expect(find.byTooltip('Picture options'), findsOneWidget); // the other one stays open
    // the last one of a post with no words: the post goes too
    await t.tap(find.byTooltip('Picture options')); await settle(t);
    await t.tap(find.text('Delete')); await settle(t);
    expect(find.text('Delete this post?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Delete')); await settle(t);
    expect(sent.last, 'delete_post 72');
    expect(hidden, isTrue);
    expect(find.byTooltip('Picture options'), findsNothing);
    // a post of somebody else: Download only
    p..['own'] = false..['photos'] = ['https://gokonek.com/a.jpg']..['pics'] = null;
    await card();
    await t.tap(find.byType(PhotoGrid)); await settle(t);
    await t.tap(find.byTooltip('Picture options')); await settle(t);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Superlike: stars when it is given, once when it is opened, never for another reaction', (t) async {
    small(t);
    StarSeen.reset();
    final stars = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Burst');
    GkApi.sample = (a, q) async => sample(a, q);
    final p = post(77, {'likes': 3, 'top': ['super'], 'stars': 1}), plain = post(78, {'likes': 3, 'top': ['like']});
    Future<void> show(Json x) async { await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: SingleChildScrollView(child: PostCard(x, changed: () {}))))); for (var i = 0; i < 6; i++) { await t.pump(const Duration(milliseconds: 100)); } }
    Future<void> clear() async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 4)); }
    await show(p);
    expect(stars, findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pump();
    expect(stars, findsNothing); // it goes away by itself
    await clear();
    await show(p);
    expect(stars, findsNothing); // celebrated already
    await clear();
    await show({...p, 'stars': 2});
    expect(stars, findsOneWidget); // one more came
    await clear();
    await show(plain);
    expect(stars, findsNothing);
    final x = t.element(find.byType(PostCard));
    doReact(x, plain, 'love', () {});
    await t.pump(const Duration(milliseconds: 50));
    expect(stars, findsNothing);
    await t.pump(const Duration(milliseconds: 300));
    doReact(x, plain, 'super', () {});
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(stars, findsOneWidget);
    expect((plain['stars'], StarSeen.has('p78', 1)), (1, true));
    expect(starsIn([['👍', 2], ['🌟', 3]]), 3);
    expect(t.takeException(), isNull);
    await clear();
    StarSeen.reset();
  });

  testWidgets('Happy New Year: fireworks when given and when opened; a heart from January 2', (t) async {
    small(t);
    StarSeen.reset();
    addTearDown(() => partyClock = DateTime.now);
    partyClock = () => DateTime.utc(2027, 1, 1, 15, 59);
    expect(reactions.keys.take(4), ['like', 'love', 'super', 'newyear']);
    final sky = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Hanabi');
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post' && '${q['path']}'.endsWith('/posts/reaction.php')) sent.add(q); return sample(a, q); };
    final p = post(87, {'likes': 1, 'top': ['newyear'], 'party': 1});
    Future<void> show(Json x) async { await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: SingleChildScrollView(child: PostCard(x, changed: () {}))))); for (var i = 0; i < 8; i++) { await t.pump(const Duration(milliseconds: 100)); } }
    await show(p);
    expect(find.textContaining('🎆'), findsOneWidget);
    expect(sky, findsOneWidget);
    for (var i = 0; i < 85; i++) { await t.pump(const Duration(milliseconds: 100)); }
    expect(sky, findsNothing);
    final plain = post(88, {'likes': 1, 'top': ['like']});
    await show(plain);
    doReact(t.element(find.byType(PostCard)), plain, 'newyear', () {});
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(sky, findsOneWidget);
    expect((plain['party'], sent.single['reaction']), (1, 'newyear'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 9));
    partyClock = () => DateTime.utc(2027, 1, 1, 16);
    expect(reactions.containsKey('newyear'), isFalse);
    expect(t.takeException(), isNull);
    StarSeen.reset();
  });

  testWidgets('Posts: hold React for Superlike and more', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post' && '${q['path']}'.endsWith('/posts/reaction.php')) sent.add(q); return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PostPage(id: 1)));
    await settle(t);
    await t.scrollUntilVisible(find.text('React'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await t.longPress(find.text('React'));
    await settle(t);
    for (final n in ['Like', 'Love', 'Superlike', 'Fire', 'Cool']) { expect(find.byTooltip(n), findsOneWidget); }
    await t.tap(find.byTooltip('Superlike'));
    await settle(t);
    expect(find.text('Superlike'), findsOneWidget);
    expect('${sent.single['do']} ${sent.single['reaction']}', 'react_post super');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Hold 2 seconds: a Superlike on a post, its picture, a comment and a message', (t) async {
    small(t);
    final sent = <String>[];
    Future<void> hold(Finder f) async {
      final g = await t.startGesture(t.getCenter(f));
      await t.pump(const Duration(milliseconds: 700));
      expect(find.text('Keep holding'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1000));
      expect(find.text('Keep holding'), findsOneWidget); // not yet
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Keep holding'), findsNothing);
      await g.up();
      await settle(t);
      expect(find.byTooltip('Superlike'), findsNothing); // no sheet of faces
    }
    var post = <String, dynamic>{};
    GkApi.sample = (a, q) async {
      if (a == 'post' && '${q['path']}'.endsWith('/posts/reaction.php')) sent.add('${q['do']} ${q['reaction']}');
      if (a == 'post' && q['do'] == 'react') sent.add('chat ${q['reaction']}');
      final r = await sample(a, q);
      if (a == 'chat') return {...r, 'messages': [message(1), message(2)]};
      return r;
    };
    Json p() => post = {'id': 71, 'type': 'post', 'name': 'Ana', 'avatar': '', 'text': 'A picture', 'photos': ['https://gokonek.com/x.jpg'], 'likes': 0, 'comments': 0, 'shares': 0, 'mine': '', 'ago': 5};
    Future<void> card() async { await t.pumpWidget(const SizedBox()); await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: SingleChildScrollView(child: PostCard(p(), changed: () {}))))); await settle(t); }
    await card();
    await t.ensureVisible(find.text('React')); await settle(t);
    await hold(find.text('React'));
    expect(sent, ['react_post super']);
    expect(post['mine'], 'super');
    // held again: only the stars, it is not taken off
    await hold(find.text('Superlike'));
    expect(sent.length, 1);
    await card();
    await hold(find.byType(PhotoGrid));
    expect(sent, ['react_post super', 'react_post super']);
    // a short hold on the picture: the faces, like on the React button
    await t.longPress(find.byType(PhotoGrid)); await settle(t);
    expect(find.byTooltip('Superlike'), findsOneWidget);
    await t.tapAt(const Offset(20, 20)); await settle(t);
    await t.pumpWidget(const SizedBox());
    sent.clear();
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PostPage(id: 1)));
    await settle(t);
    await t.scrollUntilVisible(find.text('Comment 1'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await hold(find.text('Comment 1'));
    expect(sent, ['react_comment super']);
    await t.pumpWidget(const SizedBox());
    sent.clear();
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const ChatPage(chat: 1, to: 9, name: 'Ana')));
    await settle(t);
    await hold(find.text('Message 1'));
    expect(sent, ['chat super']);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    StarSeen.reset();
  });

  testWidgets('My Day: seen or new', (t) async {
    small(t);
    Json day(Map extra, {bool mine = false}) => {...days(mine: mine).first, 'items': [for (final m in days().first['items'] as List) {...(m as Map), 'id': (m['id'] as int) + 900}], 'extra': extra};
    dayWatched.clear();
    expect(daySeen(day({'901': {'seen': true}, '902': {'seen': true}})), isTrue);
    expect(daySeen(day({'901': {'seen': true}, '902': {'st': []}})), isFalse);
    expect(daySeen(day({'901': {'seen': true}, '902': {'seen': true}}, mine: true)), isFalse);
    // opens at the part not watched yet, and then the whole of it was watched
    final s = day({'901': {'seen': true}, '902': {'st': []}});
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: StoryPage([s], 0, plus: plus)));
    await settle(t);
    expect(dayWatched, {902});
    expect(daySeen(s), isTrue);
    dayWatched.clear();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('My Day: one-tap replies', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (q['do'] == 'p_reply') sent.add(q); return sample(a, q); };
    for (final adult in [false, true]) {
      dayWatched.clear(); // or the second one opens at the next part
      final l = [{...days().first, 'extra': {'1': {'adult': adult, 'st': []}, '2': {'st': []}}}];
      await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: StoryPage(l, 0, plus: plus, key: ValueKey(adult))));
      await settle(t);
      expect(find.text('Sexy! 🔥'), adult ? findsOneWidget : findsNothing); // only when both are known to be adults
      await t.tap(find.text(adult ? 'Sexy! 🔥' : 'Happy for you! 🎉'));
      for (var i = 0; i < 3; i++) { await t.pump(const Duration(milliseconds: 300)); }
      expect(find.text('Reply sent to Messages'), findsOneWidget);
      expect(t.takeException(), isNull);
    }
    expect([for (final q in sent) q['text']], ['Happy for you! 🎉', 'Sexy! 🔥']);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('My Day: how long it stays up', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post' && '${q['path']}'.endsWith('/posts/story.php')) sent.add(q); return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const StoryCompose()));
    await settle(t);
    await t.tap(find.text('Text'));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Hello');
    await settle(t);
    await t.scrollUntilVisible(find.text('7 days'), 200, scrollable: find.byType(Scrollable).first);
    await settle(t);
    for (final w in ['1 hour', '6 hours', '24 hours', '7 days']) { expect(find.text(w), findsOneWidget); }
    await t.ensureVisible(find.text('7 days'));
    await settle(t);
    await t.tap(find.text('7 days'));
    await settle(t);
    await t.tap(find.text('Share'));
    await settle(t);
    expect((jsonDecode(sent.single['gostory_opts']!) as Map)['hours'], 168);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Comments and polls', (t) async {
    small(t);
    final p = post(9, {'poll': [{'id': 1, 'text': 'Yes', 'votes': 3, 'mine': true}, {'id': 2, 'text': 'No', 'votes': 1, 'mine': false}]});
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: PollBox(p, onChanged: () {}))));
    await t.tap(find.text('No'));
    await settle(t);
    expect(find.text('50%'), findsNWidgets(2));
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PostPage(id: 1)));
    await settle(t);
    for (var i = 0; i < 10 && find.textContaining('See more replies').hitTestable().evaluate().isEmpty; i++) { await t.drag(find.byType(CustomScrollView), const Offset(0, -200)); await t.pump(const Duration(milliseconds: 300)); }
    await t.tap(find.textContaining('See more replies').hitTestable().first);
    await settle(t);
    expect(find.text('Comment 21'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Long forms: steps, rules, places, photos', (t) async {
    small(t);
    final form = <String, dynamic>{'kind': 'post', 'url': 'https://gokonek.com/goauto/post', 'title': 'x', 'files': false, 'buttons': [{'n': 'action', 'v': 'publish', 'label': 'Publish listing'}, {'n': 'action', 'v': 'draft', 'label': 'Save draft'}], 'fields': [
      {'n': '', 'type': 'head', 'label': 'What', 'first': true, 'help': long}, {'n': 'kind', 'type': 'pick', 'label': 'Kind', 'v': 'vehicle', 'opts': [['vehicle', 'Vehicle'], ['part', 'Part']]}, {'n': 'title', 'type': 'text', 'label': 'Ad title', 'v': '', 'req': true}, {'n': 'fit_brand[]', 'type': 'text', 'label': 'Fits', 'v': '', 'when': [['kind', ['part'], false]]},
      {'n': '', 'type': 'head', 'label': 'Where', 'first': true}, {'n': 'region', 'type': 'pick', 'label': 'Region', 'v': '04', 'opts': [['04', 'CALABARZON']]}, {'n': 'province', 'type': 'pick', 'label': 'Province', 'v': '', 'opts': [['', 'Select']], 'load': {'from': 'region', 'url': 'https://gokonek.com/goauto/api/locations?type=p&parent='}}, {'n': 'more', 'type': 'text', 'label': 'More', 'v': '', 'fold': 'Other specs'}, {'n': 'areas[]', 'type': 'areas', 'label': 'Areas', 'v': [['1', long]], 'opts': [], 'url': 'https://gokonek.com/x?'},
      {'n': '', 'type': 'head', 'label': 'Photos', 'first': true}, {'n': 'photo_order[]', 'type': 'gallery', 'label': 'Photos', 'v': [['5', 'https://example.com/a.jpg']], 'up': 'https://gokonek.com/goauto/api/upload', 'with': {'token': 'a'}, 'max': 20}, {'n': '_token', 'type': 'hidden', 'v': 'z'},
    ]};
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: FormPage(form: form)));
    await settle(t);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(find.text('Fits'), findsNothing);
    await t.tap(find.text('Continue'));
    await settle(t);
    expect(find.text('Please fill this in'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Fortuner');
    await t.tap(find.text('Continue'));
    await settle(t);
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(find.text('Other specs'), findsOneWidget);
    await t.tap(find.text('Continue'));
    await settle(t);
    expect(find.text('Publish listing'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('A note is written as the website keeps it', (t) async {
    small(t);
    Map<String, String>? sent;
    GkApi.sample = (a, q) async { if (a == 'notes' && q['do'] == 'save') sent = q; return sample(a, q); };
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, theme: gkTheme(false), home: const Scaffold()));
    nav.currentState!.push(MaterialPageRoute(builder: (_) => const NotePage(1)));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Milk'), 'Milk <2>');
    await nav.currentState!.maybePop();
    await settle(t);
    expect(sent?['body'], '<h2>Buy</h2><ul class="gn-check"><li data-done="1">Rice &amp; eggs</li><li>Milk &lt;2&gt;</li></ul><p>One</p><p>Two</p><ul><li>dot</li></ul>');
    expect(sent?['version'], '3');
    expect(t.takeException(), isNull);
  });

  testWidgets('GoMatch: like makes a match, then a message', (t) async {
    small(t);
    extra = RoomSample((_) => '', (x) => x);
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const MatchPage()));
    await settle(t);
    expect(find.text('Aira, 26'), findsOneWidget);
    await t.tap(find.byTooltip('Like'));
    await settle(t);
    expect(find.text("It's a match!"), findsOneWidget);
    await t.tap(find.text('Say hello'));
    await settle(t);
    await t.enterText(find.byType(TextField), 'Kumusta');
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    expect(find.text('Kumusta'), findsOneWidget);
    Native.nav.currentState!.pop();
    await settle(t);
    await t.drag(find.text('Marites, 29'), const Offset(-600, 0));
    await settle(t);
    expect(find.text('Paolo, 28'), findsOneWidget);
    expect(find.text('Marites, 29'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Group chat: send, react, edit; a channel is read only', (t) async {
    small(t);
    extra = RoomSample((_) => '', (x) => x);
    await t.pumpWidget(MaterialApp(navigatorKey: Native.nav, theme: gkTheme(false), home: const RoomsPage()));
    await settle(t);
    await t.tap(find.text('Tagaytay Riders'));
    await settle(t);
    await t.enterText(find.byType(TextField), 'Kita tayo bukas');
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    await t.longPress(find.text('Kita tayo bukas'));
    await settle(t);
    await t.tap(find.text('Edit'));
    await settle(t);
    await t.enterText(find.byType(TextField), 'Kita tayo sa Linggo');
    await t.pump();
    await t.tap(find.byTooltip('Save'));
    await settle(t);
    expect(find.text('Kita tayo sa Linggo'), findsOneWidget);
    await t.longPress(find.text('Kita tayo sa Linggo'));
    await settle(t);
    await t.tap(find.text('😂'));
    await settle(t);
    expect(find.text('😂 1'), findsOneWidget);
    Native.nav.currentState!.pop();
    await settle(t);
    await t.tap(find.text('GoKonek Balita'));
    await settle(t);
    expect(find.text('Only admins write in this channel'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('GoBudget: add an expense, look at bills, savings and debts', (t) async {
    small(t);
    extra = RoomSample((_) => '', (x) => x);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const BudgetPage()));
    await settle(t);
    await t.tap(find.byType(FloatingActionButton));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Amount'), '150');
    await t.enterText(find.widgetWithText(TextField, 'Note (optional)'), 'Kape');
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(t);
    for (var i = 0; i < 8 && find.textContaining('Kape').evaluate().isEmpty; i++) { await t.drag(find.byType(ListView).last, const Offset(0, -250)); await t.pump(const Duration(milliseconds: 200)); }
    expect(find.textContaining('Kape'), findsOneWidget);
    for (final (tab, text) in const [('Bills', 'Kuryente'), ('Savings', 'Bagong laptop'), ('Debts', 'Paolo owes me')]) { await t.ensureVisible(find.text(tab).first); await settle(t); await t.tap(find.text(tab).first); await settle(t); expect(find.text(text), findsOneWidget); }
    expect(t.takeException(), isNull);
  });

  testWidgets('Live Map: hide me, and ask before sharing again', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'map') sent.add(q); return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const LiveMapPage()));
    await settle(t);
    expect(find.text('You are on the map'), findsOneWidget);
    await t.tap(find.byType(Switch));
    await settle(t);
    expect(find.text('You are hidden'), findsWidgets);
    await t.tap(find.byType(Switch));
    await settle(t);
    expect(find.text('Share my location?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await settle(t);
    expect(sent.where((q) => q['do'] == 'save_preferences').length, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Marketplace: import a post, then publish it', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    Json answer = {'message': 'We cannot open that link.', 'left': 5};
    GkApi.sample = (a, q) async { if (a == 'post') sent.add(q); return q['do'] == 'import' ? answer : sample(a, q); };
    /* a long page only builds what is near the screen: go to the top, then down until it is there */
    Future<void> look(Finder f) async {
      final l = find.byType(ListView).last;
      if (f.evaluate().isEmpty) { await t.drag(l, const Offset(0, 4000)); await settle(t); }
      for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) { await t.drag(l, const Offset(0, -200)); await settle(t); }
      await t.ensureVisible(f.first);
      await settle(t);
    }
    Future<void> tap(Finder f) async { await look(f); await t.tap(f); await settle(t); }
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const SellPage()))));
    await settle(t);
    await tap(find.text('Import Listing'));
    await tap(find.text('Tagalog'));
    expect(find.textContaining('Kopyahin ang text'), findsOneWidget);
    await tap(find.text('Fill in my form'));
    expect(find.textContaining('Paste a link or the text'), findsOneWidget);
    await look(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'https://facebook.com/x');
    await tap(find.text('Fill in my form'));
    expect(find.textContaining('Please confirm'), findsOneWidget);
    expect(sent, isEmpty);
    await tap(find.byType(Checkbox));
    await tap(find.text('Fill in my form'));
    expect(find.text('We cannot open that link.'), findsOneWidget);
    answer = {'ok': 1, 'left': 4, 'item': {'name': 'Vios', 'else': {'t': 'Vehicles and parts', 'n': 'GoAuto', 'u': 'https://gokonek.com/goauto'}}};
    await tap(find.text('Fill in my form'));
    await look(find.text('Open GoAuto'));
    answer = {'ok': 1, 'left': 3, 'item': {'name': 'Acer Aspire 5', 'price': null, 'status': 'old', 'quantity': 0, 'location': 'Tagaytay City', 'text': 'Makinis pa', 'several': true, 'cat': 2, 'specs': {'Brand': 'Acer', 'Delivery': 'Pick up; Bus'}, 'else': null, 'photos': []}};
    await tap(find.text('Fill in my form'));
    await look(find.text('Your form is filled in.'));
    expect(find.textContaining('please fill in: Price'), findsOneWidget);
    expect(find.textContaining('use Import Many'), findsOneWidget);
    expect(t.takeException(), isNull);
    Finder field(String label) => find.ancestor(of: find.textContaining(label), matching: find.byType(TextField));
    await look(field('Price'));
    await t.enterText(field('Price').first, '18500');
    sent.clear();
    await tap(find.text('Publish'));
    final p = jsonDecode(sent.first['product']!) as Map;
    expect([p['name'], p['price'], p['status'], p['quantity'], p['category']], ['Acer Aspire 5', '18500', 'old', '1', '2']);
    expect(p['custom_fields_json'], contains('Pick up; Bus'));
    expect(p['message'], allOf(startsWith('Makinis pa'), contains('#Acer'), contains('#Tagaytay'), contains('#ForSalePH')));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Shared from another app: sell it or post it, then Import Many has it ready', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async {
      if (a == 'read' && q['drafts'] == '1') return {'list': []};
      if (a == 'post') { sent.add(q); if (q['do'] == 'many_split') return {'ok': 1, 'left': 5, 'cut': 0, 'items': [{'title': 'A', 'text': 'Printer 5,500'}]}; }
      return sample(a, q);
    };
    String? pick = 'none';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => TextButton(onPressed: () async => pick = await ShareIn.ask(c, photos: 2), child: const Text('go')))));
    await t.tap(find.text('go'));
    await settle(t);
    expect(find.textContaining('these pictures'), findsOneWidget);
    await t.tap(find.text('Sell in the Marketplace'));
    await settle(t);
    expect(pick, 'sell');
    expect([ShareIn.isLink('https://fb.com/x'), ShareIn.isLink('Printer https://fb.com/x')], [true, false]);
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const ManyPage(shots: [['a.jpg', 'b.jpg'], ['c.jpg']], text: 'Printer 5,500')))));
    await settle(t);
    expect(find.byTooltip('Remove screenshot'), findsNWidgets(2)); // the two parts of a long one are one picture
    final go = find.text('Find my products');
    await t.ensureVisible(go);
    await settle(t);
    await t.tap(go);
    await settle(t);
    expect(sent.first['text'], 'Printer 5,500');
    expect(sent.any((q) => q['do'] == 'import' && q['draft'] == '1'), isTrue);
    await t.pumpWidget(const SizedBox());
    GkApi.sample = (a, q) async => q['import'] == '1' ? {'on': false} : sample(a, q);
    await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const ManyPage(text: 'Printer 5,500')))));
    await settle(t);
    expect(find.text('Get verified'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Marketplace: Import Many, from text to drafts to a published product', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    var tries = 0;
    Json draft(int id, String name, {Object? price}) => {'id': id, 'name': name, 'price': price, 'status': 'old', 'quantity': 0, 'location': 'Silang', 'text': 'Walang sira', 'cat': 2, 'cat_name': 'Laptops', 'specs': {'Brand': 'Acer', 'Delivery': 'Pick up'}, 'else': null, 'photos': []};
    GkApi.sample = (a, q) async {
      if (a == 'read' && q['drafts'] == '1') return {'list': [{'id': 9, 'name': 'Toyota Vios', 'price': 380000, 'cat': 0, 'cat_name': '', 'location': '', 'text': '', 'else': {'n': 'GoAuto', 'u': 'https://gokonek.com/goauto', 't': 'Vehicles and parts'}}]};
      if (a != 'post') return sample(a, q);
      sent.add(q);
      if (q['do'] == 'many_split') return {'ok': 1, 'left': 2, 'cut': 1, 'items': [{'title': 'A', 'text': 'Acer 18,500'}, {'title': 'B', 'text': 'Broken'}]};
      if (q['do'] == 'import') return q['text'] == 'Broken' && tries++ == 0 ? {'message': 'no'} : {'ok': 1, 'left': 1, 'draft': q['text'] == 'Broken' ? draft(11, 'Drill') : draft(10, 'Acer Aspire 5', price: 18500)};
      if (q['do'] == 'draft_off') return {'ok': 1};
      return sample(a, q);
    };
    Future<void> look(Finder f) async {
      final l = find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical).last;
      if (f.evaluate().isEmpty) { await t.drag(l, const Offset(0, 4000)); await settle(t); }
      for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) { await t.drag(l, const Offset(0, -200)); await settle(t); }
      await t.ensureVisible(f.first);
      await settle(t);
    }
    Future<void> tap(Finder f) async { await look(f); await t.tap(f.first); await settle(t); }
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const ManyPage()))));
    await settle(t);
    await tap(find.text('Tagalog'));
    expect(find.textContaining('Maglagay ng mga screenshot'), findsOneWidget);
    await tap(find.text('Find my products'));
    await look(find.textContaining('Add screenshots, or paste'));
    await look(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'Acer 18,500 at Broken');
    await tap(find.text('Find my products'));
    await look(find.textContaining('1 draft is ready below'));
    expect(find.textContaining('1 more was left out'), findsOneWidget);
    await tap(find.text('Try again'));
    await look(find.text('My drafts (3)'));
    await look(find.text('Drill'));
    expect(find.textContaining('No price yet'), findsOneWidget);
    await look(find.text('Open GoAuto'));
    await look(find.text('Acer Aspire 5'));
    expect(find.textContaining('₱18,500'), findsOneWidget);
    expect(t.takeException(), isNull);
    final card = find.ancestor(of: find.text('Acer Aspire 5'), matching: find.byType(Card)).first;
    await tap(find.descendant(of: card, matching: find.text('Add photos and publish')));
    await look(find.text('Your form is filled in.'));
    sent.clear();
    await tap(find.text('Publish'));
    final p = jsonDecode(sent.first['product']!) as Map;
    expect([p['name'], p['price'], p['category']], ['Acer Aspire 5', '18500', '2']);
    expect(sent.any((q) => q['do'] == 'draft_off' && q['id'] == '10'), isTrue);
    await look(find.text('My drafts (2)')); // back to the other drafts
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Jobs: apply, post one, and move an applicant to an interview', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'post') sent.add(q); return sample(a, q); };
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    Future<void> type(String label, String text) async { final f = find.ancestor(of: find.textContaining(label), matching: find.byType(TextField)); for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) { await t.drag(find.byType(ListView).first, const Offset(0, -250)); await settle(t); } await t.ensureVisible(f.first); await settle(t); await t.enterText(f.first, text); await t.pump(); }
    Widget page(Widget w) => MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => w)));

    await t.pumpWidget(page(const JobPage(700)));
    await settle(t);
    await tap(find.text('Apply now'));
    await tap(find.text('Send application'));
    expect(sent, isEmpty); // the place and phone are missing
    expect(find.text('Enter where you live'), findsWidgets);
    await type('Where you live', 'Silang');
    await type('Phone', '0900 000 0000');
    await t.enterText(find.ancestor(of: find.text('Your answer *'), matching: find.byType(TextField)).first, 'Sa Lunes');
    await tap(find.ancestor(of: find.text('Your answer *'), matching: find.byType(InkWell)).last);
    await tap(find.text('Yes').last);
    await tap(find.text('Send application'));
    expect(sent.single['question_1_answer'], 'Sa Lunes');
    expect(sent.single['question_2_answer'], 'yes');
    expect(sent.single['path'], contains('do=apply&post_id=700'));
    expect(find.text('Your application'), findsOneWidget);
    expect(find.text('Apply now'), findsNothing);

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const JobFormPage()));
    await settle(t);
    await type('Job title', 'Cashier');
    await tap(find.text('Publish'));
    expect(sent, isEmpty);
    await tap(find.ancestor(of: find.text('Category *'), matching: find.byType(InkWell)).first);
    await tap(find.text('Retail & Merchandising'));
    await type('Location', 'Tagaytay City');
    await type('Salary', '15000');
    await type('Job description', 'Kaha at pag-aayos ng tindahan araw-araw.');
    await tap(find.text('Publish'));
    expect(sent.single['category'], '48');
    expect(sent.single['gk_job'], '1');
    expect(sent.single['benefits[0]'], 'gov');
    expect(sent.single.containsKey('salary_hidden'), false);
    expect(find.text('Cashier'), findsOneWidget); // the new job opens

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const ApplicantsPage(703)));
    await settle(t);
    await tap(find.text('Change status').first);
    await t.tap(find.widgetWithText(ChoiceChip, 'Interview').last);
    await settle(t);
    await tap(find.text('Save and notify'));
    expect(sent, isEmpty); // an interview needs its date
    expect(find.textContaining('Choose the date'), findsOneWidget);
    await t.tap(find.widgetWithText(ChoiceChip, 'Shortlisted').last);
    await settle(t);
    await tap(find.text('Save and notify'));
    expect(sent.single['status'], 'shortlisted');
    expect(find.text('Shortlisted (2)', skipOffstage: false), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  Future<void> gone(WidgetTester t) async { Talk.now.end(); await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 6)); }
  Widget over(Widget page) => MaterialApp(theme: gkTheme(false), home: Stack(children: [Positioned.fill(child: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => page))), const TalkOverlay()]));

  testWidgets('Going live: start, comment, end', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'post') sent.add(q); return sample(a, q); };
    await t.pumpWidget(over(const GoLivePage()));
    await settle(t);
    await t.tap(find.text('Go live'));
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(sent.any((q) => q['do'] == 'start' && q['agora_channel_name'] == 'c'), isTrue);
    expect(find.text('LIVE'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Salamat sa panonood');
    await t.pump();
    await t.tap(find.byIcon(Icons.send));
    await settle(t);
    expect(find.text('Salamat sa panonood'), findsOneWidget);
    await t.tap(find.text('End'));
    await settle(t);
    await t.tap(find.text('End live'));
    await settle(t);
    expect(sent.where((q) => q['do'] == 'end').length, 1);
    expect(find.text('Your live has ended'), findsOneWidget);
    expect(t.takeException(), isNull);
    await gone(t);
    expect(Rtc.now, isNull);
  });

  testWidgets('Watching a live joins and leaves; an ended one says so', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'post') sent.add(q); return sample(a, q); };
    await t.pumpWidget(over(const LivePage(5)));
    await settle(t);
    expect(find.text('Saan po iyan?'), findsOneWidget);
    await gone(t);
    expect([for (final q in sent) q['do']], ['join', 'leave']);
    await t.pumpWidget(over(const LivePage(9)));
    await settle(t);
    expect(find.text('This live has ended'), findsOneWidget);
    await gone(t);
  });

  testWidgets('Group room: join, make it small, leave', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'room') sent.add(q); return sample(a, q); };
    await t.pumpWidget(over(const RoomPage(61)));
    await settle(t);
    await t.tap(find.byTooltip('Voice and video room'));
    await settle(t);
    await t.tap(find.text('Join'));
    await settle(t);
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('4 here'), findsOneWidget);
    expect(find.text('Paolo Reyes'), findsWidgets);
    await t.tap(find.byTooltip('Make it small'));
    await settle(t);
    expect(Talk.now.on && Talk.now.small, isTrue);
    await t.tap(find.byTooltip('End'));
    await settle(t);
    expect(sent.last['do'] == 'room_presence' || sent.any((q) => q['do'] == 'room_presence' && q['kind'] == ''), isTrue);
    expect(Talk.now.on, isFalse);
    expect(t.takeException(), isNull);
    await gone(t);
  });

  testWidgets('GoMatch calls: ring, answer, hang up; and calling out', (t) async {
    small(t);
    final sent = <String>[];
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async { if (a == 'match') sent.add('${q['do']}'); return sample(a, q); };
    await t.pumpWidget(over(const SizedBox()));
    RoomSample.ringing = true;
    await Talk.now.check();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Answer'), findsOneWidget);
    await t.tap(find.byIcon(Icons.call));
    RoomSample.ringing = false;
    await settle(t);
    expect(Talk.now.up, isTrue);
    await t.tap(find.byIcon(Icons.call_end));
    await settle(t);
    expect(sent, containsAll(['call_answer', 'call_end']));
    expect(Talk.now.on, isFalse);
    Talk.now.callMatch(Native.nav.currentContext!, 7, 'Aira', '', true).ignore();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Calling…'), findsWidgets);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 3));
    expect(Talk.now.up, isTrue);
    expect(t.takeException(), isNull);
    await gone(t);
  });

  testWidgets('Tickets: confirm a free order, then check people in', (t) async {
    small(t);
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = (a, q) async => sample(a, q);
    await t.pumpWidget(over(const TicketsPage()));
    await settle(t);
    expect(find.text('Finish your order'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(over(const CheckInPage(1)));
    await settle(t);
    expect(find.text('1 of 6'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Type the code'), 'ABCD1234');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Check in').first);
    await settle(t);
    expect(find.text('2 of 6'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Type the code'), 'WRONG');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Check in').first);
    await settle(t);
    expect(find.text('Not a valid code'), findsOneWidget);
    expect(t.takeException(), isNull);
    await gone(t);
  });

  testWidgets('Nothing opens as a web page: games, my store, GoNotes settings', (t) async {
    small(t);
    final web = <String>[];
    final was = Native.openWeb;
    Native.openWeb = web.add;
    addTearDown(() => Native.openWeb = was);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GamePage(1)));
    await settle(t);
    expect(find.text('Snake'), findsOneWidget);
    await t.tap(find.byTooltip('Leaderboard'));
    await settle(t);
    expect(find.text('Ana Reyes'), findsOneWidget);
    expect(find.text('Share my best score'), findsOneWidget);
    await gone(t);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const MyStorePage()));
    await settle(t);
    expect(find.text('Add a cover'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Excel'), 200);
    await t.ensureVisible(find.text('Excel'));
    await settle(t);
    await t.tap(find.text('Excel'));
    await settle(t);
    expect(find.text('Saved in Downloads'), findsOneWidget);
    await gone(t);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const ArrangePage()));
    await settle(t);
    expect(tester(t, 'Item 1') < tester(t, 'Item 3'), isTrue);
    await t.tap(find.byTooltip('Put first').last);
    await settle(t);
    expect(tester(t, 'Item 3') < tester(t, 'Item 1'), isTrue);
    await t.tap(find.text('Save'));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(web, isEmpty);
    await gone(t);
  });

  test('File names from the website are safe', () {
    expect(fileName('https://gokonek.com/x.php?y=1', 'attachment; filename="gokonek-my-products.pdf"', 'application/pdf'), 'gokonek-my-products.pdf');
    expect(fileName('https://gokonek.com/x.php', 'attachment; filename="../../a/b.pdf"', 'application/pdf').contains('/'), isFalse);
    expect(fileName('https://gokonek.com/a/report.xlsx', null, ''), 'report.xlsx');
    expect(fileName('https://gokonek.com/x.php', null, 'application/pdf').endsWith('.pdf'), isTrue);
  });

  test('Addresses of live, tickets and check-in open native screens', () {
    for (final p in const ['/blogs/new', '/agarwood/create', '/goservices/calendar', '/goservices/near', '/goauto/compare', '/gobusiness/mine', '/settings/addresses', '/live', '/live?group_id=4', '/goevents/my/tickets', '/goevents/ticket/r12', '/goevents/order/K7M2', '/goevents/checkin/5?code=AB12', '/settings/security/sessions', '/goproperty/broker', '/goservices/billing', '/goservices/sponsor?listing=4', '/goauto/create-ad', '/goauto/checkout?item=pro', '/gobusiness/create', '/groups/x/settings/members', '/groups/x/settings', '/pages/x/settings/info', '/pages/x/settings/business', '/pages/x/settings/admins', '/pages/x/requests?state=new', '/pages/x/invites', '/pages/x/reviews', '/funding', '/funding?view=mine', '/wallet/payments', '/settings/funding', '/settings/monetization/payments', '/pages/category/4/food', '/market/new', '/games/genre/3/puzzle', '/some.member/photos', '/ads', '/ads/new?post=7', '/ads/edit/1', '/ads?leads=2', '/ads?report=2']) { expect(NativeLayerState.show(Uri.parse('https://gokonek.com$p')), isTrue, reason: p); }
  });

  testWidgets('GK AI pictures: no credits for sale in the app', (t) async {
    small(t);
    await t.pumpWidget(const MaterialApp(home: AiImagePage()));
    await settle(t);
    expect(find.text('Load credits'), findsNothing);
    expect(find.text('Create the image'), findsOneWidget); // credits they already have still work
    await gone(t);
  });

  testWidgets('Update: downloads in the background, installs when the app is left and nothing is lost', (t) async {
    const ch = MethodChannel('de.ffuf.in_app_update/methods');
    final calls = <String>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('de.ffuf.in_app_update/stateEvents'), (_) async => null);
    m.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      return c.method == 'checkForUpdate' ? {'updateAvailability': 2, 'immediateAllowed': true, 'flexibleAllowed': true, 'immediateAllowedPreconditions': <int>[], 'flexibleAllowedPreconditions': <int>[], 'availableVersionCode': 9, 'installStatus': 0, 'packageName': 'x', 'clientVersionStalenessDays': 1, 'updatePriority': 0} : null;
    });
    late BuildContext at;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) { at = c; return const SizedBox(); }))));
    await Updater.testPlay(at);
    await t.pump(const Duration(milliseconds: 500));
    expect(calls, ['checkForUpdate', 'startFlexibleUpdate']); // never the full-screen update
    expect(find.text('The update is ready.'), findsOneWidget);
    var safe = false;
    Updater.idle = () async => safe;
    Updater.left();
    await t.pump(const Duration(seconds: 4));
    expect(calls.contains('completeFlexibleUpdate'), false); // something is still being written or sent
    Updater.back();
    safe = true;
    Updater.left();
    await t.pump(const Duration(seconds: 4));
    expect(calls.last, 'completeFlexibleUpdate');
    await t.pump(const Duration(minutes: 2));
    m.setMockMethodCallHandler(ch, null);
  });

  test('Store rules: no badges, memberships or service plans; goods and the wallet stay', () {
    bool off(String u) => StoreRules.isBlocked(Uri.parse('https://gokonek.com$u'));
    for (final u in const ['/boosted/posts', '/packages', '/upgraded', '/badge-store', '/badge-store/checkout', '/agarwood/badges?pay=nursery', '/gomatch/premium', '/goservices/plans', '/goservices/billing']) { expect(off(u), true, reason: u); expect(NativeLayerState.show(Uri.parse('https://gokonek.com$u')), true, reason: u); }
    for (final u in const ['/wallet', '/wallet/add', '/ads', '/market', '/agarwood', '/goservices', '/goservices/near', '/goevents/my/tickets', '/settings/membership', '/goproperty/plans']) { expect(off(u), false, reason: u); }
    StoreRules.iphone = true;
    expect(off('/wallet'), true);
    StoreRules.iphone = false;
    final b = StoreRules.clean([
      {'t': 'p', 'v': 'Your plan'}, {'t': 'btn', 'v': 'Upgrade', 'url': 'https://gokonek.com/packages'}, {'t': 'btn', 'v': 'Save', 'post': '/x'},
      {'t': 'card', 'v': [{'t': 'links', 'v': [{'v': 'Badge Store', 'url': 'https://gokonek.com/badge-store'}]}, {'t': 'kv', 'v': [['a', 'b']]}]},
      {'t': 'h', 'v': 'What you can boost'}, {'t': 'meters', 'v': [{'v': 'Boosted Posts', 'url': 'https://gokonek.com/boosted/posts'}]},
    ]);
    expect(b.length, 3);
    expect(((b[2] as Map)['v'] as List).length, 1);
    expect(tidyMenu([const MenuLink('Badge Store', Icons.apps, 'https://gokonek.com/badge-store'), const MenuLink('Wallet', Icons.apps, 'https://gokonek.com/wallet')]).links.length, 1);
  });

  testWidgets('Group admin: answers, approve, decline, rules', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    var left = true;
    GkApi.sample = (a, q) async {
      if (a == 'post') { sent.add(q); return {'ok': true}; }
      if (a == 'group_requests' && !left) return {'ok': true, 'id': 4, 'privacy': 'closed', 'more': false, 'items': <Json>[]};
      return sample(a, q);
    };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupRequestsPage('x')));
    await settle(t);
    await t.tap(find.text('Approve').first);
    await settle(t);
    expect(sent.single['do'], 'group-accept');
    expect((sent.single['id'], sent.single['uid']), ('4', '9'));
    left = false;
    await t.tap(find.text('Decline').first);
    await settle(t);
    expect(sent.length, 1); // asks for the reason first
    await t.ensureVisible(find.text('We are full right now.'));
    await t.tap(find.text('We are full right now.').first);
    await t.pump();
    await t.ensureVisible(find.byType(Checkbox));
    await t.tap(find.byType(Checkbox));
    await t.pump();
    await t.tap(find.text('Decline and tell'));
    await settle(t);
    expect(sent.last['path'], contains('gk-group.php?do=decline&id=4&uid=10'));
    expect((sent.last['reason'], sent.last['block']), ('We are full right now.', '1'));
    expect(find.text('No join requests'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupRulesPage('x')));
    await settle(t);
    await t.tap(find.text('Community'));
    await t.pump();
    await t.tap(find.text('Save'));
    await settle(t);
    expect(sent.last['path'], contains('gk-group.php?do=save&id=4'));
    expect(sent.last['rules'], contains('Help others'));
    expect('Be kind'.allMatches(sent.last['rules']!).length, 1); // a ready rule is not added twice
    expect(sent.last['questions[0]'], long.trim());
    for (final u in ['/groups/x/settings/requests', '/groups/x/settings/rules', '/groups/x/settings/members', '/groups/x/settings/blocked', '/groups/x/settings/history']) { expect(NativeLayerState.show(Uri.parse('https://gokonek.com$u')), true, reason: u); }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Group members: make admin, remove, find', (t) async {
    small(t);
    final sent = <Map<String, String>>[], asked = <String?>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true}; } if (a == 'group_members') asked.add(q['q']); return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupMembersPage('x')));
    await settle(t);
    expect(find.byTooltip('Manage member'), findsNWidgets(2)); // not on the owner
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Make admin'));
    await settle(t);
    expect(sent, isEmpty); // asks first
    await t.tap(find.widgetWithText(FilledButton, 'Make admin'));
    await settle(t);
    expect((sent.single['do'], sent.single['id'], sent.single['uid']), ('group-admin-addation', '4', '22'));
    expect(find.text('Admin · @member'), findsOneWidget);
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Remove from group'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Remove'));
    await settle(t);
    expect((sent.last['do'], sent.last['uid']), ('group-member-remove', '22'));
    expect(find.text('Ben Cruz'), findsNothing);
    await t.enterText(find.byType(TextField), 'ben');
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    expect(asked.last, 'ben');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Create a group', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'go': 'https://gokonek.com/groups/${q['username']}'}; } return sample(a, q); };
    String? back = 'open';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => TextButton(onPressed: () async => back = await Navigator.push<String>(c, MaterialPageRoute(builder: (_) => const SpaceNewPage('group'))), child: const Text('go')))));
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    Future<void> find_(String s) async { await t.scrollUntilVisible(find.text(s), 200, scrollable: find.byType(Scrollable).first); await settle(t); }
    await tap(find.text('go'));
    await tap(find.widgetWithText(FilledButton, 'Create Group'));
    expect(sent, isEmpty);
    expect(find.text('Choose a category.'), findsWidgets);
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Laptop Repair!');
    await settle(t);
    expect(find.text('gokonek.com/groups/laptoprepair'), findsOneWidget);
    await tap(find.textContaining('Category').first);
    await tap(find.text('Local Community').last);
    await find_('Closed');
    await tap(find.text('Closed'));
    expect(t.takeException(), isNull);
    await tap(find.widgetWithText(FilledButton, 'Create Group'));
    final p = sent.single;
    expect(p['path'], '/includes/ajax/modules/create.php?type=group&do=create');
    expect([p['title'], p['username'], p['privacy'], p['category'], p['country'], p['language'], p['create_post']], ['Laptop Repair!', 'laptop.repair2', 'closed', '20', '174', '1', '1']);
    expect(back, 'laptop.repair2');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    GkApi.sample = sample;
  });

  testWidgets('Create a page, and ask for its blue check', (t) async {
    small(t);
    final sent = <Map<String, String>>[], demo = PagesSample((_) => '', (_) => long);
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'go': 'https://gokonek.com/pages/${q['username'] ?? ''}'}; } return demo.answer(a, q) ?? await sample(a, q); };
    String? back = 'open';
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => TextButton(onPressed: () async => back = await Navigator.push<String>(c, MaterialPageRoute(builder: (_) => const SpaceNewPage('page'))), child: const Text('go')))));
    await tap(find.text('go'));
    expect(find.text('Who can see and join'), findsNothing);
    await t.enterText(find.byType(TextField).first, 'Kape at Tinapay');
    await settle(t);
    expect(find.text('gokonek.com/pages/kapeattinapay'), findsOneWidget);
    await tap(find.textContaining('Category').first);
    await tap(find.text('Automotive').last);
    await tap(find.widgetWithText(FilledButton, 'Create Page'));
    final p = sent.single;
    expect(p['path'], '/includes/ajax/modules/create.php?type=page&do=create');
    expect([p['title'], p['username'], p['category'], p['country'], p['language'], p.containsKey('privacy')], ['Kape at Tinapay', 'kape.tinapay2', '2', '174', '1', false]);
    expect(back, 'kape.tinapay2');
    expect(t.takeException(), isNull);
    Future<void> open(String n) async { await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 5)); await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: PageVerifyPage(n))); await settle(t); }
    await open('sample12');
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Send'), findsNothing);
    await open('sample13');
    expect(find.text('This page is verified'), findsOneWidget);
    await open('sample11');
    expect(find.textContaining('was not approved'), findsOneWidget);
    await tap(find.widgetWithText(FilledButton, 'Send'));
    expect(sent.length, 1); // the papers are needed
    expect(find.text('Add a photo of your business registration.'), findsWidgets);
    expect(t.takeException(), isNull);
    // where the papers are not asked
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true}; } return {...demo.answer(a, q)!, 'docs': false}; };
    await open('sample11');
    await t.enterText(find.byType(TextField).first, 'Kami po ang tunay na page.');
    await tap(find.widgetWithText(FilledButton, 'Send'));
    expect([sent.last['path'], sent.last['message'], sent.last['business_website']], ['/includes/ajax/users/verify.php?node=page&node_id=11', 'Kami po ang tunay na page.', 'https://example.com']);
    expect(find.text('Waiting for approval'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    GkApi.sample = sample;
  });

  testWidgets('Settings of a page', (t) async {
    small(t);
    final sent = <Map<String, String>>[], demo = PagesSample((_) => '', (_) => long);
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'go': 'https://gokonek.com/pages/${q['username'] ?? 'sample11'}'}; } return demo.answer(a, q) ?? await sample(a, q); };
    String? back = 'open';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => TextButton(onPressed: () async => back = await Navigator.push<String>(c, MaterialPageRoute(builder: (_) => const PageEditPage('sample11'))), child: const Text('go')))));
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    Future<void> to(Finder f) async { await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first); await settle(t); }
    await tap(find.text('go'));
    expect(t.takeException(), isNull);
    await to(find.widgetWithText(TextField, 'Company'));
    await t.enterText(find.widgetWithText(TextField, 'Company'), 'Sample Co');
    await to(find.widgetWithText(TextField, 'Text on the button'));
    await t.enterText(find.widgetWithText(TextField, 'Text on the button'), 'Order now');
    await tap(find.widgetWithText(FilledButton, 'Save Changes'));
    expect(sent, isEmpty); // the button needs its link
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await to(find.widgetWithText(TextField, 'Link it opens'));
    await t.enterText(find.widgetWithText(TextField, 'Link it opens'), 'example.com/order');
    await tap(find.text('Green'));
    expect(t.takeException(), isNull);
    await tap(find.widgetWithText(FilledButton, 'Save Changes'));
    expect([for (final x in sent) x['path']!.split('edit=')[1]], ['info&id=11', 'action&id=11']); // only what changed
    expect([sent[0]['company'], sent[0]['phone'], sent[0]['location'], sent[0]['website']], ['Sample Co', '0917 000 0000', long, 'https://example.com']);
    expect([sent[1]['action_text'], sent[1]['action_url'], sent[1]['action_color']], ['Order now', 'https://example.com/order', 'success']);
    expect(back, 'sample11');
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await tap(find.text('go'));
    await to(find.text('Delete page'));
    await tap(find.text('Delete page'));
    expect(sent.length, 2); // asks first
    await tap(find.widgetWithText(FilledButton, 'Delete page'));
    expect([sent.last['path'], sent.last['handle'], sent.last['id']], ['/includes/ajax/modules/delete.php', 'page', '11']);
    expect(back, '');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    GkApi.sample = sample;
  });

  testWidgets('All settings of a group', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'go': 'https://gokonek.com/groups/new.name'}; } return sample(a, q); };
    String? back = 'open';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => TextButton(onPressed: () async => back = await Navigator.push<String>(c, MaterialPageRoute(builder: (_) => const GroupEditPage('x'))), child: const Text('go')))));
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    Future<void> find_(String s) async { await t.scrollUntilVisible(find.text(s), 200, scrollable: find.byType(Scrollable).first); await settle(t); }
    await tap(find.text('go'));
    expect(t.takeException(), isNull);
    await find_('Web address');
    await t.enterText(find.widgetWithText(TextField, 'Web address'), 'new name');
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(sent, isEmpty); // no spaces
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await t.enterText(find.widgetWithText(TextField, 'Web address'), 'new.name');
    await find_('Category');
    await tap(find.text('Category'));
    await tap(find.text('Local Community').last);
    await find_('Public');
    await tap(find.text('Public'));
    await find_('Approve posts first');
    await tap(find.text('Approve posts first'));
    expect(t.takeException(), isNull);
    await tap(find.widgetWithText(FilledButton, 'Save'));
    expect(find.textContaining('The 2 people waiting to join become members'), findsOneWidget);
    await tap(find.text('Make public'));
    expect(find.textContaining('The post that is waiting will show'), findsOneWidget);
    expect(sent, isEmpty);
    await tap(find.text('Turn off'));
    final p = sent.single;
    expect(p['path'], '/includes/ajax/modules/create.php?type=group&do=edit&edit=settings&id=4');
    expect([p['username'], p['privacy'], p['category'], p['country'], p['language'], p['group_publish_enabled']], ['new.name', 'public', '20', '174', '1', 'on']);
    expect(p.containsKey('group_publish_approval_enabled') || p.containsKey('chatbox_enabled'), isFalse);
    expect(back, 'new.name');
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await tap(find.text('go'));
    await find_('Delete group');
    await tap(find.text('Delete group'));
    expect(sent.length, 1); // asks first
    await tap(find.widgetWithText(FilledButton, 'Delete group'));
    expect([sent.last['path'], sent.last['handle'], sent.last['id']], ['/includes/ajax/modules/delete.php', 'group', '4']);
    expect(back, '');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    GkApi.sample = sample;
  });

  testWidgets('Posts to approve in a group', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true}; } final r = await sample(a, q); if (a == 'group_pending' && sent.length > 1) r['items'] = <Json>[]; return r; };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupPendingPage('x')));
    await settle(t);
    expect(find.text('Approve'), findsWidgets);
    final yes = find.widgetWithText(FilledButton, 'Approve').first;
    await t.ensureVisible(yes);
    await settle(t);
    await t.tap(yes);
    await settle(t);
    expect(sent.single['do'], 'approve_post');
    expect(sent.single['id'], '71');
    final no = find.widgetWithText(OutlinedButton, 'Decline').first;
    await t.ensureVisible(no);
    await settle(t);
    await t.tap(no);
    await settle(t);
    expect(sent.length, 1); // asks first
    await t.tap(find.widgetWithText(FilledButton, 'Decline').last);
    await settle(t);
    expect(sent.last['do'], 'delete_post');
    expect(sent.last['id'], '72');
    expect(find.text('No posts are waiting'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    GkApi.sample = sample;
  });

  testWidgets('Group moderators', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    var me = 'admin';
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true}; } final r = await sample(a, q); if (a == 'group_members') r['me'] = me; return r; };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupMembersPage('x')));
    await settle(t);
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Make moderator'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Make moderator'));
    await settle(t);
    expect(sent.single['path'], contains('gk-group.php?do=mod_add&id=4&uid=22'));
    expect(find.text('Moderator · @member'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    me = 'mod'; // a moderator only mutes plain members
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupMembersPage('x')));
    await settle(t);
    expect(find.byTooltip('Blocked'), findsNothing);
    expect(find.byTooltip('Manage member'), findsOneWidget);
    await t.tap(find.byTooltip('Manage member'));
    await settle(t);
    expect(find.text('Mute'), findsOneWidget);
    for (final x in ['Make admin', 'Make moderator', 'Remove from group', 'Block from group']) { expect(find.text(x), findsNothing, reason: x); }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Appeal of a removed admin', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'message': 'We sent a code to be*****@g****.com'}; } return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const AppealPage({'id': 7, 'title': 'Test'}, email: 'be*****@g****.com')));
    await settle(t);
    await t.enterText(find.byType(TextField).first, 'Ako ang gumawa ng group na ito.');
    await t.ensureVisible(find.text('Send appeal'));
    await t.tap(find.text('Send appeal'));
    await settle(t);
    expect(find.text('Write the code from your email.'), findsOneWidget);
    expect(sent, isEmpty);
    await t.ensureVisible(find.text('Send code'));
    await t.tap(find.text('Send code'));
    await settle(t);
    expect(sent.single['path'], contains('do=appeal_code&id=7'));
    await t.enterText(find.byType(TextField).at(1), '123456');
    await t.ensureVisible(find.text('Send appeal'));
    await t.tap(find.text('Send appeal'));
    await settle(t);
    expect(sent.last['path'], contains('do=appeal&id=7'));
    expect((sent.last['code'], sent.last.containsKey('phone')), ('123456', false));
    expect(NativeLayerState.show(Uri.parse('https://gokonek.com/groups?appeal=1')), true);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Group mute and unmute', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true, 'muted': q.containsKey('days') ? 604800 : 0}; } return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupMembersPage('x')));
    await settle(t);
    await t.tap(find.byTooltip('Manage member').first); // an admin: no Mute
    await settle(t);
    expect(find.text('Mute'), findsNothing);
    await t.tapAt(const Offset(5, 5));
    await settle(t);
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Mute'));
    await settle(t);
    expect(sent, isEmpty);
    await t.tap(find.text('7 days'));
    await settle(t);
    expect(sent.single['path'], contains('gk-group.php?do=mute&id=4&uid=22'));
    expect(sent.single['days'], '7');
    expect(find.textContaining('Muted, '), findsOneWidget);
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Unmute'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Unmute'));
    await settle(t);
    expect(sent.last['path'], contains('gk-group.php?do=unmute&id=4&uid=22'));
    expect(find.textContaining('Muted, '), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Group block and unblock', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return {'ok': true}; } return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupMembersPage('x')));
    await settle(t);
    await t.tap(find.byTooltip('Manage member').first); // an admin: no Block
    await settle(t);
    expect(find.text('Block from group'), findsNothing);
    await t.tapAt(const Offset(5, 5));
    await settle(t);
    await t.tap(find.byTooltip('Manage member').last);
    await settle(t);
    await t.tap(find.text('Block from group'));
    await settle(t);
    expect(sent, isEmpty); // asks first
    await t.tap(find.widgetWithText(FilledButton, 'Block'));
    await settle(t);
    expect(sent.single['path'], contains('gk-group.php?do=block&id=4&uid=22'));
    expect(find.text('Ben Cruz'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const GroupBlockedPage('x')));
    await settle(t);
    await t.tap(find.text('Unblock'));
    await settle(t);
    await t.tap(find.widgetWithText(FilledButton, 'Unblock'));
    await settle(t);
    expect(sent.last['path'], contains('gk-group.php?do=unblock&id=4&uid=31'));
    expect(find.text('No one is blocked'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Joining a group: rules, questions, agree', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    GkApi.sample = (a, q) async { if (a == 'post') { sent.add(q); return <String, dynamic>{'ok': true, 'state': 'asked'}; } return sample(a, q); };
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const SpacePage('group', 'x')));
    await settle(t);
    await t.ensureVisible(find.text('Join group').first);
    await settle(t);
    await t.tap(find.text('Join group').first);
    await settle(t);
    expect(find.text('Please read the group rules first'), findsOneWidget);
    FilledButton send() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send request'));
    expect(send().onPressed, isNull); // not before agreeing
    await t.tap(find.byType(Checkbox));
    await t.pump();
    await t.tap(find.text('Send request'));
    await settle(t);
    expect(find.text('Please answer all the questions.'), findsOneWidget);
    expect(sent, isEmpty);
    for (final i in [0, 1]) { await t.ensureVisible(find.byType(TextField).at(i)); await t.enterText(find.byType(TextField).at(i), 'Sagot $i'); }
    await t.pump();
    await t.tap(find.text('Send request'));
    await settle(t);
    expect(sent.single['answers[1]'], 'Sagot 1');
    expect(sent.single['agree'], '1');
    expect(sent.single['path'], contains('gk-group.php?do=agree&id=1'));
    expect(find.text('Please read the group rules first'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('A lesson video goes on after a lost signal, and never takes the cookies along', () async {
    final f = File('${Directory.systemTemp.path}/lesson_test.mp4')..writeAsBytesSync([for (var i = 0; i < 2500; i++) i % 251]);
    final got = <int>[], asked = <String>[], shown = <double>[];
    var n = 0;
    final bunny = MockClient.streaming((q, body) async {
      expect(q.url.host, 'video.bunnycdn.com');
      expect(q.headers.keys.map((k) => k.toLowerCase()), isNot(contains('cookie')));
      expect(q.headers['VideoId'], 'v1');
      final b = [for (final x in await body.toList()) ...x];
      http.StreamedResponse say(int code, [Map<String, String> h = const {}]) => http.StreamedResponse(const Stream.empty(), code, headers: h);
      if (q.method == 'POST') { expect(q.headers['Upload-Length'], '2500'); return say(201, {'location': '/tusupload/abc'}); }
      if (q.method == 'HEAD') return say(200, {'upload-offset': '${got.length}'});
      n++;
      if (n == 2) { got.addAll(b.take(300)); throw const SocketException('lost'); } // part of it arrived
      if (n == 4) return say(401);
      expect(q.headers['Upload-Offset'], '${got.length}');
      got.addAll(b);
      return say(204, {'upload-offset': '${got.length}'});
    });
    await GkApi.sendParts(f, 'a.mp4', {'id': 'x', 'chunk_bytes': 1000, 'headers': {'VideoId': 'v1', 'AuthorizationExpire': 5}}, (a, b) async { asked.add(a); return {}; }, client: bunny, pause: 0, onProgress: shown.add);
    expect(got, f.readAsBytesSync());
    expect(asked, ['tus_location', 'renew']);
    expect(shown.last, 1);
    await expectLater(GkApi.sendParts(f, 'a.mp4', {'id': 'x', 'headers': {'VideoId': 'v1'}}, (a, b) async => {}, client: bunny, stop: () => true), throwsA(isA<GkError>()));
  });

  testWidgets('Courses: enroll, post one from the wallet, and confirm an enrollee', (t) async {
    small(t);
    final sent = <Map<String, String>>[];
    lessons = CourseSample((x) => x);
    GkApi.sample = (a, q) async { if (a == 'post') sent.add(q); return sample(a, q); };
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await settle(t); await t.tap(f); await settle(t); }
    Future<void> type(String label, String text) async { final f = find.ancestor(of: find.textContaining(label), matching: find.byType(TextField)); for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) { await t.drag(find.byType(ListView).first, const Offset(0, -250)); await settle(t); } await t.ensureVisible(f.first); await settle(t); await t.enterText(f.first, text); await t.pump(); }
    Widget page(Widget w) => MaterialApp(key: UniqueKey(), theme: gkTheme(false), home: Navigator(key: Native.nav, onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => w)));

    await t.pumpWidget(page(const CoursePage(800)));
    await settle(t);
    await tap(find.widgetWithText(FilledButton, 'Enroll'));
    await tap(find.widgetWithText(FilledButton, 'Enroll').last);
    expect(sent, isEmpty); // the place and phone are missing
    await type('Where you live', 'Silang');
    await type('Phone', '0900 000 0000');
    await tap(find.widgetWithText(FilledButton, 'Enroll').last);
    expect(sent.single['path'], contains('do=apply&post_id=800'));
    expect(find.text('Your enrollment'), findsOneWidget);
    expect(find.text('Waiting for confirmation'), findsOneWidget);

    Future<void> fill() async {
      await type('Course title', 'Basic Welding');
      await tap(find.ancestor(of: find.text('Category *'), matching: find.byType(InkWell)).first);
      await tap(find.text('Cooking & Baking'));
      await type('Location', 'Tagaytay City');
      await type('Course fee', '1500');
      await type('About the course', 'Isang araw na klase para sa mga baguhan.');
      await tap(find.text('Publish'));
    }
    sent.clear();
    lessons.short = true;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CourseFormPage()));
    await settle(t);
    await fill();
    expect(find.textContaining('Your wallet needs'), findsOneWidget);
    expect(sent, isEmpty); // nothing is posted without enough in the wallet
    lessons.short = false;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CourseFormPage()));
    await settle(t);
    await fill();
    expect(sent, isEmpty); // it asks before it takes the money
    expect(find.textContaining('This course post costs'), findsOneWidget);
    await tap(find.text('Publish').last);
    expect(sent.single['category'], '29');
    expect(sent.single['fees'], '1500');
    expect(sent.single.containsKey('is_free'), false);
    expect(find.text('Basic Welding'), findsOneWidget); // the new course opens

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const EnrolleesPage(803)));
    await settle(t);
    await tap(find.text('Change status').first);
    await tap(find.text('Save and notify'));
    expect(sent.single['status'], 'confirmed');
    expect(find.text('Confirmed (2)', skipOffstage: false), findsOneWidget);

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const ReviewsPage(804)));
    await settle(t);
    await tap(find.text('Post review'));
    expect(sent, isEmpty); // stars first
    await tap(find.byTooltip('4 stars'));
    await t.enterText(find.byType(TextField), 'Ang galing');
    await tap(find.text('Post review'));
    expect(sent.single['rating'], '4');
    expect(sent.single['post_id'], '804');
    expect(find.text('My review'), findsOneWidget);

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CourseAlertsPage(fill: {'query': 'welding', 'free': '1'})));
    await settle(t);
    await tap(find.text('Turn on this alert'));
    expect(sent.single['query'], 'welding');
    expect(sent.single['free'], '1');
    expect(find.text('welding'), findsWidgets);

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CoursePayPage(1)));
    await settle(t);
    expect(find.text('GCash 0900 000 0000'), findsOneWidget);
    await type('Amount', '700');
    expect(find.text('With balance: ₱500'), findsOneWidget); // the note comes by itself
    await type('Amount', '1200');
    expect(find.text('Fully paid'), findsOneWidget);
    await tap(find.text('Send receipt'));
    expect(sent, isEmpty); // nothing goes without the receipt
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CoursePayPage(2)));
    await settle(t);
    await tap(find.text('Return'));
    await t.enterText(find.byType(TextField).last, 'Hindi dumating');
    await t.pump();
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)).last);
    expect(sent.single['status'], 'returned');
    expect(sent.single['note'], 'Hindi dumating');
    sent.clear();
    await tap(find.text('Record as paid')); // cash that the teacher received
    expect(sent.single['method'], 'cash');
    expect(sent.single['amount'], '1200');
    expect(find.text('Payment record', skipOffstage: false), findsOneWidget);

    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CertFormPage(2)));
    await settle(t);
    await tap(find.text('Give certificate'));
    expect(sent, isEmpty); // it asks first when there is a balance
    await tap(find.text('Give anyway'));
    expect(sent.single['name'], 'Paolo Reyes');
    expect(sent.single['anyway'], '1');
    expect(find.text('Save the name'), findsOneWidget);

    // a copy: only the dates are new, and it is posted where the old one was
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const CourseFormPage(copy: 803)));
    await settle(t);
    expect(find.textContaining('3 lessons come along'), findsOneWidget);
    await tap(find.text('Publish'));
    expect(sent, isEmpty); // it asks before it takes the money
    await tap(find.text('Publish').last);
    expect(sent.single['copy_from'], '803');
    expect(sent.single['handle'], 'page');
    expect(sent.single['id'], '5');
    expect(sent.single['title'], 'My Class');

    // one message to all enrollees: it asks first, and goes to the first group that has people
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const NoticesPage(803)));
    await settle(t);
    await tap(find.text('No class'));
    await type('Message', 'There is no class on Monday.');
    await tap(find.text('Send'));
    expect(sent, isEmpty);
    await tap(find.text('Send').last);
    expect(sent.single['audience'], 'new');
    expect(sent.single['text'], 'There is no class on Monday.');
    expect(find.text('There is no class on Monday.'), findsOneWidget);
    sent.clear();
    await tap(find.byTooltip('Delete message').first);
    await tap(find.text('Delete').last);
    expect(sent.single['id'], '2');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const NoticesPage(802)));
    await settle(t);
    expect(find.text('Send'), findsNothing); // enrollees only read
    expect(find.text('https://meet.example.com/abc'), findsOneWidget);

    // online lessons: the teacher adds and arranges, the member finishes
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const LessonsPage(803)));
    await settle(t);
    await tap(find.text('Add a lesson'));
    await type('Title', 'Paglilinis');
    await tap(find.text('Save'));
    expect(sent, isEmpty); // a title alone is not a lesson
    await type('Text', 'Patayin muna ang laptop.');
    await tap(find.text('Save'));
    expect(sent.single['title'], 'Paglilinis');
    expect(sent.single['post_id'], '803');
    expect(find.text('Paglilinis', skipOffstage: false), findsOneWidget);
    sent.clear();
    await tap(find.byTooltip('Change lesson').at(1));
    await tap(find.text('Move up'));
    expect(sent.single['id'], '2');
    expect(sent.single['up'], '1');
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const LessonsPage(800)));
    await settle(t);
    await tap(find.text('Pagbukas ng laptop')); // locked: it says why and stays
    expect(find.byType(LessonPage), findsNothing);
    expect(find.text('Enroll'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const LessonPage(2)));
    await settle(t);
    // this lesson ends with a quiz: a wrong answer stays on it, the right ones finish the lesson
    await tap(find.text('Take the quiz'));
    await tap(find.text('Patayin ang laptop'));
    await tap(find.text('Send my answers'));
    expect(sent, isEmpty); // one is not answered
    await tap(find.text('Lagare'));
    await tap(find.text('Send my answers'));
    expect(sent.single['answers'], '[0,2]');
    expect(sent.single['v'], 'abc');
    expect(find.text('Not yet'), findsOneWidget);
    await tap(find.text('OK'));
    expect(find.text('Wrong answer'), findsOneWidget);
    await tap(find.text('Screwdriver'));
    await tap(find.text('Send my answers'));
    expect(sent.last['answers'], '[0,1]');
    await tap(find.text('See the answers'));
    await tap(find.text('Continue'));
    expect(find.text('Finished'), findsOneWidget);
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const LessonFormPage(post: 803)));
    await settle(t);
    await type('Title', 'May quiz');
    for (var i = 0; i < 12 && find.text('Add a question').evaluate().isEmpty; i++) { await t.drag(find.byType(ListView).first, const Offset(0, -250)); await settle(t); }
    await tap(find.text('Add a question'));
    await type('Question', '2 + 2?');
    await type('Choice 1', '3');
    await type('Choice 3', '4');
    await tap(find.text('Done'));
    expect(find.byType(QuestionPage), findsOneWidget); // no right answer yet
    await tap(find.byTooltip('Choice 3 is right'));
    await tap(find.text('Done'));
    expect(find.text('Answer: 4'), findsOneWidget);
    await tap(find.text('Save'));
    expect(jsonDecode(sent.single['quiz']!), [{'q': '2 + 2?', 'a': ['3', '4'], 'ok': 1}]);
    expect(sent.single['quiz_pass'], '70');
    // the AI drafts questions; they are saved only with the lesson
    sent.clear();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const LessonFormPage(post: 803)));
    await settle(t);
    await type('Title', 'Gawa ng AI');
    await type('Text', 'Patayin muna ang laptop.');
    for (var i = 0; i < 12 && find.text('Write the quiz for me').evaluate().isEmpty; i++) { await t.drag(find.byType(ListView).first, const Offset(0, -250)); await settle(t); }
    await tap(find.text('Write the quiz for me'));
    expect(sent.single['path'], contains('do=quiz_ai'));
    expect(sent.single['text'], 'Patayin muna ang laptop.');
    expect(find.text('Answer: Ang laptop'), findsOneWidget);
    expect(find.textContaining('29 left this month'), findsOneWidget);
    await tap(find.text('Save'));
    expect(jsonDecode(sent.last['quiz']!), hasLength(1));
    expect(t.takeException(), isNull);
    lessons = CourseSample((_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a button that cannot be undone asks first', (t) async {
    small(t);
    GkApi.sample = sample;
    GkApi.submitted = {};
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => Scaffold(body: ListView(children: Blocks(const [{'t': 'btn', 'v': 'Remove', 'post': 'https://gokonek.com/includes/ajax/users/connect.php', 'body': {'do': 'group-member-remove', 'id': '4', 'uid': '8'}, 'ask': 'Remove this member?'}], reload: () {}, web: () {}, onPage: (_) {}).build(c))))));
    await t.tap(find.text('Remove'));
    await settle(t);
    expect(find.text('Remove this member?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await settle(t);
    expect(GkApi.submitted, isEmpty);
    await t.tap(find.text('Remove'));
    await settle(t);
    await t.tap(find.text('Remove').last);
    await settle(t);
    expect(GkApi.submitted['uid'], ['8']);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('ad money and plan', () {
    expect(adMoney('₱', 1234567.5), '₱1,234,567.50');
    expect(adMoney('₱', 50), '₱50.00');
    expect(adPlan(daily: true, ongoing: false, amount: 50, days: 7, each: 4.5), (total: 350.0, many: 77, always: false));
    expect(adPlan(daily: true, ongoing: true, amount: 50, days: 7, each: 4.5), (total: 50.0, many: 11, always: true));
    expect(adPlan(daily: false, ongoing: true, amount: 100, days: 7, each: 0), (total: 100.0, many: 0, always: false));
  });

  testWidgets('create an ad: four steps, asks before it takes money', (t) async {
    small(t);
    extra = RoomSample((_) => '', (x) => x);
    GkApi.sample = sample;
    GkApi.submitted = {};
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const AdFormPage()));
    await settle(t);
    Future<void> tap(Finder f) async { await t.ensureVisible(f); await t.pump(const Duration(milliseconds: 300)); await t.tap(f); await settle(t); }
    await tap(find.text('A post'));
    await tap(find.text('Next'));
    expect(find.text('Step 1 of 4: What to promote'), findsOneWidget); // a post first
    await tap(find.text('Open today until 6 PM'));
    await tap(find.text('Next'));
    expect(find.text('Step 2 of 4: Your ad'), findsOneWidget);
    await tap(find.text('Next'));
    await tap(find.text('Next'));
    expect(find.text('Step 4 of 4: Budget'), findsOneWidget);
    await tap(find.text('Publish'));
    expect(find.textContaining('The most you will pay: ₱350.00'), findsOneWidget);
    expect(GkApi.submitted.containsKey('campaign_title'), false); // nothing is sent before the yes
    await t.tap(find.text('Publish').last);
    await settle(t);
    final s = GkApi.submitted;
    expect(s['ads_type'], ['post']);
    expect(s['ads_post_url'], ['https://gokonek.com/posts/101']);
    expect(s['campaign_mode'], ['auto']);
    expect(s['campaign_budget_type'], ['daily']);
    expect(s['campaign_daily_budget'], ['50.0']);
    expect(s['audience_countries[]'], ['174']);
    expect(s['campaign_timezone'], ['Asia/Manila']);
    expect(DateTime.parse(s['campaign_end_date']!.first).difference(DateTime.parse(s['campaign_start_date']!.first)).inDays, 7);
    expect(t.takeException(), isNull);
    extra = RoomSample((_) => '', (_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('answers of the sign-in pages', () {
    expect(signAnswer('{"callback":"window.location.reload();"}').ok, true);
    final bad = signAnswer('{"error":true,"message":"The password you entered is <b>incorrect<\\/b>"}');
    expect((bad.ok, bad.error), (false, 'The password you entered is incorrect'));
    final two = signAnswer(jsonEncode({'callback': "modal('#two-factor-authentication', {user_id: '5', remember: '1', method: 'Email', connecting_account: ''});"}));
    expect((two.next, two.data['user_id'], two.data['method']), ('two-factor-authentication', '5', 'Email'));
    final code = signAnswer(jsonEncode({'callback': "modal('#forget-password-confirm', {email: 'a@b.co'})"}));
    expect((code.next, code.data['email']), ('forget-password-confirm', 'a@b.co'));
    expect(signAnswer(jsonEncode({'callback': "modal('#modal-success', {title: 'Done', message: 'Your password has been changed'})"})).next, 'modal-success');
    expect(signAnswer(jsonEncode({'callback': "modal('#modal-message', {title: 'Error', message: 'Not allowed'})"})).error, 'Not allowed');
    expect(signAnswer('<html>').ok, false);
    expect(signAnswer('[]').ok, false);
    expect(signAnswer('{}').ok, false);
  });

  test('addresses of GoProperty', () {
    PropFilter? of(String s) => PropFilter.of(Uri.parse('https://gokonek.com/goproperty/search$s'));
    final f = of('?obj%5B0%5D=for-sale&obj%5B%5D=pre-selling&cat[]=residential&pmin=1,000,000&beds=2&sort=price_low&view=list&page=2&q=')!;
    expect((f.obj.join(','), f.cat.join(), f.min, f.beds, f.sort, f.q, f.count), ('for-sale,pre-selling', 'residential', 1000000, 2, 'price_low', '', 5));
    expect(f.query(null), {'m': 'goproperty', 'v': '2', 'obj[0]': 'for-sale', 'obj[1]': 'pre-selling', 'cat[0]': 'residential', 'pmin': '1000000', 'beds': '2', 'sort': 'price_low', 'near': '0'});
    expect(f.query(const Place(14.1, 120.9, 'Tagaytay City, Cavite'))['km'], '0'); // far ones stay
    expect(of('?user=5') == null && of('?fmin=50') == null && of('?bb=1,2,3,4') == null, true);
    expect(of('?province=12')!.query(const Place(1, 2, 'x')).containsKey('lat'), false);
    expect([shortPeso(1500000), shortPeso(20000), shortPeso(900), farAway(0.8), farAway(11.4), farAway(null), group3(1234567)], ['₱1.5M', '₱20K', '₱900', '800 m', '11 km', '', '1,234,567']);
    const p = Place(14.1153, 120.9621, 'Tagaytay City, Cavite');
    final back = Place.fromCookie(p.cookie)!;
    expect((back.lat, back.lng, back.label), (p.lat, p.lng, p.label));
    expect(jsonDecode(Uri.decodeComponent(p.cookie)), {'lat': 14.1153, 'lng': 120.9621, 'label': 'Tagaytay City, Cavite', 'km': 0, 'city_id': 0, 'nearest': true});
    expect(Place.fromCookie(''), null);
    expect(GkApi.gpSaid('<div class="gp-alert gp-flash gp-alert-s"><svg a="1"><path d="M1"/></svg><div>3 published.</div></div><div class="gp-alert gp-flash gp-alert-w"><svg></svg><div>1 still in drafts: Add &quot;photo&quot; (1)<b>x</b></div></div><div class="gp-alert gp-alert-i"><div>no</div></div>'), [('s', '3 published.'), ('w', '1 still in drafts: Add "photo" (1)')]);
  });

  testWidgets('GoProperty: place, filter, results', (t) async {
    small(t);
    extra = RoomSample((_) => '', (s) => s);
    await Place.keep(null);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const PropertyPage(home: true)));
    await settle(t);
    Map<String, String> last() => extra.property.asked.last;
    Color? lit(String tip) => t.widget<Icon>(find.descendant(of: find.byTooltip(tip), matching: find.byType(Icon)).first).color;
    expect((last()['v'], last()['near']), ('2', '0'));
    expect(find.text('Filter'), findsNothing); // no tile, no extra button: only the two icons
    // both inside the white box: the pin, then the filter, then the arrow
    final box = t.getRect(find.byType(TextField)), pin = t.getRect(find.byTooltip('Near me or another place')), fil = t.getRect(find.byTooltip('Filter')), arrow = t.getRect(find.byTooltip('Search now'));
    expect(box.contains(pin.center) && box.contains(fil.center) && pin.right <= fil.left + 1 && fil.right <= arrow.left, true);
    expect(lit('Filter') == propOn, false);
    await t.enterText(find.byType(TextField), 'condo');
    await t.pump();
    expect(t.getRect(find.byTooltip('Clear search')).right <= t.getRect(find.byTooltip('Near me or another place')).left + 1, true);
    await t.tap(find.byTooltip('Clear search'));
    await settle(t);
    await t.tap(find.byTooltip('Near me or another place'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'tagaytay');
    await settle(t);
    await t.tap(find.text('Tagaytay City, Cavite'));
    await settle(t);
    expect((last()['lat'], last()['km'], last()['place']), ('14.1153', '0', 'Tagaytay City, Cavite'));
    expect(lit('Place: Tagaytay City'), propOn);
    expect(find.textContaining('800 m'), findsWidgets);
    expect(jsonDecode(Uri.decodeComponent(await GkApi.cookie('gp_loc')))['label'], 'Tagaytay City, Cavite');
    await t.tap(find.byTooltip('Filter'));
    await settle(t);
    await t.tap(find.widgetWithText(ChoiceChip, '20 km'));
    await t.ensureVisible(find.widgetWithText(FilterChip, 'For Sale'));
    await t.tap(find.widgetWithText(FilterChip, 'For Sale'));
    await t.tap(find.text('Show'));
    await settle(t);
    expect((last()['obj[0]'], last()['km']), ('for-sale', '20'));
    expect(find.text('2 properties'), findsOneWidget);
    expect(lit('Filter, 2 on'), propOn);
    await t.tap(find.byTooltip('List'));
    await settle(t);
    expect(find.byType(PropRow), findsWidgets);
    await t.tap(find.byTooltip('Grid'));
    await settle(t);
    await t.tap(find.byTooltip('Place: Tagaytay City'));
    await settle(t);
    await t.tap(find.text('Remove Tagaytay City'));
    await settle(t);
    expect((last()['near'], last()['obj[0]'], last().containsKey('km')), ('0', 'for-sale', false));
    expect(await GkApi.cookie('gp_loc'), '');
    expect(t.takeException(), isNull);
    extra = RoomSample((_) => '', (_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('addresses of GoBusiness', () {
    BizFilter? of(String s) => BizFilter.of(Uri.parse('https://gokonek.com/gobusiness$s'));
    final f = of('?type=franchise&location=Metro+Manila&price_max=1,000,000&sort=price-low&page=2&q=')!;
    expect((f.type, f.place, f.max, f.sort, f.count), ('franchise', 'Metro Manila', 1000000, 'price-low', 2));
    expect(f.query(), {'m': 'gobusiness', 'v': '2', 'type': 'franchise', 'location': 'Metro Manila', 'price_max': '1000000', 'sort': 'price-low'});
    expect(of('?legal_structure=x') == null && of('?type=nothing') == null, true);
  });

  testWidgets('GoBusiness: kind, filter, results', (t) async {
    small(t);
    extra = RoomSample((_) => '', (s) => s);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const BusinessPage()));
    await settle(t);
    Map<String, String> last() => extra.business.asked.last;
    expect(find.text('4 opportunities'), findsOneWidget);
    await t.tap(find.text('For sale (1)'));
    await settle(t);
    expect((last()['type'], last()['v']), ('business-for-sale', '2'));
    expect(find.text('1 opportunity'), findsOneWidget);
    await t.tap(find.byTooltip('Filter'));
    await settle(t);
    await t.tap(find.widgetWithText(ChoiceChip, 'Franchise').last);
    await settle(t);
    await t.tap(find.text('Anywhere'));
    await settle(t);
    await t.tap(find.text('Cavite').last);
    await settle(t);
    await t.tap(find.text('Show'));
    await settle(t);
    expect((last()['type'], last()['location']), ('franchise', 'Cavite'));
    expect(find.text('1 opportunity'), findsOneWidget);
    expect(find.byTooltip('Filter, 1 on'), findsOneWidget);
    await t.tap(find.byTooltip('Remove'));
    await settle(t);
    expect(last().containsKey('location'), false);
    await t.ensureVisible(find.byTooltip('List'));
    await t.tap(find.byTooltip('List'));
    await settle(t);
    expect(find.byType(PropRow), findsWidgets);
    await t.tap(find.byTooltip('Grid'));
    await settle(t);
    expect(t.takeException(), isNull);
    extra = RoomSample((_) => '', (_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a listing that is gone leaves the saved ones', (t) async {
    await t.runAsync(() async {
      Kept.hearts.items = [{'url': 'https://gokonek.com/goproperty/listing/5'}, {'url': 'https://gokonek.com/goproperty/listing/55'}];
      await Kept.gone('/goproperty/listing/5');
    });
    expect([for (final x in Kept.hearts.items) x['url']], ['https://gokonek.com/goproperty/listing/55']);
    Kept.hearts.items = [];
  });

  testWidgets('GoProperty: my listings', (t) async {
    small(t);
    extra = RoomSample((_) => '', (s) => s);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: const MyPropertiesPage()));
    await settle(t);
    Future<void> tap(Finder f) async { await t.ensureVisible(f.first); await settle(t); await t.tap(f.first); await settle(t); }
    String st(int id) => '${extra.property.mine.firstWhere((x) => x['id'] == id)['status']}';
    await tap(find.text('Sold'));
    expect(st(21), 'active'); // asks first
    await tap(find.text('Mark as sold'));
    expect(st(21), 'sold');
    await t.drag(find.byType(CustomScrollView), const Offset(0, 900)); // back to the top
    await settle(t);
    await t.scrollUntilVisible(find.text('Draft (2)'), 120, scrollable: find.descendant(of: find.byType(Pills), matching: find.byType(Scrollable)).first);
    await tap(find.text('Draft (2)'));
    await tap(find.text('Publish all (2)'));
    await tap(find.text('Publish all'));
    expect((st(22), st(23)), ('active', 'draft'));
    expect(find.textContaining('still in drafts'), findsOneWidget);
    await tap(find.text('OK'));
    expect(find.text('Publish all (1)'), findsOneWidget);
    expect(t.takeException(), isNull);
    extra = RoomSample((_) => '', (_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('amounts and whole posts', () {
    expect([for (final s in ['250', '1,250.50', '₱ 20', '0', '-5', '5.555', 'abc', '10.', '']) readAmount(s)], [250, 1250.5, 20, 0, 0, 0, 0, 10, 0]);
    expect(wholePosts([{'act': 'post', 'post': 1}, {'act': 'photo', 'post': 2, 'n': 2}]), [1]);
    expect(wholePosts([{'act': 'photo', 'post': 2, 'n': 2}, {'act': 'photo', 'post': 2, 'n': 2}]), [2]);
    expect(fileSize(88080384), '84 MB');
  });

  testWidgets('send money, add funds, free up space', (t) async {
    small(t);
    extra = RoomSample((_) => '', (s) => s);
    final paid = <String>[];
    Native.pay = paid.add;
    Future<void> tap(Finder f) async { await t.ensureVisible(f.first); await settle(t); await t.tap(f.first); await settle(t); }
    Widget app(Widget w) => MaterialApp(theme: gkTheme(false), home: Builder(builder: (c) => Scaffold(body: Center(child: TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => w)), child: const Text('open'))))));
    await t.pumpWidget(app(const SendMoneyPage()));
    await tap(find.text('open'));
    await tap(find.text('Choose a member'));
    await t.enterText(find.byType(TextField), 'paolo');
    await settle(t);
    await tap(find.text('Paolo Sample'));
    await t.enterText(find.byType(TextField), '5000');
    await settle(t);
    expect(find.textContaining('You only have ₱1,250.50'), findsOneWidget);
    await t.enterText(find.byType(TextField), '250.50');
    await settle(t);
    await tap(find.widgetWithText(FilledButton, 'Send'));
    expect(find.text('Send ₱250.50 to Paolo Sample?'), findsOneWidget);
    expect(extra.wallet.sent, null); // nothing moves before the yes
    await t.tap(find.widgetWithText(FilledButton, 'Send').last);
    await settle(t);
    expect((extra.wallet.sent!['send_to_id'], extra.wallet.sent!['amount'], extra.wallet.balance), ('43', '250.50', 1000));
    expect(find.text('open'), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    await t.pumpWidget(app(const AddFundsPage()));
    await tap(find.text('open'));
    await t.enterText(find.byType(TextField), '20');
    await settle(t);
    expect(find.text('The least you can add is ₱50.00'), findsOneWidget);
    await t.enterText(find.byType(TextField), '500');
    await settle(t);
    await t.scrollUntilVisible(find.text('Continue to QR Ph'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('₱510.00'), findsOneWidget); // with the fee of 2%
    await tap(find.text('Continue to QR Ph'));
    expect(paid, ['https://gokonek.com/gkpay/pay.php?ref=SAMPLE']);
    await t.pumpWidget(const SizedBox());

    await t.pumpWidget(app(const FreeSpacePage()));
    await tap(find.text('open'));
    await tap(find.text('Select these'));
    expect(find.text('1 file · about 3 MB'), findsOneWidget);
    await tap(find.text('Delete'));
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    expect(extra.wallet.files.length, 5);
    await tap(find.text('Delete forever'));
    expect([for (final f in extra.wallet.files) f['id']], [1, 2, 3, 5]);
    expect(t.takeException(), isNull);
    Native.pay = (_) {};
    extra = RoomSample((_) => '', (_) => long);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('sign in, sign up, code, forgotten password', (t) async {
    small(t);
    final sent = <(String, Map<String, String>)>[];
    var done = 0, answer = '{"error":true,"message":"Wrong password"}';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: SignPage(send: (p, b) async { sent.add((p, b)); return answer; }, ask: () async => WalletSample((_) => '', (s) => s).signUp, social: (_) {}, web: () {}, done: () => done++)));
    await settle(t);
    Future<void> tap(Finder f) async { await t.ensureVisible(f.first); await settle(t); await t.tap(f.first); await settle(t); }
    await tap(find.text('Sign in'));
    expect(sent, isEmpty);
    await t.enterText(find.byType(TextField).at(0), ' ana ');
    await t.enterText(find.byType(TextField).at(1), 'sample-1');
    await tap(find.text('Sign in'));
    expect((sent.last.$1, sent.last.$2['username_email'], sent.last.$2['password']), ('signin.php', 'ana', 'sample-1'));
    expect(find.text('Wrong password'), findsOneWidget);
    answer = jsonEncode({'callback': "modal('#two-factor-authentication', {user_id: '5', remember: '1', method: 'Email'})"});
    await tap(find.text('Sign in'));
    expect(find.text('Type the code from your Email.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    answer = '{"callback":"window.location.reload();"}';
    await t.tap(find.text('Continue'));
    await settle(t);
    expect((sent.last.$1, sent.last.$2['user_id'], sent.last.$2['two_factor_key'], done), ('two_factor_authentication.php', '5', '123456', 1));
    await t.pumpWidget(const SizedBox());

    answer = '{"error":true,"message":"This email is taken"}';
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: SignPage(key: const ValueKey('up'), send: (p, b) async { sent.add((p, b)); return answer; }, ask: () async => WalletSample((_) => '', (s) => s).signUp, social: (_) {}, web: () {}, done: () => done++)));
    await settle(t);
    await tap(find.text('Create an account'));
    final before = sent.length;
    await tap(find.text('Sign up'));
    expect(sent.length, before);
    expect(find.text('Please check the parts marked in red.'), findsOneWidget);
    for (var i = 0; i < 5; i++) { await t.ensureVisible(find.byType(TextField).at(i)); await t.enterText(find.byType(TextField).at(i), 'answer$i'); }
    await tap(find.byType(Switch));
    await tap(find.text('Sign up'));
    expect((sent.last.$1, sent.last.$2['username'], sent.last.$2['gender'], sent.last.$2['privacy_agree'], sent.last.$2['field1']), ('signup.php', 'answer2', '1', 'on', ''));
    expect(find.text('This email is taken'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a button that asks the password', (t) async {
    small(t);
    await t.pumpWidget(MaterialApp(theme: gkTheme(false), home: Scaffold(body: Builder(builder: (c) => ListView(children: Blocks(const [{'t': 'btn', 'v': 'Delete My Account', 'post': 'https://gokonek.com/includes/ajax/users/delete.php', 'body': {}, 'pass': 'password_check', 'ask': 'Delete your account?'}], reload: () {}, web: () {}, onPage: (_) {}).build(c))))));
    GkApi.submitted = {};
    await t.tap(find.text('Delete My Account'));
    await settle(t);
    await t.tap(find.text('Delete My Account').last); // no password yet: nothing happens
    await settle(t);
    expect(GkApi.submitted, isEmpty);
    await t.enterText(find.byType(TextField), 'sample-1');
    await t.tap(find.text('Delete My Account').last);
    await settle(t);
    expect(GkApi.submitted, {'password_check': ['sample-1']});
    await t.pump(const Duration(seconds: 5));
  });

  test('the menu of the website is tidied', () {
    final m = tidyMenu(const [
      MenuLink('Create Live', Icons.abc, 'https://gokonek.com/live'), MenuLink('GoAuto', Icons.abc, 'https://gokonek.com/goauto'), MenuLink('Sample Member', Icons.abc, 'https://gokonek.com/sample.member'), MenuLink('Membership : Silver', Icons.abc, 'https://gokonek.com/settings/membership'),
      MenuLink('Wallet : ₱1,045.44', Icons.abc, 'https://gokonek.com/wallet'), MenuLink('support Support Center', Icons.abc, 'https://gokonek.com/support'), MenuLink('Sign Out', Icons.abc, 'https://gokonek.com/signout/'),
    ]);
    expect(m.name, 'Sample Member');
    expect(m.profile, 'https://gokonek.com/sample.member');
    expect([for (final l in m.links) '${l.label}|${l.value}'], ['GoAuto|', 'Membership|Silver', 'Wallet|₱1,045.44', 'Help and support|']);
    final ads = [for (final m in SiteMenu.groups['Advertising'] ?? <Module>[]) if (m.url.contains('/boosted/')) m];
    expect(ads, isEmpty); // boosts are not sold in the app
  });

  for (final dark in [false, true]) {
    testWidgets('menu and create ${dark ? 'dark' : 'light'}', (t) async {
      small(t);
      final d = ValueNotifier(dark), went = <String>[];
      await t.pumpWidget(MaterialApp(theme: gkTheme(dark), home: Builder(builder: (c) => Scaffold(body: Column(children: [
        TextButton(onPressed: () => showAppMenu(c, links: menuLinks, open: went.add, dark: d, onDark: () => d.value = !d.value), child: const Text('open menu')), TextButton(onPressed: () => showCreate(c, (_) => went.add('create')), child: const Text('open create')),
      ])))));
      await t.tap(find.text('open menu'));
      await settle(t);
      expect(t.takeException(), isNull);
      await settle(t);
      await t.dragUntilVisible(find.text('Sign out'), find.byType(ListView), const Offset(0, -200));
      await settle(t);
      await t.ensureVisible(find.text('Sign out'));
      await settle(t);
      await t.tap(find.text('Sign out'));
      await settle(t);
      expect(went, ['https://gokonek.com/signout']);
      await t.tap(find.text('open create'));
      await settle(t);
      await t.tap(find.text('Post'));
      await settle(t);
      expect(went.last, 'create');
      expect(t.takeException(), isNull);
    });
  }

  final pages = <String, Widget>{
    'gobusiness': const BusinessPage(), 'business results': BusinessPage(filter: BizFilter(type: 'franchise', place: long, sector: long, min: 500000, max: 2000000, verified: true)),
    'goproperty': const PropertyPage(home: true), 'property results': PropertyPage(filter: PropFilter(obj: ['for-sale', 'for-rent'], beds: 1, km: 50), place: const Place(14.1, 120.9, long)), 'my properties': const MyPropertiesPage(), 'where': const PlacePage(Place(14.1, 120.9, long)), 'point on the map': const PointPage(null),
    'send money': const SendMoneyPage(), 'add funds': const AddFundsPage(), 'choose a member': const PickMember(), 'free up space': const FreeSpacePage(),
    'sign in': SignPage(send: (_, __) async => '{}', ask: () async => extra.wallet.signUp, social: (_) {}, web: () {}, done: () {}),
    'ads': const AdsPage(), 'new ad': const AdFormPage(), 'edit an ad': const AdFormPage(id: 1), 'ad for a post': const AdFormPage(post: '101'), 'ad forms': const LeadsPage(2),
    'ai image': const AiImagePage(), 'my tickets': const TicketsPage(), 'entry pass': const PassPage('r1'), 'order': const OrderPage('K7M2'), 'check-in': const CheckInPage(1), 'live': const LivePage(5), 'live ended': const LivePage(9), 'go live': const GoLivePage(),
    'courses': const CoursesPage(), 'training centers': const CoursesPage(at: 1), 'my enrollments': const CoursesPage(at: 2), 'my courses': const CoursesPage(at: 3), 'course, finished': const CoursePage(804), 'reviews': const ReviewsPage(800), 'leave a review': const ReviewsPage(804), 'training center': const CenterPage(1), 'training center form': const CenterFormPage(id: 1), 'course alerts': const CourseAlertsPage(), 'pay a course': const CoursePayPage(1), 'check a payment': const CoursePayPage(2), 'course payments': const CoursePaymentsPage(803), 'certificate': const CertificatePage('7KQ2MXW9PA'), 'cancelled certificate': const CertificatePage('OLD'), 'give a certificate': const CertFormPage(2), 'lessons': const LessonsPage(802), 'lessons, teacher': const LessonsPage(803), 'lessons, locked': const LessonsPage(800), 'no lessons': const LessonsPage(801), 'lesson, video': const LessonPage(1), 'lesson': const LessonPage(2), 'lesson, being prepared': const LessonPage(3), 'add a lesson': const LessonFormPage(post: 803), 'quiz': QuizPage(2, long, lessons.quiz()), 'quiz, teacher': QuizPage(3, long, lessons.quiz(teacher: true)), 'quiz question': const QuestionPage({'q': 'Ano?', 'a': ['Oo', 'Hindi'], 'ok': 1}), 'edit a lesson': const LessonFormPage(id: 1), 'courses near me': const CoursesPage(filters: {'tab': 'nearby'}), 'course': const CoursePage(800), 'course, enrolled': const CoursePage(802), 'course, mine': const CoursePage(803), 'enroll': const EnrollPage(800), 'post a course': const CourseFormPage(), 'edit a course': const CourseFormPage(id: 803), 'copy a course': const CourseFormPage(copy: 803), 'message enrollees': const NoticesPage(803), 'messages from the teacher': const NoticesPage(802), 'no messages': const NoticesPage(801), 'enrollees': const EnrolleesPage(803),
    'gomatch': const MatchPage(), 'gomatch likes': const MatchPage(at: 1), 'gomatch matches': const MatchPage(at: 2), 'gomatch messages': const MatchPage(at: 3), 'gomatch chat': const MatchChatPage(7), 'gomatch profile': const MatchProfilePage(), 'gomatch safety': const MatchSafetyPage(), 'gomatch person': PersonPage(RoomSample((_) => '', (_) => long).people.first, reasons: const {'x': 'y'}),
    'calendar plan': const CalendarPage(), 'budget': const BudgetPage(), 'resume': const ResumePage(), 'portfolio': const ResumePage(at: 1),
    'rooms': const RoomsPage(), 'room': const RoomPage(61), 'channel': const RoomPage(63), 'room info': RoomInfoPage(61, RoomSample((_) => '', (_) => long).room({'do': 'get_chat'})), 'live map': const LiveMapPage(),
    'post': const PostPage(id: 1), 'product': const PostPage(id: 7), 'profile': const ProfilePage(id: 9), 'chat': const ChatPage(chat: 1, to: 9, name: 'Ana'),
    'settings': const SettingsPage(), 'site page': const SitePage('/goauto/listing/1'), 'pop-up form': const FormPage(modal: 'modules/add.php?type=group'), 'write a post': const ComposePage(), 'my day': const StoryCompose(), 'sell': const SellPage(), 'import many': const ManyPage(), 'import a listing': const ImportPage(left: 5), 'no imports left': const ImportPage(left: 0),
    'saved': postsPage('saved'), 'people': const PeoplePage(), 'requests': const PeoplePage(at: 1), 'pages': const PagesPage(), 'pages near me': const PagesPage(tab: 'near'), 'my pages': const PagesPage(at: 2), 'page': const SpacePage('page', 'sample12'), 'my page': const SpacePage('page', 'sample11'), 'quote': const QuotePage(12, long, [long]), 'quote requests': const PageRequestsPage('sample11'), 'business details': const PageDetailsPage('sample11'), 'page team': const PageTeamPage('sample11'), 'page, invited': const SpacePage('page', 'sample12'), 'page, appeal': const SpacePage('page', 'sample13'), 'page manage': const PageManagePage('sample11'), 'page people': const PageManagePage('sample11', show: 'people'), 'page replies': const PageManagePage('sample11', show: 'replies'), 'page history': const PageManagePage('sample11', show: 'history'), 'page owner': const PageOwnerPage(11, long, [{'id': 6, 'name': long}]), 'page chat': const ChatPage(chat: 204, name: long), 'page posts': PageShowPage(11, [{'key': 'market', 'name': long, 'n': 3, 'on': true}]), 'page invites': const PageInvitePage('sample11'), 'funding': const FundingPage(), 'my funding': const FundingPage(mine: true), 'funding post': const PostPage(id: 951), 'my funding post': const PostPage(id: 954), 'donate': DonatePage(951, const {'title': long, 'for': long, 'pct': 20, 'raised': '₱100', 'goal': '₱500', 'donations': 2, 'fee': 10}), 'ask for help': const FundingFormPage(), 'edit a request': const FundingFormPage(id: 954), 'my live request': const PostPage(id: 956), 'funding update': const FundingUpdatePage(956), 'withdraw': const WithdrawPage('wallet'), 'withdraw donations': const WithdrawPage('funding'), 'joined': const SpacesPage(at: 1), 'events': const EventsPage(), 'calendar': const EventsPage(at: 1), 'my events': const EventsPage(at: 2), 'event': const EventPage(1), 'going': const EventPage(2), 'tickets': const EventPage(3), 'watch': const BrowsePage('watch'), 'jobs': const JobsPage(), 'companies': const JobsPage(at: 1), 'my applications': const JobsPage(at: 2), 'my job posts': const JobsPage(at: 3), 'job': const JobPage(700), 'job, applied': const JobPage(702), 'job, mine': const JobPage(703), 'apply': const ApplyPage(700), 'post a job': const JobFormPage(), 'edit a job': const JobFormPage(id: 703), 'applicants': const ApplicantsPage(703), 'company': const CompanyPage(1), 'company form': const CompanyFormPage(id: 1), 'job alerts': const JobAlertsPage(), 'blogs': const BrowsePage('blogs'), 'games': const GamesPage(), 'ai': const AiPage(), 'notes': const NotesPage(), 'tasks': const NotesPage(at: 1), 'reminders': const NotesPage(at: 2), 'note': const NotePage(1), 'rich note': const NotePage(2), 'my day hub': MyDayPage(Paged('home')..start()), 'friends': friendsPage(9, long), 'groups': const SpacesPage(), 'search': const SearchPage(q: 'laptop'), 'group': const SpacePage('group', 'x'), 'group requests': const GroupRequestsPage('x'), 'group rules': const GroupRulesPage('x'), 'group members': const GroupMembersPage('x'), 'group blocked': const GroupBlockedPage('x'), 'appeals': const GroupAppealsPage(), 'appeal form': const AppealPage({'id': 7, 'title': long}), 'group history': const GroupHistoryPage('x'), 'decline': const Scaffold(body: DeclineSheet(long, [long, long])), 'photos': const PhotosPage(9),
    'my day viewer': StoryPage(days(), 0, plus: plus), 'music': const MusicPage(), 'close friends': const CloseFriendsPage(), 'scheduled': const ScheduledDayPage(), 'archive': const ArchivePage(), 'who': const WhoPage('post', 1), 'pick people': const PickPeople(title: long, button: 'Next'),
    'notifications': const NotifsPage(), 'market': const MarketPage(), 'explore': const ExplorePage(), 'hearts': HeartsPage(Kept.hearts, long), 'module': ModulePage('goauto', modules.first),
  };
  for (final dark in [false, true]) {
    pages.forEach((name, page) => testWidgets('$name ${dark ? 'dark' : 'light'}', (t) async {
          small(t);
          await t.pumpWidget(MaterialApp(theme: gkTheme(dark), home: page));
          await settle(t);
          expect(t.takeException(), isNull);
          expect(find.textContaining('No connection'), findsNothing);
          // all the way down, so every part is drawn
          for (var i = 0; i < 14; i++) { final l = find.byType(Scrollable); if (l.evaluate().isEmpty) break; await t.drag(l.last, const Offset(0, -500), warnIfMissed: false); await t.pump(const Duration(milliseconds: 200)); }
          final body = find.byType(ListView);
          if (body.evaluate().isNotEmpty) { for (var i = 0; i < 14; i++) { if (body.evaluate().isEmpty) break; await t.drag(body.first, const Offset(0, -500), warnIfMissed: false); await t.pump(const Duration(milliseconds: 200)); } }
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 5));
        }));
  }
}
