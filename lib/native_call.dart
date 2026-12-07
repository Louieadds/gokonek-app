import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'config.dart';

/// A voice or video call handled by the app itself (not by the web page), so it keeps going while the
/// member browses any page of gokonek.com. The web page hands over the room details when a call connects.
class NativeCall extends ChangeNotifier {
  RtcEngine? _engine;
  bool active = false;
  bool video = false;
  bool minimized = false;
  bool muted = false;
  bool speaker = true;
  bool cameraOff = false;
  int? remoteUid;
  bool remoteVideo = false;
  String name = '';
  String room = '';
  int callId = 0;
  int seconds = 0;
  String? notice;
  DateTime? _since;
  Timer? _tick;
  bool _ending = false;

  /// Called once when the call is over: (callId, seconds talked).
  void Function(int callId, int secs)? onEnded;

  RtcEngine? get engine => _engine;

  String get clock {
    final m = seconds ~/ 60, s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> start({
    required String appId,
    required String token,
    required String room,
    required int uid,
    required bool video,
    required int callId,
    required String name,
  }) async {
    if (active) return;
    active = true;
    _ending = false;
    this.video = video;
    this.room = room;
    this.callId = callId;
    this.name = name;
    minimized = false;
    muted = false;
    cameraOff = false;
    speaker = true;
    remoteUid = null;
    remoteVideo = false;
    seconds = 0;
    _since = null;
    notice = 'Connecting…';
    notifyListeners();
    try {
      final mic = await Permission.microphone.request();
      final cam = video ? await Permission.camera.request() : PermissionStatus.granted;
      if (!mic.isGranted) {
        notice = 'Allow the microphone for GoKonek in your phone settings, then call again.';
        notifyListeners();
      }
      final e = createAgoraRtcEngine();
      _engine = e;
      await e.initialize(RtcEngineContext(appId: appId, channelProfile: ChannelProfileType.channelProfileCommunication));
      e.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (c, _) {
          e.setEnableSpeakerphone(speaker);
          // The ringing screen can leave the sound on the earpiece: set the loudspeaker again once it has let go.
          for (final ms in const [1200, 3000]) {
            Future.delayed(Duration(milliseconds: ms), () { if (active) _engine?.setEnableSpeakerphone(speaker); });
          }
        },
        onUserJoined: (c, uid, _) {
          e.setEnableSpeakerphone(speaker);
          e.adjustPlaybackSignalVolume(100);
          remoteUid = uid;
          _since ??= DateTime.now();
          notice = null;
          _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
            seconds = DateTime.now().difference(_since!).inSeconds;
            notifyListeners();
          });
          notifyListeners();
        },
        onUserOffline: (c, uid, reason) => end(),
        onRemoteVideoStateChanged: (c, uid, state, reason, _) {
          remoteVideo = state == RemoteVideoState.remoteVideoStateDecoding || state == RemoteVideoState.remoteVideoStateStarting;
          notifyListeners();
        },
        onConnectionLost: (c) {
          notice = 'Connection lost. Trying to reconnect…';
          notifyListeners();
        },
        onRejoinChannelSuccess: (c, _) {
          notice = null;
          notifyListeners();
        },
        onError: (code, msg) {
          if (code == ErrorCodeType.errInvalidToken || code == ErrorCodeType.errTokenExpired) {
            notice = 'The call could not connect. Tap End and try again.';
            notifyListeners();
          }
        },
      ));
      final useCam = video && cam.isGranted;
      if (video) {
        await e.enableVideo();
        await e.setVideoEncoderConfiguration(const VideoEncoderConfiguration(
          dimensions: VideoDimensions(width: 480, height: 640),
          frameRate: 15,
          degradationPreference: DegradationPreference.maintainFramerate,
        ));
        if (useCam) await e.startPreview();
        if (!useCam) {
          cameraOff = true;
          notice = 'Camera is not available, voice only.';
        }
      }
      // The website joins with the member id as a text account, so the app must too,
      // otherwise the two sides do not see each other.
      await e.setDefaultAudioRouteToSpeakerphone(true);
      await e.joinChannelWithUserAccount(
        token: token,
        channelId: room,
        userAccount: '$uid',
        options: ChannelMediaOptions(
          channelProfile: ChannelProfileType.channelProfileCommunication,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          publishMicrophoneTrack: mic.isGranted,
          publishCameraTrack: useCam,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      );
      if (notice == 'Connecting…') notice = 'Waiting for the other person…';
      notifyListeners();
    } catch (err) {
      notice = 'The call could not start. Tap End and try again.';
      notifyListeners();
    }
  }

  Future<void> toggleMute() async {
    muted = !muted;
    await _engine?.muteLocalAudioStream(muted);
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    speaker = !speaker;
    await _engine?.setEnableSpeakerphone(speaker);
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    if (!video) return;
    cameraOff = !cameraOff;
    await _engine?.muteLocalVideoStream(cameraOff);
    notifyListeners();
  }

  Future<void> flipCamera() async {
    await _engine?.switchCamera();
  }

  void setMinimized(bool v) {
    minimized = v;
    notifyListeners();
  }

  Future<void> end() async {
    if (!active || _ending) return;
    _ending = true;
    final id = callId, secs = _since == null ? 0 : DateTime.now().difference(_since!).inSeconds;
    _tick?.cancel();
    _tick = null;
    final e = _engine;
    _engine = null;
    active = false;
    remoteUid = null;
    notifyListeners();
    try {
      await e?.leaveChannel();
      await e?.release();
    } catch (_) {}
    onEnded?.call(id, secs);
  }
}

