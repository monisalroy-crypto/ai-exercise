import 'dart:async';

import 'package:flutter/services.dart';

/// Live heart rate from the watch's own sensor (HeartRateChannel.kt). Asks for Android's heart-rate permission the
/// first time. Gives nothing on a watch without the sensor, or when the permission is refused.
abstract class HeartSource {
  Stream<int> readings();
}

class WatchHeart implements HeartSource {
  static const _ch = EventChannel('ai_exercise/heart');

  @override
  Stream<int> readings() =>
      _ch.receiveBroadcastStream().where((e) => e is num).map((e) => (e as num).round()).handleError((_) {});
}

/// For tests and watches without the sensor.
class NoHeart implements HeartSource {
  const NoHeart();
  @override
  Stream<int> readings() => const Stream.empty();
}

/// One short buzz for a counted rep, two longer ones for a form tip.
Future<void> buzzFor(String kind) async {
  if (kind == 'rep') {
    await HapticFeedback.lightImpact();
  } else if (kind == 'tip') {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await HapticFeedback.heavyImpact();
  }
}
