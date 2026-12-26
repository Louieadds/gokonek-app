import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'native/rtc.dart';

/// Live, group rooms and GoMatch calls with GoKonek's own Agora account. The website hands out every pass (token).
class AgoraRtc extends Rtc {
  static Future<void> _last = Future.value(); // the engine is one of a kind: the old one goes before a new one comes
  static Future<bool> ask(bool video) async {
    final mic = await Permission.microphone.request();
    if (video) await Permission.camera.request();
    return mic.isGranted;
  }

  RtcEngine? _e;
  RtcMode _mode = RtcMode.talk;
  bool _camera = false, _mic = false;
  String _room = '';
  Completer<String>? _shot;

  @override
  Future<void> open(String app, RtcMode mode, {bool camera = false}) async {
    _mode = mode;
    final old = Rtc.now;
    if (old != null && old != this) await old.close();
    Rtc.now = this;
    await _last;
    if (closed) return;
    _mic = mode != RtcMode.watch && await Permission.microphone.isGranted;
    _camera = camera && mode != RtcMode.watch && await Permission.camera.isGranted;
    if (camera && !_camera) cameraOff = true;
    final e = _e = createAgoraRtcEngine();
    await e.initialize(RtcEngineContext(appId: app, channelProfile: mode == RtcMode.talk ? ChannelProfileType.channelProfileCommunication : ChannelProfileType.channelProfileLiveBroadcasting));
    void tell() { if (!closed) notifyListeners(); }
    e.registerEventHandler(RtcEngineEventHandler(
      onJoinChannelSuccess: (_, __) { joined = true; problem = null; e.setEnableSpeakerphone(speaker); tell(); },
      onUserJoined: (_, uid, __) { people.add(uid); tell(); },
      onUserOffline: (_, uid, __) { people.remove(uid); video.remove(uid); talking.remove(uid); tell(); onLeft?.call(uid); },
      onRemoteVideoStateChanged: (_, uid, state, __, ___) {
        final on = state == RemoteVideoState.remoteVideoStateDecoding || state == RemoteVideoState.remoteVideoStateStarting || state == RemoteVideoState.remoteVideoStateFrozen;
        if (on ? video.add(uid) : video.remove(uid)) tell();
      },
      onAudioVolumeIndication: (_, l, __, ___) {
        final t = {for (final s in l) if ((s.volume ?? 0) > 25) s.uid ?? 0};
        if (t.length == talking.length && t.containsAll(talking)) return;
        talking..clear()..addAll(t);
        tell();
      },
      onConnectionLost: (_) { problem = 'Connection lost. Trying again…'; tell(); },
      onRejoinChannelSuccess: (_, __) { problem = null; tell(); },
      onRequestToken: (_) => onTimeUp?.call(),
      onSnapshotTaken: (_, uid, path, w, h, err) { if (!(_shot?.isCompleted ?? true)) _shot!.complete(err == 0 ? path : ''); },
      onError: (code, _) {
        if (code == ErrorCodeType.errInvalidToken || code == ErrorCodeType.errTokenExpired) { problem = 'Could not connect. Please try again.'; tell(); }
      },
    ));
    if (mode == RtcMode.watch || camera) await e.enableVideo();
    if (_camera) {
      await e.setVideoEncoderConfiguration(VideoEncoderConfiguration(
        dimensions: mode == RtcMode.host ? const VideoDimensions(width: 720, height: 1280) : const VideoDimensions(width: 480, height: 640),
        frameRate: mode == RtcMode.host ? 24 : 15,
        degradationPreference: DegradationPreference.maintainFramerate,
      ));
      await e.startPreview();
    }
    await e.setDefaultAudioRouteToSpeakerphone(true);
    if (mode == RtcMode.talk) await e.enableAudioVolumeIndication(interval: 700, smooth: 3, reportVad: false);
    if (mode != RtcMode.watch) Rtc.hold(true, _camera);
    tell();
  }

  @override
  Future<void> join(String token, String room, int uid) async {
    _room = room;
    await _e?.joinChannel(
      token: token,
      channelId: room,
      uid: uid,
      options: ChannelMediaOptions(
        channelProfile: _mode == RtcMode.talk ? ChannelProfileType.channelProfileCommunication : ChannelProfileType.channelProfileLiveBroadcasting,
        clientRoleType: _mode == RtcMode.watch ? ClientRoleType.clientRoleAudience : ClientRoleType.clientRoleBroadcaster,
        audienceLatencyLevel: AudienceLatencyLevelType.audienceLatencyLevelLowLatency,
        publishMicrophoneTrack: _mic,
        publishCameraTrack: _camera,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );
  }

  @override
  Widget view(int uid) {
    final e = _e;
    if (e == null) return const ColoredBox(color: Color(0xFF15171B));
    return AgoraVideoView(
      key: ValueKey('$uid$_room'),
      controller: uid == 0
          ? VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0))
          : VideoViewController.remote(rtcEngine: e, canvas: VideoCanvas(uid: uid, renderMode: RenderModeType.renderModeHidden), connection: RtcConnection(channelId: _room)),
    );
  }

  @override
  Future<void> mute(bool off) async { muted = off; await _e?.muteLocalAudioStream(off); notifyListeners(); }
  @override
  Future<void> hideCamera(bool off) async {
    if (!_camera) return;
    cameraOff = off;
    await _e?.muteLocalVideoStream(off);
    await _e?.enableLocalVideo(!off);
    notifyListeners();
  }
  @override
  Future<void> loud(bool on) async { speaker = on; await _e?.setEnableSpeakerphone(on); notifyListeners(); }
  @override
  Future<void> flip() async => _e?.switchCamera();

  @override
  Future<String> still() async {
    if (_e == null || !_camera || cameraOff) return 'data:,';
    final path = '${Directory.systemTemp.path}/gk_live_${DateTime.now().millisecondsSinceEpoch}.jpg', f = File(path);
    try {
      _shot = Completer<String>();
      await _e!.takeSnapshot(uid: 0, filePath: path);
      final p = await _shot!.future.timeout(const Duration(seconds: 5));
      if (p.isEmpty) return 'data:,';
      return 'data:image/jpeg;base64,${base64Encode(await File(p).readAsBytes())}';
    } catch (_) {
      return 'data:,';
    } finally {
      try { if (await f.exists()) await f.delete(); } catch (_) {}
    }
  }

  @override
  Future<void> shut() {
    final e = _e;
    _e = null;
    return _last = () async {
      try { await e?.leaveChannel(); await e?.release(); } catch (_) {}
    }();
  }
}
