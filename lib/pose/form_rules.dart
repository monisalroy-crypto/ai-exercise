import 'dart:math' as math;

/// Body points we use. Mirrors ML Kit's landmark names so the camera layer can
/// map straight across, but keeps this file free of plugin types for testing.
enum Joint {
  nose,
  leftEar,
  rightEar,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
}

class Point {
  const Point(this.x, this.y, [this.likelihood = 1]);
  final double x;
  final double y;
  final double likelihood;
}

typedef Skeleton = Map<Joint, Point>;

/// Angle at [b] formed by a-b-c, in degrees (0..180).
double angleDeg(Point a, Point b, Point c) {
  final ab = math.atan2(a.y - b.y, a.x - b.x);
  final cb = math.atan2(c.y - b.y, c.x - b.x);
  var deg = ((ab - cb) * 180 / math.pi).abs();
  if (deg > 180) deg = 360 - deg;
  return deg;
}

/// Angle of the line a->b from vertical, in degrees (0 = upright).
double fromVerticalDeg(Point a, Point b) {
  final dx = (b.x - a.x).abs();
  final dy = (b.y - a.y).abs();
  return math.atan2(dx, dy) * 180 / math.pi;
}

enum Side { left, right }

class SideJoints {
  const SideJoints(this.shoulder, this.elbow, this.wrist, this.hip, this.knee, this.ankle);
  final Joint shoulder, elbow, wrist, hip, knee, ankle;
}

const _left = SideJoints(
  Joint.leftShoulder,
  Joint.leftElbow,
  Joint.leftWrist,
  Joint.leftHip,
  Joint.leftKnee,
  Joint.leftAnkle,
);
const _right = SideJoints(
  Joint.rightShoulder,
  Joint.rightElbow,
  Joint.rightWrist,
  Joint.rightHip,
  Joint.rightKnee,
  Joint.rightAnkle,
);

/// Picks the side of the body the camera sees best.
SideJoints bestSide(Skeleton s) {
  double score(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle, j.elbow, j.wrist]
      .map((x) => s[x]?.likelihood ?? 0)
      .fold(0.0, (a, b) => a + b);
  return score(_left) >= score(_right) ? _left : _right;
}

class FormFeedback {
  const FormFeedback({
    required this.reps,
    required this.cue,
    required this.score,
    this.holdSeconds = 0,
    this.inFrame = true,
    this.repJustCompleted = false,
  });

  final int reps;

  /// Short spoken/visible cue, or null when form looks fine.
  final String? cue;

  /// Running form score 0..100, or null until a rep (or hold) has been checked.
  final int? score;
  final double holdSeconds;
  final bool inFrame;
  final bool repJustCompleted;
}

/// Shared rep-counting logic: a measured angle goes from "up" past [downBelow]
/// and back past [upAbove]. Hysteresis stops jitter from counting double.
abstract class FormRule {
  FormRule();

  String get id;
  String get setupHint;
  List<Joint> requiredJoints(SideJoints j);

  int reps = 0;
  int _goodReps = 0;
  bool _down = false;
  String? _repFault;
  double _smoothed = double.nan;

  /// The angle used to count reps.
  double measure(Skeleton s, SideJoints j);
  double get downBelow;
  double get upAbove;

  /// Returns a fault cue for this frame, or null.
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle});

  /// Cue when the person turned back up without reaching the bottom.
  String? get shallowCue => null;
  double get shallowThreshold => double.infinity;
  double _minThisRep = double.infinity;

  int? get score => reps == 0 ? null : (_goodReps * 100 / reps).round();

  FormFeedback update(Skeleton s, {double dtSeconds = 1 / 15}) {
    final j = bestSide(s);
    final missing = requiredJoints(j).any((x) => (s[x]?.likelihood ?? 0) < 0.5);
    if (missing) {
      return FormFeedback(
        reps: reps,
        cue: 'Step back so your whole body is in view',
        score: score,
        inFrame: false,
      );
    }

    final raw = measure(s, j);
    _smoothed = _smoothed.isNaN ? raw : _smoothed * 0.6 + raw * 0.4;
    final a = _smoothed;

    var completed = false;
    if (!_down) {
      if (a < downBelow) {
        _down = true;
        _repFault = null;
        _minThisRep = double.infinity;
      } else {
        _minThisRep = math.min(_minThisRep, a);
      }
    } else if (a > upAbove) {
      _down = false;
      reps++;
      completed = true;
      if (_repFault == null) _goodReps++;
      _minThisRep = double.infinity;
    }

    String? cue = check(s, j, atBottom: _down, angle: a);
    if (cue != null && _down) _repFault ??= cue;

    // Partial rep: went part of the way down, came back up without depth.
    if (!_down && a > upAbove && _minThisRep < shallowThreshold) {
      cue ??= shallowCue;
      _minThisRep = double.infinity;
    }

    return FormFeedback(
      reps: reps,
      cue: cue,
      score: score,
      repJustCompleted: completed,
    );
  }
}

