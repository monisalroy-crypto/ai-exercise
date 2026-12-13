import 'dart:math' as math;

import 'form_rules.dart';

/// Moves the camera can recognise on its own, by the form-check rule they use. Kept short on purpose: these are
/// moves whose joint patterns are clearly different from each other, so a guess is usually right.
const recognizableMoves = <String, String>{
  'squat': 'Squat',
  'lunge': 'Lunge',
  'pushup': 'Push-up',
  'glute_bridge': 'Glute bridge',
  'curl': 'Arm curl',
  'shoulder_press': 'Shoulder press',
  'lateral_raise': 'Side arm raise',
  'jumping_jacks': 'Jumping jacks',
};

class _Frame {
  _Frame(this.knee, this.hip, this.elbow, this.arm, this.torso, this.wristAbove, this.feetApart, this.split);
  final double knee, hip, elbow, arm, torso;
  final bool? wristAbove;
  final double feetApart, split;
}

/// Watches a few seconds of movement and guesses which of [recognizableMoves] it is, from which joint angles change
/// and how the body is turned. Runs on the joint points only, on the phone.
class ExerciseRecognizer {
  ExerciseRecognizer({this.window = 60});

  /// Frames kept: about 4 seconds at 15 frames a second.
  final int window;
  final List<_Frame> _frames = [];
  final List<String?> _recent = [];
  int _sinceGuess = 0;

  /// The current guess, once the same answer has come up three checks in a row.
  String? guess;

  void reset() {
    _frames.clear();
    _recent.clear();
    _sinceGuess = 0;
    guess = null;
  }

  void add(Skeleton s) {
    final f = _features(s);
    if (f == null) return;
    _frames.add(f);
    if (_frames.length > window) _frames.removeAt(0);
    if (++_sinceGuess < 10 || _frames.length < 45) return;
    _sinceGuess = 0;
    _recent.add(classify());
    if (_recent.length > 3) _recent.removeAt(0);
    guess = _recent.length == 3 && _recent.every((g) => g != null && g == _recent.first) ? _recent.first : null;
  }

  /// A one-off guess from the frames held now, without waiting for it to settle.
  String? classify() {
    if (_frames.length < 20) return null;
    double spread(double Function(_Frame) f) {
      final v = _frames.map(f).where((x) => !x.isNaN).toList()..sort();
      if (v.length < 10) return 0;
      return v[((v.length - 1) * 0.9).round()] - v[((v.length - 1) * 0.1).round()];
    }

    double median(double Function(_Frame) f) {
      final v = _frames.map(f).where((x) => !x.isNaN).toList()..sort();
      return v.isEmpty ? double.nan : v[v.length ~/ 2];
    }

    final torso = median((f) => f.torso);
    final knee = spread((f) => f.knee), hip = spread((f) => f.hip), elbow = spread((f) => f.elbow);
    final arm = spread((f) => f.arm), feet = spread((f) => f.feetApart);

    if (torso > 55) {
      if (elbow > 35 && knee < 30) return 'pushup';
      if (hip > 25 && median((f) => f.knee) < 130) return 'glute_bridge';
      return null;
    }
    if (arm > 70 && feet > 0.25) return 'jumping_jacks';
    if (arm > 50 && median((f) => f.elbow) > 130 && knee < 25) return 'lateral_raise';
    if (knee > 45 && hip > 35) return median((f) => f.split) > 0.6 ? 'lunge' : 'squat';
    if (elbow > 50 && knee < 25) {
      final seen = _frames.where((f) => f.wristAbove != null).toList();
      final above = seen.isEmpty ? 0.0 : seen.where((f) => f.wristAbove!).length / seen.length;
      return above > 0.3 ? 'shoulder_press' : 'curl';
    }
    return null;
  }

  static _Frame? _features(Skeleton s) {
    bool ok(Joint j) => (s[j]?.likelihood ?? 0) >= 0.5;
    double minAngle(List<(Joint, Joint, Joint)> sides) {
      final v = [
        for (final (a, b, c) in sides)
          if (ok(a) && ok(b) && ok(c)) angleDeg(s[a]!, s[b]!, s[c]!),
      ];
      return v.isEmpty ? double.nan : v.reduce(math.min);
    }

    double avgAngle(List<(Joint, Joint, Joint)> sides) {
      final v = [
        for (final (a, b, c) in sides)
          if (ok(a) && ok(b) && ok(c)) angleDeg(s[a]!, s[b]!, s[c]!),
      ];
      return v.isEmpty ? double.nan : v.reduce((x, y) => x + y) / v.length;
    }

    final j = bestSide(s);
    if (!ok(j.shoulder) || !ok(j.hip)) return null;
    final torsoLen = math.sqrt(
      math.pow(s[j.shoulder]!.x - s[j.hip]!.x, 2) + math.pow(s[j.shoulder]!.y - s[j.hip]!.y, 2),
    );
    if (torsoLen < 1e-6) return null;

    final knee = minAngle([
      (Joint.leftHip, Joint.leftKnee, Joint.leftAnkle),
      (Joint.rightHip, Joint.rightKnee, Joint.rightAnkle),
    ]);
    final hip = minAngle([
      (Joint.leftShoulder, Joint.leftHip, Joint.leftKnee),
      (Joint.rightShoulder, Joint.rightHip, Joint.rightKnee),
    ]);
    final elbow = minAngle([
      (Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist),
      (Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist),
    ]);
    final armBody = avgAngle([
      (Joint.leftHip, Joint.leftShoulder, Joint.leftWrist),
      (Joint.rightHip, Joint.rightShoulder, Joint.rightWrist),
    ]);
    final wristAbove = ok(j.wrist) ? s[j.wrist]!.y < s[j.shoulder]!.y : null;
    final ankles = ok(Joint.leftAnkle) && ok(Joint.rightAnkle);
    final feetApart = ankles ? (s[Joint.leftAnkle]!.x - s[Joint.rightAnkle]!.x).abs() / torsoLen : double.nan;
    final shoulders = ok(Joint.leftShoulder) && ok(Joint.rightShoulder);
    final sideOn = !shoulders || (s[Joint.leftShoulder]!.x - s[Joint.rightShoulder]!.x).abs() / torsoLen < 0.45;
    return _Frame(
      knee,
      hip,
      elbow,
      armBody.isNaN ? double.nan : 180 - armBody,
      fromVerticalDeg(s[j.hip]!, s[j.shoulder]!),
      wristAbove,
      feetApart,
      // Side-on, lunges put one foot well in front of the other; squats keep them together. Facing the camera, feet
      // apart is just stance width, so it says nothing about a lunge.
      sideOn ? feetApart : 0,
    );
  }
}
