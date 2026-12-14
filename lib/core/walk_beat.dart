import 'package:flutter/services.dart';

/// Steps a minute the walking beat can be set to. About 100 steps a minute is the usual sign of
/// moderate (brisk) walking for adults (Tudor-Locke and others, 2018, PMC6029645); 110 and 120 are brisker.
const walkBeatChoices = [100, 110, 120];

/// Milliseconds between clicks for a pace in steps a minute.
int beatIntervalMs(int stepsPerMinute) => (60000 / stepsPerMinute).round();

/// Plays a steady click on the phone so the person can match their steps to it.
class WalkBeat {
  static const _channel = MethodChannel('ai_exercise/beat');

  int? _playing;
  int? get playing => _playing;

  Future<bool> start(int stepsPerMinute) async {
    try {
      final ok = await _channel.invokeMethod<bool>('start', {'intervalMs': beatIntervalMs(stepsPerMinute)}) ?? false;
      _playing = ok ? stepsPerMinute : null;
      return ok;
    } catch (_) {
      _playing = null;
      return false;
    }
  }

  Future<void> stop() async {
    _playing = null;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {}
  }
}