/// Draws the call over the app: full screen, or a small floating window while the member uses the site.
class NativeCallOverlay extends StatefulWidget {
  final NativeCall call;
  const NativeCallOverlay({super.key, required this.call});

  @override
  State<NativeCallOverlay> createState() => _NativeCallOverlayState();
}

class _NativeCallOverlayState extends State<NativeCallOverlay> {
  Offset? _pos;

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    return AnimatedBuilder(
      animation: call,
      builder: (context, _) {
        if (!call.active) return const SizedBox.shrink();
        return call.minimized ? _bubble(context, call) : _full(context, call);
      },
    );
  }

  Widget _remote(NativeCall call) {
    final e = call.engine;
    if (e != null && call.video && call.remoteUid != null && call.remoteVideo) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: e,
          canvas: VideoCanvas(uid: call.remoteUid, renderMode: RenderModeType.renderModeHidden),
          connection: RtcConnection(channelId: call.room),
        ),
      );
    }
    return Container(
      color: const Color(0xFF15171B),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(
          radius: call.minimized ? 22 : 46,
          backgroundColor: AppConfig.brand,
          child: Icon(call.video ? Icons.videocam : Icons.call, color: Colors.white, size: call.minimized ? 22 : 44),
        ),
        if (!call.minimized) ...[
          const SizedBox(height: 16),
          Text(call.name.isEmpty ? 'GoKonek call' : call.name,
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(call.remoteUid == null ? (call.notice ?? '') : (call.video ? 'Video is off' : 'Voice call'),
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        ],
      ]),
    );
  }

  Widget _full(BuildContext context, NativeCall call) {
    final pad = MediaQuery.of(context).padding;
    final e = call.engine;
    return Positioned.fill(
      child: Material(
        color: Colors.black,
        child: Stack(children: [
          Positioned.fill(child: _remote(call)),
          if (call.video && e != null && !call.cameraOff)
            Positioned(
              right: 14,
              top: pad.top + 64,
              width: 104,
              height: 150,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AgoraVideoView(controller: VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0))),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            top: pad.top + 10,
            child: Row(children: [
              _pill(IconButton(
                tooltip: 'Minimise',
                icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                onPressed: () => call.setMinimized(true),
              )),
              const Spacer(),
              _pill(Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(call.remoteUid == null ? '…' : call.clock,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              )),
              const Spacer(),
              const SizedBox(width: 48),
            ]),
          ),
          if (call.notice != null && call.remoteUid != null)
            Positioned(
              left: 20,
              right: 20,
              top: pad.top + 70,
              child: _pill(Padding(
                padding: const EdgeInsets.all(10),
                child: Text(call.notice!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13)),
              )),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: pad.bottom + 28,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _round(call.muted ? Icons.mic_off : Icons.mic, call.muted ? 'Unmute' : 'Mute', call.toggleMute, on: call.muted),
              _round(call.speaker ? Icons.volume_up : Icons.hearing, 'Speaker', call.toggleSpeaker, on: !call.speaker),
              if (call.video) _round(call.cameraOff ? Icons.videocam_off : Icons.videocam, 'Camera', call.toggleCamera, on: call.cameraOff),
              if (call.video) _round(Icons.cameraswitch, 'Flip', call.flipCamera),
              _round(Icons.call_end, 'End', call.end, color: const Color(0xFFE02424), big: true),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bubble(BuildContext context, NativeCall call) {
    final size = MediaQuery.of(context).size;
    final w = call.video ? 118.0 : 150.0, h = call.video ? 168.0 : 56.0;
    final p = _pos ?? Offset(size.width - w - 10, size.height - h - 150);
    return Positioned(
      left: p.dx.clamp(4.0, size.width - w - 4),
      top: p.dy.clamp(40.0, size.height - h - 90),
      width: w,
      height: h,
      child: GestureDetector(
        onTap: () => call.setMinimized(false),
        onPanUpdate: (d) => setState(() => _pos = Offset(p.dx + d.delta.dx, p.dy + d.delta.dy)),
        child: Material(
          elevation: 10,
          color: const Color(0xFF15171B),
          borderRadius: BorderRadius.circular(call.video ? 14 : 28),
          clipBehavior: Clip.antiAlias,
          child: call.video
              ? Stack(children: [
                  Positioned.fill(child: IgnorePointer(child: _remote(call))),
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: _pill(Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      child: Text(call.clock, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    )),
                  ),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const CircleAvatar(radius: 13, backgroundColor: Color(0xFFE02424), child: Icon(Icons.call_end, size: 15, color: Colors.white)),
                      onPressed: call.end,
                    ),
                  ),
                ])
              : Row(children: [
                  const SizedBox(width: 14),
                  const Icon(Icons.call, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(call.clock, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  IconButton(
                    icon: const CircleAvatar(radius: 15, backgroundColor: Color(0xFFE02424), child: Icon(Icons.call_end, size: 16, color: Colors.white)),
                    onPressed: call.end,
                  ),
                ]),
        ),
      ),
    );
  }

  Widget _pill(Widget child) =>
      DecoratedBox(decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(24)), child: child);

  Widget _round(IconData icon, String label, VoidCallback onTap, {bool on = false, Color? color, bool big = false}) {
    final bg = color ?? (on ? Colors.white : Colors.white24);
    final fg = color != null ? Colors.white : (on ? Colors.black : Colors.white);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      InkResponse(
        onTap: onTap,
        radius: 40,
        child: CircleAvatar(radius: big ? 32 : 26, backgroundColor: bg, child: Icon(icon, color: fg, size: big ? 30 : 24)),
      ),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]);
  }
}
