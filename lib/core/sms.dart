import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Text messages for the opt-in "exercising alone" check. Android only; every call fails quietly.
class Sms {
  static const _ch = MethodChannel('ai_exercise/sms');

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasPermission() async {
    if (!_android) return false;
    try {
      return await _ch.invokeMethod<bool>('has') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!_android) return false;
    try {
      return await _ch.invokeMethod<bool>('request') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Sends [text] to [number]. Returns false if it could not be handed to the phone's messaging service.
  static Future<bool> send(String number, String text) async {
    if (!_android) return false;
    try {
      return await _ch.invokeMethod<bool>('send', {'number': number, 'text': text}) ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Runs a plugin call that may fail (no speech engine, tests) without letting the error escape.
void quietly(Future<dynamic> f) => f.then((_) {}, onError: (_) {});
