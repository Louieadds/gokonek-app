import 'package:geolocator/geolocator.dart';

import 'api.dart';

/// Where the phone is, only when a "near me" button is tapped. Null when the member says no.
Future<(double, double)?> whereAmI() async {
  if (GkApi.sample != null) return (14.1, 120.96);
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) return null;
    try {
      final x = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)));
      return (x.latitude, x.longitude);
    } catch (_) {
      final x = await Geolocator.getLastKnownPosition(); // indoors: the place the phone knew last
      return x == null ? null : (x.latitude, x.longitude);
    }
  } catch (_) {
    return null;
  }
}
