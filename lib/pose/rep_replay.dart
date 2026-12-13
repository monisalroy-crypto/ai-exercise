import 'form_rules.dart';

/// One rep as skeleton points only (never video), kept in memory for "watch that rep again".
class RepClip {
  const RepClip({required this.number, required this.frames, required this.cues});
  final int number;

  /// (milliseconds from the start of the rep, skeleton).
  final List<(int, Skeleton)> frames;

  /// Form cues heard during this rep, most frequent first.
  final List<String> cues;

  bool get flagged => cues.isNotEmpty;
  int get millis => frames.isEmpty ? 0 : frames.last.$1;
}

/// Records skeleton frames rep by rep while the camera form check runs.
class RepRecorder {
  RepRecorder({this.keep = 12, this.maxFrames = 120});
  final int keep;
  final int maxFrames;

  final clips = <RepClip>[];
  final _frames = <(int, Skeleton)>[];
  final _cueCounts = <String, int>{};
  DateTime? _start;

  void add(Skeleton s, DateTime t, {String? cue}) {
    if (s.isEmpty) return;
    _start ??= t;
    if (_frames.length < maxFrames) _frames.add((t.difference(_start!).inMilliseconds, Map.of(s)));
    if (cue != null) _cueCounts[cue] = (_cueCounts[cue] ?? 0) + 1;
  }

  /// Call when the form check counts a rep.
  void repDone(int number) {
    if (_frames.length >= 3) {
      final cues = _cueCounts.keys.toList()..sort((a, b) => _cueCounts[b]!.compareTo(_cueCounts[a]!));
      clips.add(RepClip(number: number, frames: List.of(_frames), cues: cues));
      if (clips.length > keep) clips.removeAt(0);
    }
    _frames.clear();
    _cueCounts.clear();
    _start = null;
  }

  /// The rep most worth watching again: the one with the most form cues, or null when none had any.
  RepClip? get worst {
    RepClip? best;
    for (final c in clips) {
      if (c.flagged && (best == null || c.cues.length > best.cues.length)) best = c;
    }
    return best;
  }
}

/// The frame to show [millis] into a clip.
Skeleton frameAt(RepClip c, int millis) {
  if (c.frames.isEmpty) return const {};
  for (final (t, s) in c.frames) {
    if (t >= millis) return s;
  }
  return c.frames.last.$2;
}
