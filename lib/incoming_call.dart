import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

/// The ringing screen needs a UUID; make a stable one from the site's call number.
String callUuid(String callId) => '00000000-0000-4000-8000-${callId.replaceAll(RegExp(r'\D'), '').padLeft(12, '0')}';

/// Full-screen "incoming call" with Answer and Decline, also when the app is closed or the phone is locked.
Future<void> showIncomingCall(Map<String, dynamic> d) async {
  final id = '${d['call_id'] ?? ''}';
  if (id.isEmpty) return;
  final video = '${d['video']}' == '1';
  final name = '${d['name'] ?? 'GoKonek'}';
  final params = CallKitParams(
    id: callUuid(id),
    nameCaller: name,
    appName: 'GoKonek',
    handle: video ? 'Video call' : 'Voice call',
    type: video ? 1 : 0,
    duration: 40000,
    textAccept: 'Answer',
    textDecline: 'Decline',
    missedCallNotification: const NotificationParams(showNotification: false),
    extra: <String, dynamic>{'call_id': id, 'video': video ? '1' : '0'},
    android: const AndroidParams(
      isCustomNotification: true,
      isShowLogo: false,
      ringtonePath: 'system_ringtone_default',
      backgroundColor: '#2B4F8C',
      actionColor: '#4CAF50',
      textColor: '#ffffff',
      incomingCallNotificationChannelName: 'Incoming calls',
      isShowFullLockedScreen: true,
    ),
  );
  try {
    await FlutterCallkitIncoming.showCallkitIncoming(params);
    // ignore: avoid_print
    print('GKCALL ring shown for call $id');
  } catch (e) {
    // ignore: avoid_print
    print('GKCALL ring failed: $e');
  }
}

/// Runs even when the app is closed: a call push starts the ringing screen, a "call ended" push stops it.
@pragma('vm:entry-point')
Future<void> gkBackgroundMessage(RemoteMessage m) async {
  final kind = '${m.data['kind']}';
  // ignore: avoid_print
  print('GKCALL push in background, kind=$kind');
  if (kind == 'call') {
    await showIncomingCall(m.data);
  } else if (kind == 'call_end') {
    final id = '${m.data['call_id'] ?? ''}';
    if (id.isNotEmpty) await FlutterCallkitIncoming.endCall(callUuid(id));
  }
}
