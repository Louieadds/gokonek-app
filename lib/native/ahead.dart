import 'dart:async';

import 'api.dart';

/// Loads the pictures of the next few posts before the member scrolls to them, two at a time, onto the phone's own picture store.
class Ahead {
  /// Saves one picture on the phone (the app fills it; the tests and the mobile view have none).
  static Future<void> Function(String url)? fetch;
  static final _wait = <String>[];
  static final _had = <String>{};
  static int _now = 0;

  static List<String> pictures(Json x) {
    String of(Object? m, String k) => m is Map ? '${m[k] ?? ''}' : '';
    final photos = x['photos'];
    return {
      if (photos is List) for (final p in photos.take(4)) if (p is String) p,
      of(x['video'], 'thumb'), of(x['card'], 'image'),
      for (final k in const ['image', 'thumb', 'cover', 'picture', 'avatar']) if (x[k] is String) x[k] as String,
    }.where((u) => u.startsWith('https://')).toList();
  }

  /// Item [at] of the list is being drawn: get the ones after it.
  static void after(List<Json> l, int at, {int next = 5}) {
    if (fetch == null) return;
    for (var i = at + 1; i <= at + next && i < l.length; i++) {
      for (final u in pictures(l[i])) { if (_had.add(u)) _wait.add(u); }
    }
    if (_had.length > 4000) _had.clear();
    while (_wait.length > 40) { _had.remove(_wait.removeAt(0)); } // scrolled past: the newest matter
    _go();
  }

  static void _go() {
    while (_now < 2 && _wait.isNotEmpty) {
      final u = _wait.removeAt(0);
      _now++;
      fetch!(u).timeout(const Duration(seconds: 20)).catchError((_) { _had.remove(u); }).whenComplete(() { _now--; _go(); });
    }
  }
}