class SquatRule extends FormRule {
  @override
  String get id => 'squat';
  @override
  String get setupHint => 'Stand side-on to the camera, 2 to 3 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!);
  @override
  double get downBelow => 100;
  @override
  double get upAbove => 160;
  @override
  double get shallowThreshold => 140;
  @override
  String? get shallowCue => 'Go a little lower';

  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (atBottom && fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 50) return 'Keep your chest up';
    return null;
  }
}

class SitToStandRule extends FormRule {
  @override
  String get id => 'sit_to_stand';
  @override
  String get setupHint => 'Put the chair side-on to the camera.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!);
  @override
  double get downBelow => 115;
  @override
  double get upAbove => 160;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      null;
}

class LungeRule extends FormRule {
  @override
  String get id => 'lunge';
  @override
  String get setupHint => 'Stand side-on to the camera.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) {
    // Use whichever knee is bent more: that's the working leg.
    final l = _kneeAngle(s, _left);
    final r = _kneeAngle(s, _right);
    return math.min(l ?? 180, r ?? 180);
  }

  double? _kneeAngle(Skeleton s, SideJoints j) {
    final h = s[j.hip], k = s[j.knee], a = s[j.ankle];
    if (h == null || k == null || a == null) return null;
    if (h.likelihood < 0.5 || k.likelihood < 0.5 || a.likelihood < 0.5) return null;
    return angleDeg(h, k, a);
  }

  @override
  double get downBelow => 105;
  @override
  double get upAbove => 155;
  @override
  double get shallowThreshold => 140;
  @override
  String? get shallowCue => 'Drop your back knee lower';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (atBottom && fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 25) return 'Keep your body upright';
    return null;
  }
}

/// Straightness of shoulder-hip-ankle; also says whether hips sag or pike.
String? bodyLineFault(Skeleton s, SideJoints j) {
  final sh = s[j.shoulder]!, hip = s[j.hip]!, an = s[j.ankle]!;
  final line = angleDeg(sh, hip, an);
  if (line >= 160) return null;
  // Where would the hip be on a straight line from shoulder to ankle?
  final t = (hip.x - sh.x) / ((an.x - sh.x) == 0 ? 1e-6 : (an.x - sh.x));
  final expectedY = sh.y + t * (an.y - sh.y);
  // Image y grows downwards, so a larger y means the hips are lower.
  return hip.y > expectedY ? 'Lift your hips, keep your body straight' : 'Lower your hips into a straight line';
}

class PushUpRule extends FormRule {
  @override
  String get id => 'pushup';
  @override
  String get setupHint => 'Place the phone on the floor, side-on, about 2 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist, j.hip, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!);
  @override
  double get downBelow => 95;
  @override
  double get upAbove => 155;
  @override
  double get shallowThreshold => 130;
  @override
  String? get shallowCue => 'Lower your chest further';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      bodyLineFault(s, j);

}

class GluteBridgeRule extends FormRule {
  @override
  String get id => 'glute_bridge';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];

  // A rep: hip angle closes below 130 (hips down) then opens past 160 (hips up).
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!);
  @override
  double get downBelow => 130;
  @override
  double get upAbove => 160;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      null;
}

class ShoulderRaiseRule extends FormRule {
  @override
  String get id => 'shoulder_raise';
  @override
  String get setupHint => 'Stand side-on to the camera.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist, j.hip];

  // 180 - shoulder angle, so arms down = large and arms up = small.
  @override
  double measure(Skeleton s, SideJoints j) => 180 - angleDeg(s[j.hip]!, s[j.shoulder]!, s[j.wrist]!);
  @override
  double get downBelow => 95; // arm raised to ~85 degrees or more
  @override
  double get upAbove => 150; // arm back by the side
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!) < 145) return 'Keep your arm straight';
    return null;
  }
}

/// Plank is a hold, not reps: time only counts while the body is straight.
class PlankRule extends FormRule {
  double hold = 0;

  @override
  String get id => 'plank';
  @override
  String get setupHint => 'Place the phone on the floor, side-on, about 2 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.ankle]!);
  @override
  double get downBelow => 0;
  @override
  double get upAbove => 181;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      bodyLineFault(s, j);

  int _goodFrames = 0;
  int _frames = 0;

  @override
  int? get score => _frames < 15 ? null : (_goodFrames * 100 / _frames).round();

  @override
  FormFeedback update(Skeleton s, {double dtSeconds = 1 / 15}) {
    final j = bestSide(s);
    if (requiredJoints(j).any((x) => (s[x]?.likelihood ?? 0) < 0.5)) {
      return FormFeedback(
        reps: 0,
        cue: 'Step back so your whole body is in view',
        score: score,
        holdSeconds: hold,
        inFrame: false,
      );
    }
    final fault = bodyLineFault(s, j);
    _frames++;
    if (fault == null) {
      _goodFrames++;
      hold += dtSeconds;
    }
    return FormFeedback(reps: 0, cue: fault, score: score, holdSeconds: hold);
  }
}

FormRule? ruleFor(String id) => switch (id) {
  'squat' => SquatRule(),
  'sit_to_stand' => SitToStandRule(),
  'lunge' => LungeRule(),
  'pushup' => PushUpRule(),
  'glute_bridge' => GluteBridgeRule(),
  'shoulder_raise' => ShoulderRaiseRule(),
  'plank' => PlankRule(),
  _ => null,
};
