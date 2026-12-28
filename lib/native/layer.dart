import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../store_rules.dart';
import 'account.dart';
import 'ads.dart';
import 'ai.dart';
import 'api.dart';
import 'browse.dart';
import 'business.dart';
import 'chat.dart';
import 'compose.dart';
import 'courses.dart';
import 'events.dart';
import 'funding.dart';
import 'groupadmin.dart';
import 'home.dart';
import 'jobs.dart';
import 'keep.dart';
import 'lists.dart';
import 'many.dart';
import 'live.dart';
import 'look.dart';
import 'livemap.dart';
import 'match.dart';
import 'more.dart';
import 'notes.dart';
import 'pagecare.dart';
import 'pages.dart';
import 'people.dart';
import 'plan.dart';
import 'post.dart';
import 'profile.dart';
import 'property.dart';
import 'reels.dart';
import 'rooms.dart';
import 'site.dart';
import 'spaceedit.dart';
import 'talk.dart';
import 'tickets.dart';
import 'wallet.dart';
import 'extras.dart';
import 'files.dart';
import 'game.dart';
import 'mystore.dart';

/// The native part of the app: Home, Reels and Messages with their own page stack, drawn over the web view.
/// The web view stays loaded behind it for everything that has no native screen yet, and for calls.
class NativeLayer extends StatefulWidget {
  final bool visible;
  final int tab;
  /// True once gokonek.com allows the native screens for this member (or the saved feed shows it did last time).
  final ValueChanged<bool> onAvailable;
  const NativeLayer({super.key, required this.visible, required this.tab, required this.onAvailable});
  @override
  State<NativeLayer> createState() => NativeLayerState();
}

