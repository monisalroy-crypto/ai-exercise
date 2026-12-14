part of 'form_rules.dart';

// ---------- Generic checks used by many exercises ----------

/// Elbow bends and straightens: curls, triceps, presses, pull-ups, dips.
class ElbowRule extends FormRule {
  ElbowRule(
    this.id, {
    required this.setupHint,
    required this.downBelow,
    required this.upAbove,
    this.elbowBySide = false,
  });
  @override
  final String id;
  @override
  final String setupHint;
  @override
  final double downBelow;
  @override
  final double upAbove;

  /// Curls: the upper arm should stay by the side.
  final bool elbowBySide;
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist];
  @override
  double measure(Skeleton s, SideJoints j) => angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!);
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) {
    if (elbowBySide && fromVerticalDeg(s[j.shoulder]!, s[j.elbow]!) > 35) return 'Keep your elbow by your side';
    return null;
  }
}

/// Small knee bend (mini squat, step-down): the more bent knee.
class SmallKneeBendRule extends FormRule {
  @override
  String get id => 'small_knee_bend';
  @override
  String get setupHint => 'Stand side-on to the camera, holding a counter or rail if you like.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => _minKneeAngle(s, j);
  @override
  double get downBelow => 150;
  @override
  double get upAbove => 168;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      atBottom && angle < 100 ? 'Only bend a little for this one' : null;
}

/// Arms out to the sides, facing the camera: side raises.
class LateralRaiseRule extends FormRule {
  @override
  String get id => 'lateral_raise';
  @override
  String get setupHint => 'Face the camera, 2 to 3 metres away, arms in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftHip,
    Joint.rightHip,
  ];
  // 180 minus the average arm-to-body angle: arms down about 180, at shoulder height about 90.
  double _avg(Skeleton s) =>
      (angleDeg(s[Joint.leftHip]!, s[Joint.leftShoulder]!, s[Joint.leftWrist]!) +
          angleDeg(s[Joint.rightHip]!, s[Joint.rightShoulder]!, s[Joint.rightWrist]!)) /
      2;
  @override
  double measure(Skeleton s, SideJoints j) => 180 - _avg(s);
  @override
  double get downBelow => 105;
  @override
  double get upAbove => 150;
  @override
  double get shallowThreshold => 125;
  @override
  String? get shallowCue => 'Lift your arms to shoulder height';
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      _avg(s) > 115 ? 'Stop at shoulder height' : null;
}

/// Standing leg lifts to the side or back: a leg swings away from vertical.
class LegSwingRule extends FormRule {
  @override
  bool get checksTempo => false;
  @override
  String get id => 'leg_swing';
  @override
  String get setupHint => 'Stand side-on for back lifts, or face the camera for side lifts. Hold a chair.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [
    Joint.leftHip,
    Joint.rightHip,
    Joint.leftAnkle,
    Joint.rightAnkle,
    j.shoulder,
  ];
  @override
  double measure(Skeleton s, SideJoints j) =>
      90 -
      math.max(
        fromVerticalDeg(s[Joint.leftHip]!, s[Joint.leftAnkle]!),
        fromVerticalDeg(s[Joint.rightHip]!, s[Joint.rightAnkle]!),
      );
  @override
  double get downBelow => 74;
  @override
  double get upAbove => 84;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 20 ? 'Keep your body tall and still' : null;
}

Point _mid(Point a, Point b) => Point((a.x + b.x) / 2, (a.y + b.y) / 2, math.min(a.likelihood, b.likelihood));

/// Legs or knees open apart and close again, facing the camera: clamshells,
/// side leg raises, side steps.
class LegSpreadRule extends FormRule {
  LegSpreadRule({this.knees = false});
  final bool knees;
  @override
  String get id => knees ? 'knee_spread' : 'leg_spread';
  @override
  String get setupHint => knees
      ? 'Lie on your side facing the camera, phone at floor level, knees in view.'
      : 'Face the camera with your whole body in view (or lie on your side facing it).';
  Joint get _l => knees ? Joint.leftKnee : Joint.leftAnkle;
  Joint get _r => knees ? Joint.rightKnee : Joint.rightAnkle;
  @override
  List<Joint> requiredJoints(SideJoints j) => [Joint.leftHip, Joint.rightHip, _l, _r];
  // Knees (clamshell): the angle between the knees seen from the middle of the hips; they start together.
  // Legs: the angle between the two leg lines, so a hip-width stance still reads as closed.
  @override
  double measure(Skeleton s, SideJoints j) {
    if (knees) return 180 - angleDeg(s[_l]!, _mid(s[Joint.leftHip]!, s[Joint.rightHip]!), s[_r]!);
    final l = s[Joint.leftHip]!, r = s[Joint.rightHip]!, la = s[_l]!, ra = s[_r]!;
    final a = math.atan2(la.y - l.y, la.x - l.x) - math.atan2(ra.y - r.y, ra.x - r.x);
    var deg = (a * 180 / math.pi).abs();
    if (deg > 180) deg = 360 - deg;
    return 180 - deg;
  }

