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
  leftHeel,
  rightHeel,
  leftFootIndex,
  rightFootIndex,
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
  double score(SideJoints j) => [
    j.shoulder,
    j.hip,
    j.knee,
    j.ankle,
    j.elbow,
    j.wrist,
  ].map((x) => s[x]?.likelihood ?? 0).fold(0.0, (a, b) => a + b);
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
      return FormFeedback(reps: reps, cue: 'Step back so your whole body is in view', score: score, inFrame: false);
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

    return FormFeedback(reps: reps, cue: cue, score: score, repJustCompleted: completed);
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
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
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
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => bodyLineFault(s, j);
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
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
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

/// A hold, not reps: time only counts while [holdFault] finds nothing wrong.
abstract class HoldRule extends FormRule {
  double hold = 0;
  int _goodFrames = 0;
  int _frames = 0;

  /// Cue when the position isn't right, or null while it's good.
  String? holdFault(Skeleton s, SideJoints j);

  @override
  double measure(Skeleton s, SideJoints j) => 0;
  @override
  double get downBelow => 0;
  @override
  double get upAbove => 181;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => holdFault(s, j);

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
    final fault = holdFault(s, j);
    _frames++;
    if (fault == null) {
      _goodFrames++;
      hold += dtSeconds;
    }
    return FormFeedback(reps: 0, cue: fault, score: score, holdSeconds: hold);
  }
}

class PlankRule extends HoldRule {
  @override
  String get id => 'plank';
  @override
  String get setupHint => 'Place the phone on the floor, side-on, about 2 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) => bodyLineFault(s, j);
}

/// Wall sit: knees near a right angle, back upright against the wall.
class WallSitRule extends HoldRule {
  @override
  String get id => 'wall_sit';
  @override
  String get setupHint => 'Put the phone side-on to the wall, about 2 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    final knee = angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!);
    if (knee > 125) return 'Slide a little lower';
    if (knee < 70) return 'Come up a little, knees at about a right angle';
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 25) return 'Keep your back against the wall';
    return null;
  }
}

/// Supported single-leg stand: one foot clearly off the floor, body upright.
class SingleLegStandRule extends HoldRule {
  @override
  String get id => 'single_leg_stand';
  @override
  String get setupHint => 'Stand side-on to the camera with a chair or counter to hold.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [Joint.leftAnkle, Joint.rightAnkle, j.hip, j.knee, j.shoulder];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    final l = s[Joint.leftAnkle]!, r = s[Joint.rightAnkle]!;
    final leg = (s[j.ankle]!.y - s[j.hip]!.y).abs();
    if (leg <= 0) return 'Step back so your whole body is in view';
    if ((l.y - r.y).abs() < leg * 0.08) return 'Lift one foot just off the floor';
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 20) return 'Stand tall';
    return null;
  }
}

/// Bird dog, seen side-on: the hip opens as the leg extends back.
/// Measured as 180 minus the shoulder-hip-knee angle: on all fours about 90,
/// leg extended about 10.
class BirdDogRule extends FormRule {
  @override
  String get id => 'bird_dog';
  @override
  String get setupHint => 'Kneel side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];
  @override
  double measure(Skeleton s, SideJoints j) => 180 - _maxHipAngle(s, j);
  @override
  double get downBelow => 40;
  @override
  double get upAbove => 70;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) < 60) return 'Keep your back flat like a table';
    return null;
  }
}

/// The more open hip angle of the two legs, so either leg can be extended.
double _maxHipAngle(Skeleton s, SideJoints j) {
  double? a(SideJoints x) {
    final sh = s[x.shoulder], h = s[x.hip], k = s[x.knee];
    if (sh == null || h == null || k == null || h.likelihood < 0.5 || k.likelihood < 0.5) return null;
    return angleDeg(sh, h, k);
  }

  final l = a(_left), r = a(_right);
  if (l == null && r == null) return angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!);
  return math.max(l ?? 0, r ?? 0);
}

/// The more closed hip angle of the two legs: the lifted knee.
double _minHipAngle(Skeleton s, SideJoints j) {
  double? a(SideJoints x) {
    final sh = s[x.shoulder], h = s[x.hip], k = s[x.knee];
    if (sh == null || h == null || k == null || h.likelihood < 0.5 || k.likelihood < 0.5) return null;
    return angleDeg(sh, h, k);
  }

  final l = a(_left), r = a(_right);
  if (l == null && r == null) return angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!);
  return math.min(l ?? 180, r ?? 180);
}

/// Marching and high knees: counts each knee lift.
class KneeLiftRule extends FormRule {
  KneeLiftRule({this.high = false});
  final bool high;
  @override
  String get id => high ? 'high_knees' : 'march';
  @override
  String get setupHint => 'Stand side-on to the camera, 2 to 3 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];
  @override
  double measure(Skeleton s, SideJoints j) => _minHipAngle(s, j);
  @override
  double get downBelow => high ? 115 : 140;
  @override
  double get upAbove => 160;
  @override
  double get shallowThreshold => high ? 140 : 152;
  @override
  String? get shallowCue => high ? 'Knees up to hip height' : 'Lift your knees a little higher';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 25) return 'Stand tall, don\'t lean back';
    return null;
  }
}