class NativeLayerState extends State<NativeLayer> with WidgetsBindingObserver {
  final _home = GlobalKey<HomeScreenState>();
  final _tab = ValueNotifier<int>(0);
  final _rev = ValueNotifier<int>(0); // the pages inside the navigator do not rebuild with this widget
  late Paged _feed, _reels, _chats;
  bool _on = false, _ahead = false;
  int? _uid;
  int _member = 0; // a new number rebuilds every screen for the next member
  Timer? _tick, _ringer;
  late final _watch = _Watch(_front);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Native.off = _forget;
    Native.as.addListener(_switched);
    _make();
    _feed.start();
    _tick = Timer.periodic(const Duration(seconds: 45), (_) => _counts());
    _ringer = Timer.periodic(const Duration(seconds: 12), (_) => _calls());
  }

  void _make() {
    final own = Native.as.value.isEmpty; // what a page sees is not kept as the member's own
    _feed = Paged('home', listKey: 'posts', saveAs: own ? 'home' : null, onFirst: _first);
    _reels = Paged('reels', saveAs: 'reels');
    _chats = Paged('chats', saveAs: own ? 'chats' : null);
  }

  /// The member uses GoKonek as a page now, or as themself again: every screen starts over.
  void _switched() {
    if (!_on || !mounted) return;
    Native.nav.currentState?.popUntil((r) => r.isFirst);
    _ahead = false;
    _make();
    _member++;
    _rev.value++;
    _feed.start();
  }

  void _first(Json j) {
    _uid = j['uid'] as int?;
    if (j['me'] is Map) Native.me.value = Map<String, dynamic>.from(j['me'] as Map);
    if (j['story'] is Map) GkApi.dayKey = '${(j['story'] as Map)['key'] ?? ''}';
    if (j['counts'] is Map) Native.counts.value = Map<String, dynamic>.from(j['counts'] as Map);
    if (!_on) { _on = true; WidgetsBinding.instance.addPostFrameCallback((_) => widget.onAvailable(true)); }
    if (_ahead) return;
    _ahead = true;
    Heads.load();
    // once Home is up, load the other screens ahead so they are ready when tapped
    Future.delayed(const Duration(seconds: 2), () { if (mounted && _on) { _reels.start(); _chats.start(peek: true); _rev.value++; _stock(); } });
  }

  /// Then, one after another and without hurry, the first page of the Marketplace, the modules, notifications and the menu pages:
  /// they are on the phone before they are opened.
  Future<void> _stock() async {
    final who = _member, now = DateTime.now().millisecondsSinceEpoch, was = (await Saved.read('stock'))?['t'] as int? ?? 0;
    if (now - was < 20 * 60 * 1000) return; // fresh enough: do not spend the member's data again
    Saved.write('stock', {'t': now});
    Future<void> keep(String action, String key, [Map<String, String> q = const {}]) async {
      if (!mounted || who != _member || !_on) return;
      try {
        final j = await GkApi.get(action, q);
        if (mounted && who == _member && _on && j['ok'] == true) await Saved.write(key, j);
      } catch (_) {/* it loads when it is opened */}
    }
    await keep('market', 'market');
    await keep('notifs', 'notifs', {'peek': '1'});
    for (final m in modules) { final id = Uri.parse(m.url).pathSegments.first; if (id != 'market') await keep('module', 'm_$id', {'m': id}); }
    try { await Setup.load(); } catch (_) {}
    for (final p in const ['/settings', '/wallet']) {
      if (!mounted || who != _member || !_on) return;
      try { final j = await GkApi.page(path: p); if (j['blocks'] is List && mounted && who == _member) await Saved.page('p_$p', j); } catch (_) {}
    }
  }

  Future<void> _counts() async {
    if (!_on || WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) return;
    try {
      final j = await GkApi.get('counts');
      if (!mounted || j['ok'] != true) return;
      final had = Native.counts.value['messages'];
      Native.counts.value = Map<String, dynamic>.from(j['counts'] as Map);
      if (had != Native.counts.value['messages']) _chats.refresh(peek: true);
    } catch (_) {/* next time */}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.resumed) { _counts(); _calls(); } }

  /// A GoMatch call rings here too, for members who are on GoMatch.
  void _calls() {
    final life = WidgetsBinding.instance.lifecycleState;
    if (_on && Native.counts.value['gm'] == true && (life == null || life == AppLifecycleState.resumed)) Talk.now.check();
  }

  @override
  void didUpdateWidget(NativeLayer old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _tab.value = widget.tab;
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _front(); });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Native.as.removeListener(_switched);
    _tick?.cancel(); _ringer?.cancel();
    super.dispose();
  }

  void _front() {
    final now = !widget.visible ? -2 : (Native.nav.currentState?.canPop() ?? false) ? -1 : widget.tab;
    if (now == Native.front.value) return;
    Native.front.value = now;
    if (now == 2) _opened();
  }

  void _opened() { _chats.refresh(); Native.counts.value = {...Native.counts.value, 'messages': 0}; }

  /// The page says who is signed in. Someone else (or nobody): never show the previous member's things.
  Future<void> userChanged(int? uid) async {
    if (uid != null && uid == _uid) return;
    if (_uid != null || uid == null) await _forget();
    if (uid != null) await _feed.refresh();
  }

  Future<void> _forget() async {
    if (_uid == null && !_on) return;
    _on = false;
    _ahead = false;
    _uid = null;
    Talk.now.end();
    Native.me.value = {};
    Native.as.value = {};
    FundingSend.forget();
    Setup.now = {};
    GkApi.forgetKeys();
    Kept.forget();
    Native.nav.currentState?.popUntil((r) => r.isFirst);
    Native.counts.value = {'messages': 0, 'notifs': 0};
    _make();
    _member++;
    _rev.value++;
    widget.onAvailable(false);
    await Saved.clear();
  }

  /// Tab tapped again: close what is open on top, then back to the top with fresh things.
  void again(int tab) {
    final n = Native.nav.currentState;
    if (n != null && n.canPop()) return n.popUntil((r) => r.isFirst);
    if (tab == 0) _home.currentState?.toTop();
    if (tab == 1) _reels.refresh();
    if (tab == 2) _chats.refresh();
  }

  void root() => Native.nav.currentState?.popUntil((r) => r.isFirst);
  void refreshHome() => _feed.refresh();

  /// Back: true when a native page was closed.
  bool back() {
    final n = Native.nav.currentState;
    if (n == null || !n.canPop()) return false;
    n.maybePop();
    return true;
  }

  /// First words of an address that are not a member's name.
  static const _known = {'admincp', 'modcp', 'ads', 'agarwood', 'ai-chat', 'api', 'apis', 'badge-store', 'blogs', 'boosted', 'connect', 'contacts', 'contests', 'contest', 'courses', 'create_course', 'create_lms', 'course_page', 'course_feed', 'enrolled_course', 'dating', 'developers', 'directory', 'esports', 'events', 'fitness', 'food', 'forums', 'funding', 'games', 'gkapp', 'gkpay', 'gobusiness', 'goevents', 'goauto', 'goproperty', 'goservices', 'goclean', 'gotranslate', 'gomatch', 'gonotes', 'hotels', 'im', 'influencers', 'jobs', 'live', 'live-map', 'lms', 'lms_post', 'market', 'merits', 'movie', 'movies', 'music', 'my', 'my_course', 'offers', 'packages', 'photos', 'portfolio', 'reset', 'revoke', 'services', 'settings', 'share', 'signin', 'signout', 'signup', 'sohbet', 'started', 'static', 'statistics', 'storage', 'support', 'tickets', 'upgraded', 'wallet', 'watch', 'activation', 'content', 'dtr-app', 'android', 'app-login', 'people'};
  /// What stays a website page: signing in and out, admin panels, and pages of payment companies.
  static final _web = RegExp(r'^/(admincp|modcp|sign(in|up|out)|reset|connect|gkpay|im|music|movies?|contests?|goauto/admin|goproperty/(admin|console)|goservices/admin|market/(edit|cart|checkout)|settings/payments)(/|$|\?)');

  static Future<void> _checkCertificate() async {
    final c = Native.nav.currentContext;
    if (c == null) return;
    final t = await askText(c, 'Check a certificate', lines: 1, max: 40, button: 'Check', hint: 'Code on the certificate');
    if (t != null && t.trim().isNotEmpty) Native.push(CertificatePage(t.trim()));
  }

  /// Opens the address in a native screen. False: the website has to show it.
  static bool show(Uri u) {
    final s = u.pathSegments.where((x) => x.isNotEmpty).toList();
    final q = {...u.queryParameters}..remove('notify_id');
    if (StoreRules.isBlocked(u)) { final c = Native.nav.currentContext; if (c != null) Native.say(c, StoreRules.notice); return true; }
    if (s.isEmpty) { Native.goTab(0); return true; }
    final a = s[0], id = s.length > 1 ? int.tryParse(s[1]) : null, one = s.length == 1;
    // the seller's AI auto-reply has a page of its own in the app
    if (u.path == '/content/plugins/gk-ai-reply/seller.php') { Native.push(const SitePage('/content/plugins/gk-ai-reply/seller.php')); return true; }
    if (RegExp(r'\.(apk|exe)$', caseSensitive: false).hasMatch(u.path)) { Native.outside('$u'); return true; }
    if (RegExp(r'\.(php|html?|txt|xml|json|csv|pdf|docx?|xlsx?|zip|jpe?g|png|webp|mp4)$', caseSensitive: false).hasMatch(u.path)) {
      final c = Native.nav.currentContext;
      if (c == null || a == 'gkpay' || a == 'gkapp') return false;
      openFile(c, '$u');
      return true;
    }
    Widget? w;
    if (q.isEmpty) {
      if (one) {
        switch (a) {
          case 'reels': Native.goTab(1); return true;
          case 'messages': Native.goTab(2); return true;
          case 'notifications': w = const NotifsPage();
          case 'market': w = const MarketPage();
          case 'saved' || 'memories' || 'popular' || 'discover': w = postsPage(a);
          case 'groups': w = const SpacesPage();
          case 'pages': w = const PagesPage();
          case 'people': w = const PeoplePage();
          case 'goevents' || 'events': w = const EventsPage();
          case 'watch' || 'blogs' || 'courses' || 'offers': w = BrowsePage(a);
          case 'games': w = const GamesPage();
          case 'settings': w = const SettingsPage();
          case 'ai-chat': w = const AiPage();
          case 'gonotes' when u.fragment == '/calendar': w = const CalendarPage();
          case 'gonotes' when u.fragment == '/budget': w = const BudgetPage();
          case 'gonotes' when u.fragment == '/resume' || u.fragment == '/portfolio': w = ResumePage(at: u.fragment == '/portfolio' ? 1 : 0);
          case 'gonotes': if (u.fragment.isEmpty || u.fragment == '/' || RegExp(r'^/(notes|tasks|reminders)$').hasMatch(u.fragment)) w = NotesPage(at: u.fragment == '/tasks' ? 1 : u.fragment == '/reminders' ? 2 : 0);
          case 'search': w = const SearchPage();
          case 'gomatch': w = const MatchPage();
          case 'live-map': w = const LiveMapPage();
          case 'chat': w = const RoomsPage();
        }
        for (final m in modules) { if (w == null && Uri.parse(m.url).pathSegments.first == a) w = a == 'goproperty' ? const PropertyPage(home: true) : a == 'gobusiness' ? const BusinessPage() : ModulePage(a, m); }
      } else if (id != null && s.length == 2) {
        if (a == 'posts' || a == 'reels') w = PostPage(id: id, link: true);
        if (a == 'messages') w = ChatPage(chat: id);
      }
      if (a == 'people' && s.length == 2) w = PeoplePage(at: s[1] == 'sent_requests' ? 2 : 1);
      if (a == 'groups' && s.length == 4 && s[2] == 'settings') w = switch (s[3]) { 'requests' => GroupRequestsPage(s[1]), 'rules' => GroupRulesPage(s[1]), 'members' => GroupMembersPage(s[1]), 'blocked' => GroupBlockedPage(s[1]), 'history' => GroupHistoryPage(s[1]), _ => null };
      if ((a == 'groups' || a == 'pages') && s.length == 2) {
        final at = const {'joined': 1, 'liked': 1, 'manage': 2}[s[1]];
        w = s[1] == 'category' ? null : a == 'groups' ? (at != null ? SpacesPage(at: at) : SpacePage('group', s[1])) : at != null ? PagesPage(at: at) : SpacePage('page', s[1]);
      }
      if (a == 'pages' && s.length == 4 && s[2] == 'settings') w = switch (s[3]) { 'business' => PageDetailsPage(s[1]), 'admins' => PageTeamPage(s[1]), 'verification' => PageVerifyPage(s[1]), _ => null };
      if (a == 'pages' && s.length == 3 && s[2] == 'invites') w = PageInvitePage(s[1]);
    }
    if (a == 'pages' && s.length == 3 && s[2] == 'settings') w = PageEditPage(s[1]);
    if (a == 'pages' && s.length == 3 && s[2] == 'requests') w = const ['comments', 'people', 'replies', 'history'].contains(q['show']) ? PageManagePage(s[1], show: q['show']!) : PageRequestsPage(s[1], state: q['state'] ?? '');
    if (a == 'pages' && s.length == 2 && q['tab'] == 'invites') w = const PagesPage(at: 1, tab: 'invites');
    if (a == 'funding' && one) w = FundingPage(mine: q['view'] == 'mine', kind: q['kind'] ?? '', near: q['sort'] == 'near', find: q['query'] ?? '');
    if (q.isEmpty) {
      if (u.path == '/wallet/payments') w = const WithdrawPage('wallet');
      if (u.path == '/settings/funding') w = const WithdrawPage('funding');
      if (u.path == '/settings/monetization/payments') w = const WithdrawPage('monetization');
    }
    if (a == 'jobs' && !q.containsKey('page')) {
      final co = int.tryParse(q['company'] ?? ''), cat = s.length > 2 && s[1] == 'category' ? int.tryParse(s[2]) : null, at = const {'companies': 1, 'applied': 2, 'manage': 3}[q['view']] ?? 0;
      w = co != null ? CompanyPage(co) : JobsPage(at: at, filters: {if (at == 0) ...{...q}..remove('view'), if (cat != null) 'category_id': '$cat', if (s.length > 2 && s[1] == 'search') 'query': s[2]});
    }
    if (a == 'ads') {
      final ed = s.length > 2 && s[1] == 'edit' ? int.tryParse(s[2]) : null;
      if (ed != null) w = AdFormPage(id: ed);
      if (s.length == 2 && s[1] == 'new') w = AdFormPage(post: q['post'] ?? '', event: q['event'] ?? '', shop: q['gobusiness'] ?? '');
      if (one && int.tryParse(q['leads'] ?? '') != null && !q.containsKey('export')) w = LeadsPage(int.parse(q['leads']!));
      if (one && !q.containsKey('report') && !q.containsKey('leads')) w = AdsPage(at: q['status'] ?? '');
    }
    if (a == 'wallet' && s.length == 2) w = s[1] == 'send' ? const SendMoneyPage() : s[1] == 'add' ? const AddFundsPage() : w;
    if (a == 'groups' && s.length == 3 && s[2] == 'settings') w = GroupEditPage(s[1]);
    if (a == 'groups' && s.length == 2 && q.containsKey('pending')) w = GroupPendingPage(s[1]);
    if (a == 'groups' && s.length == 1 && q['appeal'] == '1') w = const GroupAppealsPage();
    if (a == 'settings' && one && q.containsKey('show_categories')) w = const SettingsPage(); // the menu link of the website on a phone
    if (a == 'settings' && s.length == 2 && s[1] == 'storage' && q['free'] == '1') w = const FreeSpacePage();
    if (a == 'market' && s.length == 2 && s[1] == 'new') w = const SellPage();
    if (a == 'market' && one && q['many'] == '1') w = const ManyPage();
    if (a == 'games' && s.length > 1) w = id != null ? GamePage(id) : const GamesPage();
    if (a == 'games' && w == null) w = const GamesPage();
    if (a == 'market' && one && q['mine'] == '1' && q['arrange'] == '1') w = const ArrangePage();
    if (a == 'market' && one && q['mine'] == '1' && q['tools'] == '1') w = const MyStorePage();
    if (a == 'share') w = ComposePage(text: q['url'] ?? q['text'] ?? '');
    if (a == 'started') { Native.goTab(0); return true; }
    if (a == 'posts' && id != null && w == null) w = PostPage(id: id, link: true);
    if (a == 'gonotes' && w == null) { final n = RegExp(r'^/note/(\d+)').firstMatch(u.fragment)?[1]; w = n != null ? NotePage(int.parse(n)) : u.fragment.startsWith('/settings') ? const NotesSettingsPage() : const NotesPage(); }
    if (a == 'my' && s.length == 2 && s[1] == 'jobs') w = const JobsPage(at: 3);
    if (a == 'goevents' && s.length >= 2) {
      final e = s[1] == 'event' && s.length == 3 ? int.tryParse(s[2].split('-').first) : null;
      if (e != null && q.isEmpty) w = EventPage(e);
      if (s.length == 2 && s[1] == 'calendar') w = const EventsPage(at: 1);
      if (s.length == 2 && s[1] == 'my') w = const EventsPage(at: 2);
      if (s.length == 2 && s[1] == 'created') w = const EventsPage(at: 3);
      if (s.length == 2 && s[1] == 'browse' && q['near'] == null) w = EventsPage(filters: q);
    }
    if (a == 'goevents' && w == null && s.length == 3) {
      if (s[1] == 'my' && s[2] == 'tickets') w = const TicketsPage();
      if (s[1] == 'my' && s[2] != 'tickets') w = const EventsPage(at: 2);
      if (s[1] == 'ticket' && RegExp(r'^[rt]\d+$').hasMatch(s[2])) w = PassPage(s[2]);
      if (s[1] == 'order' || s[1] == 'checkout') w = OrderPage(s[2]);
      if (s[1] == 'checkin' && int.tryParse(s[2]) != null) w = CheckInPage(int.parse(s[2]), code: q['code'] ?? '');
    }
    if (a == 'gobusiness' && one && q.isNotEmpty) {
      final f = BizFilter.of(u);
      if (f != null) w = BusinessPage(filter: f);
    }
    if (a == 'goproperty' && s.length > 1) {
      if (s.length == 2 && s[1] == 'search' && !u.queryParametersAll.keys.any((k) => k.startsWith('user'))) {
        final f = PropFilter.of(u);
        if (f != null) w = PropertyPage(filter: f, place: PropFilter.placeOf(u));
      }
      if (s.length == 2 && s[1] == 'find') w = PropertyPage(filter: PropFilter.of(u), open: q['gps'] == '1' ? 'near' : 'filter');
      if (s[1] == 'dashboard' && s.length == 3 && s[2] == 'listings') w = const MyPropertiesPage();
      if (s[1] == 'import' && s.length == 2 && (q['tab'] == null || q['tab'] == 'ext' || q['tab'] == 'bookmark')) w = const SitePage('/goproperty/import?tab=link', title: 'Import listings'); // the other two need a computer
    }
    if (a == 'messages' && one && (int.tryParse(q['uid'] ?? '') ?? 0) > 0) w = ChatPage(to: int.parse(q['uid']!));
    if (a == 'live' && one) w = GoLivePage(on: {for (final k in const ['page', 'group', 'event']) if (int.tryParse(q['${k}_id'] ?? '') != null) k: q['${k}_id']!});
    if (a == 'gomatch' && s.length > 1 && q.isEmpty) {
      final m = s[1] == 'chat' && s.length > 2 ? int.tryParse(s[2]) : null;
      w = m != null ? MatchChatPage(m) : switch (s[1]) { 'discover' => const MatchPage(), 'likes' => const MatchPage(at: 1), 'matches' => const MatchPage(at: 2), 'chat' => const MatchPage(at: 3), 'profile' || 'setup' => const MatchProfilePage(), 'settings' => const MatchSafetyPage(), _ => null };
    }
    if (a == 'gomatch' && q.length == 1 && int.tryParse(q['match'] ?? '') != null) w = MatchChatPage(int.parse(q['match']!));
    if (a == 'chat' && q.length == 1 && int.tryParse(q['chat'] ?? '') != null) w = RoomPage(int.parse(q['chat']!));
    if (a == 'courses' && !q.containsKey('page')) {
      final cat = s.length > 2 && s[1] == 'category' ? int.tryParse(s[2]) : null, at = const {'centers': 1, 'enrolled': 2, 'manage': 3}[q['view']] ?? 0, ce = int.tryParse(q['center'] ?? ''), pays = int.tryParse(q['payments'] ?? ''), ls = int.tryParse(q['lessons'] ?? ''), msg = int.tryParse(q['notices'] ?? ''), one1 = int.tryParse(q['lesson'] ?? '');
      final code = (q['verify'] ?? '').trim();
      if (q.containsKey('verify') && code.isEmpty) { _checkCertificate(); return true; }
      w = code.isNotEmpty ? CertificatePage(code) : msg != null ? NoticesPage(msg) : ls != null ? (one1 != null ? LessonPage(one1) : LessonsPage(ls)) : pays != null ? CoursePaymentsPage(pays) : ce != null ? CenterPage(ce) : CoursesPage(at: at, filters: {if (at == 0) ...{...q}..remove('view'), if (cat != null) 'category_id': '$cat', if (s.length > 2 && s[1] == 'search') 'query': s[2]});
    }
    if (a == 'my' && s.length == 2 && s[1] == 'courses') w = const CoursesPage(at: 3);
    if (a == 'search') w = SearchPage(q: q['query'] ?? (s.length > 2 ? s[2] : ''));
    if (w == null) {
      // settings and categories of groups and pages are read from the website and drawn here
      if ((a == 'groups' || a == 'pages') && s.length > 2 && (s[2] == 'settings' || s[1] == 'category' || s[2] == 'reviews')) { Native.push(SitePage(q.isEmpty ? u.path : '${u.path}?${u.query}')); return true; }
      if (a == 'messages' && s.length == 2 && s[1] == 'new') { Native.goTab(2); return true; }
      if (a == 'messages') { Native.goTab(2); return true; }
      if (a == 'gomatch') { Native.push(const MatchPage()); return true; }
      if (a == 'chat') { Native.push(const RoomsPage()); return true; }
      if (a == 'ai-chat') { Native.push(const AiPage()); return true; }
      if (a == 'live-map') { Native.push(const LiveMapPage()); return true; }
      final path = q.isEmpty ? u.path : '${u.path}?${u.query}';
      if (_web.hasMatch(path)) return false;
      w = !_known.contains(a) && RegExp(r'^[A-Za-z0-9._]+$').hasMatch(a) ? (one || s.length == 2 && const {'photos', 'videos', 'reels', 'friends', 'followers', 'followings', 'likes', 'groups', 'events', 'products'}.contains(s[1]) ? ProfilePage(username: a) : s.length == 2 && s[1] == 'badges' ? SitePage(path, title: 'Badges') : SitePage(path)) : SitePage(path);
    }
    Native.push(w);
    return true;
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        child: HeroControllerScope.none(
          child: Column(children: [
            Expanded(child: Navigator(
              key: Native.nav,
              observers: [_watch],
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (_) => ValueListenableBuilder<int>(
                  valueListenable: _tab,
                  builder: (_, t, __) => _Tabs(this, t),
                ),
              ),
            )),
            const AsBar(),
          ]),
        ),
      );
}

class _Tabs extends StatelessWidget {
  final NativeLayerState s;
  final int tab;
  const _Tabs(this.s, this.tab);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s._rev,
        builder: (_, __) => IndexedStack(index: tab, key: ValueKey(s._member), children: [
          HomeScreen(s._feed, key: s._home),
          if (s._ahead) ReelsScreen(s._reels, key: ValueKey('r${s._member}')) else const ColoredBox(color: Colors.black),
          if (s._ahead) ChatsScreen(s._chats, key: ValueKey('c${s._member}')) else const SizedBox(),
        ]),
      );
}

class _Watch extends NavigatorObserver {
  final VoidCallback changed;
  _Watch(this.changed);
  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => changed());
  @override
  void didPush(Route route, Route? previousRoute) => _later();
  @override
  void didPop(Route route, Route? previousRoute) => _later();
}
