import 'package:speech_to_text/speech_to_text.dart';

import '../domain/voice_commands.dart';

/// Keeps listening for short workout commands while turned on. Recognition
/// runs on the phone only (onDevice), so no audio leaves it.
class VoiceListener {
  VoiceListener(this.onCommand, {this.onProblem});
  final void Function(VoiceCommand) onCommand;
  final void Function(String message)? onProblem;
  final _stt = SpeechToText();
  bool _on = false;
  bool _ready = false;

  bool get isOn => _on;

  Future<bool> start() async {
    _on = true;
    try {
      _ready = await _stt.initialize(onStatus: _status, onError: (e) => _error(e.errorMsg));
    } catch (_) {
      _ready = false;
    }
    if (!_ready) {
      _on = false;
      onProblem?.call('Voice commands need microphone permission and Google speech services.');
      return false;
    }
    await _listen();
    return true;
  }

  Future<void> stop() async {
    _on = false;
    try {
      await _stt.stop();
    } catch (_) {}
  }

  Future<void> _listen() async {
    if (!_on || _stt.isListening) return;
    try {
      await _stt.listen(
        onResult: (r) {
          if (!r.finalResult) return;
          final c = commandFrom(r.recognizedWords);
          if (c != null) onCommand(c);
        },
        listenOptions: SpeechListenOptions(
          onDevice: true,
          partialResults: false,
          cancelOnError: false,
          listenMode: ListenMode.confirmation,
          pauseFor: const Duration(seconds: 3),
          listenFor: const Duration(seconds: 30),
        ),
      );
    } catch (_) {}
  }

  void _status(String s) {
    // The recogniser stops after each phrase or a silence: start it again.
    if (_on && (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus)) {
      Future<void>.delayed(const Duration(milliseconds: 300), _listen);
    }
  }

  void _error(String msg) {
    if (msg.contains('language_unavailable') || msg.contains('language_not_supported')) {
      _on = false;
      onProblem?.call(
        'Offline speech isn\'t set up on this phone. In Android Settings, search "offline speech" and download English.',
      );
    } else if (msg.contains('permission')) {
      _on = false;
      onProblem?.call('Allow microphone access for AI Exercise to use voice commands.');
    }
    // Timeouts and "no match" are normal: the status listener restarts listening.
  }
}
