import 'package:flutter/material.dart';

enum RtcMode { talk, host, watch }

/// A live sound and video connection. The app fills [make] with the real one (rtc_agora.dart); the tests and the mobile
/// view keep the quiet one below.
abstract class Rtc extends ChangeNotifier {
  static Rtc Function() make = QuietRtc.new;
  /// Asks for the microphone (and camera). False: the microphone may not be used.
  static Future<bool> Function(bool video) allow = (_) async => true;
  /// Keeps Android from pausing the app while something is on.
  static void Function(bool on, bool video) hold = (_, __) {};
  /// A normal GoKonek call is going on.
  static bool Function() inCall = () => false;
  /// The one connection there is now.
  static Rtc? now;

  bool joined = false, muted = false, cameraOff = false, speaker = true, closed = false;
  String? problem;
  final people = <int>{}, video = <int>{}, talking = <int>{};
  void Function(int uid)? onLeft;
  VoidCallback? onTimeUp;

  Future<void> open(String app, RtcMode mode, {bool camera = false});
  Future<void> join(String token, String room, int uid);
  /// The picture of someone; 0 is my own camera.
  Widget view(int uid);
  Future<void> mute(bool off);
  Future<void> hideCamera(bool off);
  Future<void> loud(bool on);
  Future<void> flip();
  /// One frame of my own camera as a data address, or 'data:,' when there is none.
  Future<String> still();
  Future<void> shut();

  Future<void> close() async {
    if (closed) return;
    closed = true;
    if (now == this) now = null;
    hold(false, false);
    try { await shut(); } catch (_) {}
    notifyListeners();
  }
}

/// No sound, no camera: people are there at once and show as plain colours.
class QuietRtc extends Rtc {
  static List<int> guests = const [2, 5, 6];
  RtcMode? _mode;
  bool _cam = false;
  @override
  Future<void> open(String app, RtcMode mode, {bool camera = false}) async { Rtc.now = this; _mode = mode; _cam = camera; }
  @override
  Future<void> join(String token, String room, int uid) async {
    joined = true;
    if (_mode == RtcMode.watch) { people.add(1); video.add(1); }
    if (_mode == RtcMode.talk) { people.addAll(guests); if (_cam) video.addAll(guests.skip(1)); if (guests.isNotEmpty) talking.add(guests.first); }
    notifyListeners();
  }
  @override
  Widget view(int uid) => DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [HSLColor.fromAHSL(1, (uid * 67 + 215) % 360, .45, .42).toColor(), HSLColor.fromAHSL(1, (uid * 67 + 250) % 360, .5, .22).toColor()])),
        child: const Center(child: Icon(Icons.videocam_outlined, size: 44, color: Colors.white38)),
      );
  @override
  Future<void> mute(bool off) async { muted = off; notifyListeners(); }
  @override
  Future<void> hideCamera(bool off) async { cameraOff = off; notifyListeners(); }
  @override
  Future<void> loud(bool on) async { speaker = on; notifyListeners(); }
  @override
  Future<void> flip() async {}
  @override
  Future<String> still() async => 'data:,';
  @override
  Future<void> shut() async {}
}
