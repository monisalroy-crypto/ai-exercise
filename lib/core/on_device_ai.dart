import 'package:flutter/services.dart';

/// Gemini Nano through Android's ML Kit GenAI Prompt API. Runs fully on the phone, works only on phones that support
/// it (for example recent Pixels), and never sends anything online. Every call fails quietly.
enum AiStatus { available, downloadable, downloading, unavailable }

class OnDeviceAi {
  static const _channel = MethodChannel('ai_exercise/genai');

  static Future<AiStatus> status() async {
    try {
      final s = await _channel.invokeMethod<String>('status');
      return AiStatus.values.firstWhere((v) => v.name == s, orElse: () => AiStatus.unavailable);
    } catch (_) {
      return AiStatus.unavailable;
    }
  }

  /// Starts the one-off model download (done by Android, over Wi-Fi where it can). True when it finished.
  static Future<bool> download() async {
    try {
      return await _channel.invokeMethod<bool>('download') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> generate(String prompt) async {
    try {
      return await _channel.invokeMethod<String>('generate', {'prompt': prompt});
    } catch (_) {
      return null;
    }
  }
}
