/// Hands-free commands during a workout.
enum VoiceCommand { done, skip, skipRest, pause, resume, repeat }

const voiceHelp = 'Say "done", "skip", "pause", "resume", "repeat" or "skip rest".';

/// Turns what was heard into a command. Only short phrases count, so the
/// app's own read-aloud steps or background talk don't trigger anything.
VoiceCommand? commandFrom(String heard) {
  final words = heard.toLowerCase().replaceAll(RegExp(r"[^a-z' ]"), ' ').split(RegExp(r'\s+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty || words.length > 3) return null;
  final t = words.join(' ');
  bool has(List<String> xs) => xs.any((x) => t == x || t.startsWith('$x ') || t.endsWith(' $x') || t.contains(' $x '));
  if (has(['skip rest', 'end rest', 'no rest'])) return VoiceCommand.skipRest;
  if (has(['skip'])) return VoiceCommand.skip;
  if (has(['pause', 'wait', 'hold on', 'stop'])) return VoiceCommand.pause;
  if (has(['resume', 'continue', 'carry on', 'go on', "let's go", 'start'])) return VoiceCommand.resume;
  if (has(['repeat', 'again', 'say again', 'what'])) return VoiceCommand.repeat;
  if (has(['done', 'next', 'finished', 'set done'])) return VoiceCommand.done;
  return null;
}
