// A demo on a virtual phone: the real camera, QR reader, call screen and live engine of the app, with made-up data.
// Not part of the app. Every step prints a line "GKDEMO name: result".
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:gokonek_app/incoming_call.dart';
import 'package:gokonek_app/native/look.dart';
import 'package:gokonek_app/scanner.dart';

const _qr = 'iVBORw0KGgoAAAANSUhEUgAAAQgAAAEIAQAAAACLjVdSAAABY0lEQVR4Xu2Y3arDMAyDk7H3f2UP/ThrSmH3Uzw4PZTd5JskO541ftTr1xfON251iO11ePwvjzeONnW+GmMWPtc3Yb8+eYAEGcwa+PDRnLLcIB5goUYza0z+u95E8uiapnGpLB77aWuMug8kkTyKGOAUpAgjpcFk8VB+uMGwv7DHfN+E8UBzvRTAlAK1K0sfPC09MpGlaLdUx1JMGA/qg7nhfgt9eCTjI4yH3FBQiETR09gyTZZfJAv/dXhYH86RSB6LRMOZ1EyqXzpGnaQdptROlj7UX2yaHjvkFDfdLB6cx3B+aAMW4YiqziJOWTzcb01BD/vFUAJ5rNttb4Ium6EwHtt+jMpAu9UaRJWlj20/9r3fIk4NJJGHt2GIVFxgfONXqGbx2E6rIYxNpjC/B/pl46FbnRdBFEqcPrxP9uxFAMpUr9jT/LLtx3Tvp1U0meXp47Yfe6jgPH2sw2OvwyOZxwdDD4UT+Qi1ewAAAABJRU5ErkJggg==';
void _log(String s) => print('GKDEMO $s'); // ignore: avoid_print

void main() => runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: gkTheme(false), home: const _Demo()));

class _Demo extends StatefulWidget {
  const _Demo();
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  String _step = 'Starting';
  Widget? _show;
  @override
  void initState() { super.initState(); _run(); }

  Future<void> _try(String name, Future<String> Function() f, {int seconds = 45}) async {
    setState(() { _step = name; _show = null; });
    try { _log('$name: ${await f().timeout(Duration(seconds: seconds))}'); } catch (e) { _log('$name: FAILED $e'); }
  }

  Future<void> _run() async {
    await Future.delayed(const Duration(seconds: 2));
    _log('permissions: camera ${await Permission.camera.isGranted}, microphone ${await Permission.microphone.isGranted}');
    // 1. the reader itself, on a picture of a ticket
    await _try('QR picture', () async {
      final f = File('${Directory.systemTemp.path}/ticket.png')..writeAsBytesSync(base64Decode(_qr));
      final c = MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);
      final r = await c.analyzeImage(f.path);
      await c.dispose();
      return 'read "${r?.barcodes.firstOrNull?.rawValue}"';
    });
    // 2. the scanner of the app with the camera on
    await _try('QR camera', () async {
      final c = MobileScannerController(formats: const [BarcodeFormat.qrCode], autoStart: false);
      setState(() => _show = MobileScanner(controller: c));
      await Future.delayed(const Duration(milliseconds: 500));
      await c.start();
      await Future.delayed(const Duration(seconds: 6));
      final v = c.value;
      final out = 'camera running ${v.isRunning}, picture ${v.size.width.round()}x${v.size.height.round()}, error ${v.error?.errorCode}';
      setState(() => _show = null);
      await c.dispose();
      return out;
    });
    await _try('Ticket scanner page', () async {
      setState(() => _show = TicketScanner((s) => _log('scanner saw $s')));
      await Future.delayed(const Duration(seconds: 12));
      return 'shown';
    });
    // 3. the live and call engine with this phone's camera; no channel is joined
    await _try('Live engine', () async {
      final e = createAgoraRtcEngine(), got = Completer<String>();
      await e.initialize(const RtcEngineContext(appId: '00000000000000000000000000000000', channelProfile: ChannelProfileType.channelProfileLiveBroadcasting));
      final v = await e.getVersion();
      e.registerEventHandler(RtcEngineEventHandler(
        onLocalVideoStateChanged: (_, s, why) { _log('camera of the live engine: $s $why'); if (s == LocalVideoStreamState.localVideoStreamStateCapturing && !got.isCompleted) got.complete('capturing'); },
        onError: (c, m) => _log('live engine says $c $m'),
      ));
      await e.enableVideo();
      await e.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      setState(() => _show = AgoraVideoView(controller: VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0))));
      await e.startPreview();
      final s = await got.future.timeout(const Duration(seconds: 20), onTimeout: () => 'no camera picture');
      await Future.delayed(const Duration(seconds: 10));
      setState(() => _show = null);
      await e.stopPreview();
      await e.release();
      return 'version ${v.version}, $s';
    }, seconds: 60);
    // 4. the ringing screen, the same one a real call push opens
    await _try('Incoming call', () async {
      final seen = <String>[];
      final sub = FlutterCallkitIncoming.onEvent.listen((e) => seen.add('${e?.event}'));
      await showIncomingCall({'call_id': '987654', 'name': 'Demo Caller', 'video': '1'});
      await Future.delayed(const Duration(seconds: 14));
      final on = await FlutterCallkitIncoming.activeCalls();
      await FlutterCallkitIncoming.endCall(callUuid('987654'));
      await Future.delayed(const Duration(seconds: 2));
      await sub.cancel();
      return 'ringing ${on is List && on.isNotEmpty}, events $seen';
    });
    setState(() { _step = 'Done'; _show = null; });
    _log('done');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_step)),
        body: _show ?? const Center(child: CircularProgressIndicator()),
      );
}
