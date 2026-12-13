import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../domain/cardio.dart';

/// Distance tracking with the phone's GPS, only while a walk, run or ride is going. Points are added up on the
/// phone and thrown away; only the total distance is kept. A notification shows while tracking, so it keeps
/// counting with the screen off.
class LocationTracker {
  LocationTracker({double maxSpeedMs = 12}) : tracker = DistanceTracker(maxSpeedMs: maxSpeedMs);

  final DistanceTracker tracker;
  StreamSubscription<Position>? _sub;
  bool paused = false;

  bool get running => _sub != null;

  /// Asks for location permission if needed. Returns a problem in plain words, or null when tracking started.
  Future<String?> start(void Function() onUpdate) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return 'Location is off on this phone. Turn it on to count distance.';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return 'No location permission, so distance isn\'t counted. The timer still works.';
      }
      _sub =
          Geolocator.getPositionStream(
            locationSettings: AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 5,
              intervalDuration: const Duration(seconds: 2),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'Counting your distance',
                notificationText: 'Location stays on your phone. Ends when you finish.',
                notificationChannelName: 'Walk, run and ride tracking',
                enableWakeLock: true,
                setOngoing: true,
              ),
            ),
          ).listen((p) {
            if (paused) return;
            tracker.add(p.latitude, p.longitude, accuracyM: p.accuracy, at: p.timestamp);
            onUpdate();
          }, onError: (_) {});
      return null;
    } catch (_) {
      return 'Couldn\'t start location on this phone. The timer still works.';
    }
  }

  void pause() {
    paused = true;
    tracker.breakLine();
  }

  void resume() => paused = false;

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
