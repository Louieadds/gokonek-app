import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';
import 'site.dart';

const _types = {
  'application/pdf': 'pdf', 'application/zip': 'zip', 'text/csv': 'csv', 'text/plain': 'txt', 'text/markdown': 'md', 'application/msword': 'doc', 'application/vnd.ms-excel': 'xls', 'text/calendar': 'ics',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx', 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp', 'image/gif': 'gif',
};

/// The name the website gave the file, made safe for the phone's Downloads folder.
String fileName(String url, String? disposition, String type) {
  final d = disposition ?? '', star = RegExp(r"filename\*=(?:UTF-8'')?([^;]+)", caseSensitive: false).firstMatch(d)?[1];
  var n = '';
  if (star != null) { try { n = Uri.decodeComponent(star.replaceAll('"', '').trim()); } catch (_) {/* the plain name below */} }
  if (n.isEmpty) n = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(d)?[1]?.trim() ?? '';
  final last = Uri.tryParse(url)?.pathSegments.where((x) => x.isNotEmpty).lastOrNull ?? '';
  if (n.isEmpty && last.contains('.') && !last.endsWith('.php')) n = last;
  n = n.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
  final ext = _types[type] ?? 'bin';
  if (n.isEmpty) return 'GoKonek-${DateTime.now().millisecondsSinceEpoch}.$ext';
  return n.contains('.') ? n : '$n.$ext';
}

/// Opens a file of GoKonek without leaving the app: a picture is shown here; PDF, Word, Excel and the rest go to the
/// phone's Downloads and open in the member's own reader. The member's sign-in goes only to gokonek.com.
Future<void> openFile(BuildContext context, String url) async {
  final u = Uri.parse(AppConfig.site).resolve(url);
  if (GkApi.sample != null) return Native.say(context, 'Saved in Downloads');
  Native.say(context, 'Opening the file…');
  File? f;
  try {
    final r = await GkApi.file(u);
    final type = '${r.headers['content-type']}'.split(';').first.trim().toLowerCase();
    if (!context.mounted) return;
    if (type == 'text/html') {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Native.push(SitePage(u.hasQuery ? '${u.path}?${u.query}' : u.path));
      return;
    }
    if (type.startsWith('image/')) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Native.push(FilePicture(r.bodyBytes, fileName('$u', r.headers['content-disposition'], type)));
      return;
    }
    if (kIsWeb) return;
    final name = fileName('$u', r.headers['content-disposition'], type);
    f = File('${Directory.systemTemp.path}/$name');
    await f.writeAsBytes(r.bodyBytes);
    final said = await Native.keepFile(f.path, name, type.isEmpty ? 'application/octet-stream' : type);
    if (said == 'opened' || said == 'saved') {
      if (context.mounted) Native.say(context, 'Saved in Downloads: $name');
    } else {
      Native.outside('$u'); // a phone without this: its own browser takes the file
    }
  } catch (e) {
    if (context.mounted) Native.say(context, e is GkError ? e : 'The file could not be opened. Please check your connection and try again.');
  } finally {
    try { await f?.delete(); } catch (_) {/* the phone clears it later */}
  }
}

/// A private picture (a receipt, a proof of payment): zoom it, or keep it in the gallery.
class FilePicture extends StatelessWidget {
  final Uint8List bytes;
  final String name;
  const FilePicture(this.bytes, this.name, {super.key});

  Future<void> _keep(BuildContext context) async {
    final f = File('${Directory.systemTemp.path}/$name');
    try {
      await f.writeAsBytes(bytes);
      await Native.keepPhoto(f.path);
      if (context.mounted) Native.say(context, 'Saved to your gallery');
    } catch (_) {
      if (context.mounted) Native.say(context, 'The picture could not be saved. Please allow photos for GoKonek, then try again.');
    } finally {
      try { await f.delete(); } catch (_) {/* the phone clears it later */}
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, actions: [IconButton(tooltip: 'Save to gallery', icon: const Icon(Icons.download_outlined), onPressed: () => _keep(context))]),
        body: SizedBox.expand(child: InteractiveViewer(maxScale: 6, child: Image.memory(bytes, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white, size: 48))))),
      );
}
