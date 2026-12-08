import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import 'widgets.dart';

/// Current GPS position for a live photo, asking for permission when needed.
/// Null (after showing why) when location is off or not allowed.
Future<Position?> livePhotoPosition(BuildContext context) async {
  String? problem;
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      problem = 'Turn on location so the photo shows where it was taken.';
    } else {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        problem = 'Allow location for UrbanBnB to send a live photo. It shows where the photo was taken.';
      } else {
        return await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      }
    }
  } catch (_) {
    problem = 'Could not get your location. Try again outdoors or with location turned on.';
  }
  if (context.mounted) showSnack(context, problem ?? 'Location is not available.', error: true);
  return null;
}
