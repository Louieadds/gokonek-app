// A check on a virtual phone: what the Share list hands to the app (tool/MainActivity.kt.txt, lib/native/share_in.dart). Not part of the app.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gokonek_app/native/share_in.dart';

void _log(String s) => print('GKSHARE $s'); // ignore: avoid_print

Future<void> _take() async {
  try {
    final r = await ShareIn.take();
    if (r.files.isEmpty && r.text.isEmpty) return _log('nothing');
    _log('text=[${r.text}] files=${r.files.length} skipped=${r.skipped}');
    for (final l in await ShareIn.shots([for (final f in r.files) '${f['path']}'])) {
      for (final p in l) {
        final b = await File(p).readAsBytes(), i = await decodeImageFromList(b);
        _log('part ${i.width}x${i.height} ${b.length ~/ 1024}KB of ${l.length}');
      }
    }
    _log('broken=${await ShareIn.shots(['/nothing/here.png'])}');
  } catch (e) {
    _log('ERROR $e');
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ShareIn.channel.setMethodCallHandler((c) async { if (c.method == 'shared') _take(); });
  _take();
  runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('Share demo')))));
}