/// Overhead press (standing or seated): elbows bent at the shoulders, then
/// arms straight with hands above the shoulders.
class ShoulderPressRule extends FormRule {
  @override
  String get id => 'shoulder_press';
  @override
  String get setupHint => 'Sit or stand side-on to the camera.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist, j.hip];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!);
  @override
  double get downBelow => 100;
  @override
  double get upAbove => 155;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (!atBottom && angle > 150 && s[j.wrist]!.y > s[j.shoulder]!.y) return 'Press up overhead, not forward';
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 20) return 'Don\'t lean back, keep your ribs down';
    return null;
  }
}

/// Seated knee extension: bent knee straightens out in front.
class KneeExtensionRule extends FormRule {
  @override
  String get id => 'knee_extension';
  @override
  String get setupHint => 'Sit side-on to the camera so your leg is clear to see.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => _minKneeAngle(s, j, straightest: true);
  @override
  double get downBelow => 110;
  @override
  double get upAbove => 155;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
}

double _minKneeAngle(Skeleton s, SideJoints j, {bool straightest = false}) {
  double? a(SideJoints x) {
    final h = s[x.hip], k = s[x.knee], an = s[x.ankle];
    if (h == null || k == null || an == null || k.likelihood < 0.5 || an.likelihood < 0.5) return null;
    return angleDeg(h, k, an);
  }

  final l = a(_left), r = a(_right);
  if (l == null && r == null) return angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!);
  return straightest ? math.max(l ?? 0, r ?? 0) : math.min(l ?? 180, r ?? 180);
}

/// Straight leg raise, lying on the back: the straight leg lifts from the floor.
class StraightLegRaiseRule extends FormRule {
  @override
  String get id => 'straight_leg_raise';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.ankle]!);
  @override
  double get downBelow => 155; // leg lifted about 25 degrees or more
  @override
  double get upAbove => 170; // leg back down
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (atBottom && angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!) < 155) return 'Keep the lifting knee straight';
    return null;
  }
}

/// Heel slide, lying on the back: the heel slides in and the knee bends.
class HeelSlideRule extends FormRule {
  @override
  String get id => 'heel_slide';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => _minKneeAngle(s, j);
  @override
  double get downBelow => 120;
  @override
  double get upAbove => 160;
  @override
  double get shallowThreshold => 145;
  @override
  String? get shallowCue => 'Slide your heel a little closer, only as far as is comfortable';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
}

/// Romanian deadlift: hips hinge back with a soft, fairly straight knee.
class HipHingeRule extends FormRule {
  @override
  String get id => 'hip_hinge';
  @override
  String get setupHint => 'Stand side-on to the camera, 2 to 3 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!);
  @override
  double get downBelow => 115;
  @override
  double get upAbove => 160;
  @override
  double get shallowThreshold => 140;
  @override
  String? get shallowCue => 'Push your hips further back';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (atBottom && angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!) < 130) {
      return 'Less knee bend: push your hips back instead';
    }
    return null;
  }
}

/// Wall push-up: a shorter elbow bend than a floor push-up.
class WallPushUpRule extends PushUpRule {
  @override
  String get id => 'wall_pushup';
  @override
  String get setupHint => 'Stand side-on to the camera, with the wall to one side of the picture.';
  @override
  double get downBelow => 110;
  @override
  double get upAbove => 150;
  @override
  double get shallowThreshold => 135;
  @override
  String? get shallowCue => 'Bring your chest closer to the wall';
}

/// Rows (band, dumbbell or seated squeeze): the arm pulls in from straight to bent.
class RowRule extends FormRule {
  @override
  String get id => 'row';
  @override
  String get setupHint => 'Stand or sit side-on to the camera.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!);
  @override
  double get downBelow => 105;
  @override
  double get upAbove => 150;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    final hip = s[j.hip];
    // Judge the current frame only once the elbow is really bent.
    if (measure(s, j) < downBelow && hip != null && hip.likelihood >= 0.5) {
      // Elbow should come back level with the body, not stay out in front.
      final reach = (s[j.elbow]!.x - s[j.shoulder]!.x).abs();
      final torso = (hip.y - s[j.shoulder]!.y).abs();
      if (torso > 0 && reach > torso * 0.45 && fromVerticalDeg(hip, s[j.shoulder]!) < 30) {
        return 'Pull your elbow back past your side';
      }
    }
    return null;
  }
}

/// Jumping jacks, facing the camera: counts each time the arms go overhead.
class JumpingJackRule extends FormRule {
  @override
  String get id => 'jumping_jacks';
  @override
  String get setupHint => 'Face the camera, 2 to 3 metres away, whole body in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftHip,
    Joint.rightHip,
  ];
  // 180 minus the average arm-to-body angle: arms down about 170, overhead about 20.
  @override
  double measure(Skeleton s, SideJoints j) {
    final l = angleDeg(s[Joint.leftHip]!, s[Joint.leftShoulder]!, s[Joint.leftWrist]!);
    final r = angleDeg(s[Joint.rightHip]!, s[Joint.rightShoulder]!, s[Joint.rightWrist]!);
    return 180 - (l + r) / 2;
  }

  @override
  double get downBelow => 50;
  @override
  double get upAbove => 140;
  @override
  double get shallowThreshold => 90;
  @override
  String? get shallowCue => 'Arms all the way up overhead';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
}