  @override
  double get downBelow => knees ? 150 : 160;
  @override
  double get upAbove => knees ? 168 : 172;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
}

/// Hands move apart and back together, facing the camera: band pull-aparts, hugs, reverse flys.
class PullApartRule extends FormRule {
  @override
  String get id => 'pull_apart';
  @override
  String get setupHint => 'Face the camera with both arms in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [
    Joint.leftShoulder,
    Joint.rightShoulder,
    Joint.leftWrist,
    Joint.rightWrist,
  ];
  // 100 divided by how many shoulder-widths apart the hands are: together about 120, wide about 40.
  @override
  double measure(Skeleton s, SideJoints j) {
    double d(Point a, Point b) => math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
    final sh = d(s[Joint.leftShoulder]!, s[Joint.rightShoulder]!);
    final hands = d(s[Joint.leftWrist]!, s[Joint.rightWrist]!);
    if (sh <= 0) return 180;
    return (100 / (hands / sh).clamp(0.5, 5)).clamp(0, 180).toDouble();
  }

  @override
  double get downBelow => 50;
  @override
  double get upAbove => 90;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) => null;
}

/// Leaning to one side and back, facing the camera.
class SideBendRule extends FormRule {
  @override
  String get id => 'side_bend';
  @override
  String get setupHint => 'Face the camera, 2 to 3 metres away.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [Joint.leftShoulder, Joint.rightShoulder, Joint.leftHip, Joint.rightHip];
  @override
  double measure(Skeleton s, SideJoints j) =>
      90 -
      fromVerticalDeg(
        _mid(s[Joint.leftHip]!, s[Joint.rightHip]!),
        _mid(s[Joint.leftShoulder]!, s[Joint.rightShoulder]!),
      );
  @override
  double get downBelow => 78;
  @override
  double get upAbove => 86;
  @override
  String? check(Skeleton s, SideJoints j, {required bool atBottom, required double angle}) =>
      angle < 55 ? 'Not so far, a gentle lean is enough' : null;
}

/// Hanging from a bar: arms straight overhead.
class HangRule extends HoldRule {
  @override
  String get id => 'hang';
  @override
  String get setupHint => 'Stand side-on to the camera, the bar and your whole body in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.elbow, j.wrist, j.hip];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    if (s[j.wrist]!.y > s[j.shoulder]!.y) return 'Hold the bar overhead';
    if (angleDeg(s[j.shoulder]!, s[j.elbow]!, s[j.wrist]!) < 150) return 'Let your arms straighten';
    return null;
  }
}

/// Thigh stretch, standing or lying: one heel drawn up to the bottom.
class QuadStretchRule extends HoldRule {
  @override
  String get id => 'quad_stretch';
  @override
  String get setupHint => 'Side-on to the camera, whole leg in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.hip, j.knee, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) =>
      _minKneeAngle(s, j) > 65 ? 'Bring your heel closer to your bottom' : null;
}

/// Holding the hips up in a bridge (for example while marching).
class BridgeHoldRule extends HoldRule {
  @override
  String get id => 'bridge_hold';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee];
  @override
  String? holdFault(Skeleton s, SideJoints j) =>
      angleDeg(s[j.shoulder]!, s[j.hip]!, s[j.knee]!) < 150 ? 'Keep your hips up' : null;
}

/// Standing or walking tall (carries): body upright, not leaning.
class TallHoldRule extends HoldRule {
  @override
  String get id => 'tall_hold';
  @override
  String get setupHint => 'Face the camera or stand side-on, whole body in view.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    if (fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 12) return 'Stand tall, don\'t lean';
    final l = s[Joint.leftShoulder], r = s[Joint.rightShoulder];
    if (l != null && r != null && l.likelihood >= 0.5 && r.likelihood >= 0.5) {
      final width = (l.x - r.x).abs();
      if (width > 0 && (l.y - r.y).abs() > width * 0.25) return 'Keep your shoulders level';
    }
    return null;
  }
}

/// Lying hamstring stretch: one straight leg raised.
class LyingLegStretchRule extends HoldRule {
  @override
  String get id => 'lying_leg_stretch';
  @override
  String get setupHint => 'Lie side-on to the camera, phone at floor level.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.shoulder, j.hip, j.knee, j.ankle];
  @override
  String? holdFault(Skeleton s, SideJoints j) {
    if (_minHipAngle(s, j) > 140) return 'Raise your leg a little higher';
    if (_minKneeAngle(s, j, straightest: true) < 140) return 'Keep the raised knee fairly straight';
    return null;
  }
}