/// Calf raise, side-on: the heel lifts so the foot tilts up from flat.
class CalfRaiseRule extends FormRule {
  @override
  String get id => 'calf_raise';
  @override
  String get setupHint => 'Stand side-on to the camera with your feet clearly in view. Hold a wall or chair.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.knee, j.ankle, _heel(j), _toe(j)];
  // Foot angle from vertical: flat about 90, up on the toes about 60.
  @override
  double measure(Skeleton s, SideJoints j) => fromVerticalDeg(s[_heel(j)]!, s[_toe(j)]!);
  @override
  double get downBelow => 72;
  @override
  double get upAbove => 82;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    final hip = s[j.hip];
    if (hip != null && hip.likelihood >= 0.5 && angleDeg(hip, s[j.knee]!, s[j.ankle]!) < 155) {
      return 'Keep your knees straight';
    }
    return null;
  }
}

Joint _heel(SideJoints j) => j.ankle == Joint.leftAnkle ? Joint.leftHeel : Joint.rightHeel;
Joint _toe(SideJoints j) => j.ankle == Joint.leftAnkle ? Joint.leftFootIndex : Joint.rightFootIndex;

/// Seated hamstring stretch: legs straight, leaning forward from the hips.
class HamstringStretchRule extends HoldRule {
  @override
  String get id => 'hamstring_stretch';
  @override
  String get setupHint => 'Sit side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    if (angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!) < 150) return 'Straighten your legs, a soft knee is fine';
    if (angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!) > 80) return 'Lean forward from your hips';
    return null;
  }
}

/// Child's pose: sitting back on the heels with the chest down.
class ChildsPoseRule extends HoldRule {
  @override
  String get id => 'childs_pose';
  @override
  String get setupHint => 'Kneel side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    if (angleDeg(s[j.hip]!, s[j.knee]!, s[j.ankle]!) > 70) return 'Sit back towards your heels';
    if (angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!) > 75) return 'Let your chest sink towards the floor';
    return null;
  }
}

/// Wall calf stretch: back leg straight, front knee bent.
class CalfStretchRule extends HoldRule {
  @override
  String get id => 'calf_stretch';
  @override
  String get setupHint => 'Stand side-on to the camera, hands on a wall.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [
    Joint.leftHip,
    Joint.leftKnee,
    Joint.leftAnkle,
    Joint.rightHip,
    Joint.rightKnee,
    Joint.rightAnkle,
  ];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    final l = angleDeg(s[Joint.leftHip]!, s[Joint.leftKnee]!, s[Joint.leftAnkle]!);
    final r = angleDeg(s[Joint.rightHip]!, s[Joint.rightKnee]!, s[Joint.rightAnkle]!);
    final straight = math.max(l, r), bent = math.min(l, r);
    final apart = (s[Joint.leftAnkle]!.x - s[Joint.rightAnkle]!.x).abs();
    final leg = (s[Joint.leftAnkle]!.y - s[Joint.leftHip]!.y).abs();
    if (apart < leg * 0.3) return 'Step one foot back';
    if (straight < 165) return 'Straighten your back leg, heel down';
    if (bent > 165) return 'Bend your front knee a little';
    return null;
  }
}

/// Knee to chest, lying on the back: one knee hugged in.
class KneeToChestRule extends HoldRule {
  @override
  String get id => 'knee_to_chest';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];
  @override
  String? holdFault(Skeleton s, SideJoints j) =>
      _minHipAngle(s, j) > 75 ? 'Gently draw your knee closer to your chest' : null;
}

FormRule? ruleFor(String id) => switch (id) {
  'squat' => SquatRule(),
  'sit_to_stand' => SitToStandRule(),
  'lunge' => LungeRule(),
  'pushup' => PushUpRule(),
  'glute_bridge' => GluteBridgeRule(),
  'shoulder_raise' => ShoulderRaiseRule(),
  'plank' => PlankRule(),
  'wall_sit' => WallSitRule(),
  'single_leg_stand' => SingleLegStandRule(),
  'bird_dog' => BirdDogRule(),
  'march' => KneeLiftRule(),
  'high_knees' => KneeLiftRule(high: true),
  'shoulder_press' => ShoulderPressRule(),
  'knee_extension' => KneeExtensionRule(),
  'straight_leg_raise' => StraightLegRaiseRule(),
  'heel_slide' => HeelSlideRule(),
  'hip_hinge' => HipHingeRule(),
  'wall_pushup' => WallPushUpRule(),
  'row' => RowRule(),
  'jumping_jacks' => JumpingJackRule(),
  'calf_raise' => CalfRaiseRule(),
  'hamstring_stretch' => HamstringStretchRule(),
  'childs_pose' => ChildsPoseRule(),
  'calf_stretch' => CalfStretchRule(),
  'knee_to_chest' => KneeToChestRule(),
  _ => null,
};
