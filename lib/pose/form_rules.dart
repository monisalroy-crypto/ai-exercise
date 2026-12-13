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
    this.repSeconds,
  });

  final int reps;

  /// Short spoken/visible cue, or null when form looks fine.
  final String? cue;

  /// Running form score 0..100, or null until a rep (or hold) has been checked.
  final int? score;
  final double holdSeconds;
  final bool inFrame;
  final bool repJustCompleted;

  /// How long the rep that just finished took, in seconds.
  final double? repSeconds;
}

/// A person's own comfortable range for one rule's measured angle, found by moving slowly through it a few times.
/// Used so reps count for people who can't (yet) reach the standard depth, and to show range improving over time.
class RangeCalibration {
  const RangeCalibration({required this.low, required this.high, required this.date});
  final double low;
  final double high;
  final DateTime date;

  double get span => high - low;

  Map<String, dynamic> toJson() => {'low': low, 'high': high, 'date': date.toIso8601String()};
  static RangeCalibration? fromJson(Object? j) {
    if (j is! Map) return null;
    final low = (j['low'] as num?)?.toDouble(), high = (j['high'] as num?)?.toDouble();
    final date = DateTime.tryParse('${j['date']}');
    if (low == null || high == null || date == null || high - low < minCalibrationSpan) return null;
    return RangeCalibration(low: low, high: high, date: date);
  }
}

/// Smallest range (degrees) we accept as a real calibration. Less than this is probably the person standing still.
const minCalibrationSpan = 20.0;

/// The rep thresholds to use, given the rule's standard ones and an optional personal range. The personal range only
/// ever makes counting easier (a shallower bottom, a lower top); it never asks for more than the standard rep.
({double down, double up, bool personal}) personalThresholds(double downBelow, double upAbove, RangeCalibration? c) {
  if (c == null || c.span < minCalibrationSpan) return (down: downBelow, up: upAbove, personal: false);
  final myDown = c.low + 0.3 * c.span;
  final myUp = c.high - 0.25 * c.span;
  // Only move a threshold the person can't comfortably get past (5 degrees of slack) on their own.
  var down = c.low + 5 > downBelow ? myDown : downBelow;
  var up = c.high - 5 < upAbove ? myUp : upAbove;
  if (up - down < 0.3 * c.span) {
    down = myDown;
    up = myUp;
  }
  final personal = down != downBelow || up != upAbove;
  return (down: down, up: up, personal: personal);
}

/// Tempo targets: the shortest time a whole rep (out and back) should take.
enum Tempo { off, steady, slow }

double? minRepSeconds(Tempo t) => switch (t) {
  Tempo.off => null,
  Tempo.steady => 2,
  Tempo.slow => 4,
};

String tempoLabel(Tempo t) => switch (t) {
  Tempo.off => 'Off',
  Tempo.steady => 'Steady: at least 2 seconds a rep',
  Tempo.slow => 'Slow: at least 4 seconds a rep',
};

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

  /// Personal range, if the person has found theirs for this move.
  RangeCalibration? calibration;

  /// Tempo target for spoken "slow down" cues. Fast moves ignore it (see [checksTempo]).
  Tempo tempo = Tempo.steady;

  /// False for moves meant to be quick (jumping jacks, marching, high knees, swings).
  bool get checksTempo => true;

  /// Seconds the last counted rep took, from leaving the top to getting back there.
  double? lastRepSeconds;
  double _repTime = 0;
  bool _inRep = false;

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

  /// True when reps are being counted against the person's own range rather than the standard one.
  bool get usingPersonalRange => personalThresholds(downBelow, upAbove, calibration).personal;

  /// The measured angle for this frame, or null if the joints it needs aren't clearly seen. For range finding.
  double? measureIfVisible(Skeleton s) {
    final j = bestSide(s);
    if (requiredJoints(j).any((x) => (s[x]?.likelihood ?? 0) < 0.5)) return null;
    return measure(s, j);
  }

  FormFeedback update(Skeleton s, {double dtSeconds = 1 / 15}) {
    final j = bestSide(s);
    final missing = requiredJoints(j).any((x) => (s[x]?.likelihood ?? 0) < 0.5);
    if (missing) {
      // Tracking was lost part-way: forget the half-done rep, so stepping back into view can't finish a rep the
      // camera didn't see. Counted reps and the score stay.
      _down = false;
      _repFault = null;
      _minThisRep = double.infinity;
      _smoothed = double.nan;
      _inRep = false;
      _repTime = 0;
      return FormFeedback(reps: reps, cue: 'Step back so your whole body is in view', score: score, inFrame: false);
    }

    final t = personalThresholds(downBelow, upAbove, calibration);
    final downAt = t.down, upAt = t.up;
    // With a personal range the standard "go lower" cue would nag at every rep, so it moves to the personal range.
    final shallowAt = t.personal ? downAt + (upAt - downAt) * 0.4 : shallowThreshold;

    final raw = measure(s, j);
    _smoothed = _smoothed.isNaN ? raw : _smoothed * 0.6 + raw * 0.4;
    final a = _smoothed;

    // Rep timer: runs from leaving the top until back at the top.
    if (a < upAt) {
      if (!_inRep) {
        _inRep = true;
        _repTime = 0;
      }
      _repTime += dtSeconds;
    }

    var completed = false;
    String? tempoCue;
    if (!_down) {
      if (a < downAt) {
        _down = true;
        _repFault = null;
        _minThisRep = double.infinity;
      } else {
        _minThisRep = math.min(_minThisRep, a);
      }
    } else if (a > upAt) {
      _down = false;
      reps++;
      completed = true;
      if (_repFault == null) _goodReps++;
      _minThisRep = double.infinity;
      lastRepSeconds = _repTime;
      final target = minRepSeconds(tempo);
      if (checksTempo && target != null && _repTime < target) {
        tempoCue = 'Slow down, take about ${target.round()} seconds a rep';
      }
    }
    if (a >= upAt) _inRep = false;

    String? cue = check(s, j, atBottom: _down, angle: a);
    if (cue != null && _down) _repFault ??= cue;

    // Partial rep: went part of the way down, came back up without depth.
    if (!_down && a > upAt && _minThisRep < shallowAt) {
      cue ??= shallowCue;
      _minThisRep = double.infinity;
    }
    cue ??= tempoCue;

    return FormFeedback(
      reps: reps,
      cue: cue,
      score: score,
      repJustCompleted: completed,
      repSeconds: completed ? lastRepSeconds : null,
    );
  }
}

/// Collects the measured angle while someone moves slowly through their range, then gives their personal range.
class RangeRecorder {
  RangeRecorder(this.rule);
  final FormRule rule;
  final List<double> _values = [];
  double _smoothed = double.nan;

  int get frames => _values.length;

  void add(Skeleton s) {
    final v = rule.measureIfVisible(s);
    if (v == null) return;
    _smoothed = _smoothed.isNaN ? v : _smoothed * 0.6 + v * 0.4;
    _values.add(_smoothed);
  }

  /// Current spread seen so far, in degrees, ignoring the odd wild frame.
  double get span {
    final r = result(DateTime.now(), force: true);
    return r == null ? 0 : r.span;
  }

  /// The person's range, or null if we didn't see enough movement. Uses the 5th and 95th percentiles so one bad frame
  /// can't stretch it.
  RangeCalibration? result(DateTime now, {bool force = false}) {
    if (_values.length < (force ? 2 : 30)) return null;
    final sorted = [..._values]..sort();
    double pct(double p) => sorted[((sorted.length - 1) * p).round()];
    final c = RangeCalibration(low: pct(0.05), high: pct(0.95), date: now);
    if (!force && c.span < minCalibrationSpan) return null;
    return c;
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
  @override
  bool get checksTempo => false;
  KneeLiftRule({this.high = false, this.upright = true});
  final bool high;

  /// False for moves done with the body horizontal (mountain climbers).
  final bool upright;
  @override
  String get id => !upright ? 'knee_drive' : (high ? 'high_knees' : 'march');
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
    if (upright && fromVerticalDeg(s[j.hip]!, s[j.shoulder]!) > 25) return 'Stand tall, don\'t lean back';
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
  KneeExtensionRule({this.small = false});

  /// Small range: the knee starts nearly straight (short arc, band lock-out).
  final bool small;
  @override
  String get id => small ? 'short_arc' : 'knee_extension';
  @override
  String get setupHint => 'Sit side-on to the camera so your leg is clear to see.';
  @override
  List<Joint> requiredJoints(SideJoints j) => [j.hip, j.knee, j.ankle];
  @override
  double measure(Skeleton s, SideJoints j) => _minKneeAngle(s, j, straightest: true);
  @override
  double get downBelow => small ? 160 : 110;
  @override
  double get upAbove => small ? 172 : 155;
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
  bool get checksTempo => false;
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

FormRule? ruleFor(String id) => switch (id) {
  'curl' => ElbowRule(
    'curl',
    setupHint: 'Stand or sit side-on to the camera, arm in view.',
    downBelow: 75,
    upAbove: 145,
    elbowBySide: true,
  ),
  'elbow' => ElbowRule(
    'elbow',
    setupHint: 'Side-on to the camera with your whole arm in view.',
    downBelow: 95,
    upAbove: 150,
  ),
  'pull_up' => ElbowRule(
    'pull_up',
    setupHint: 'Side-on to the camera, the bar and your whole body in view.',
    downBelow: 95,
    upAbove: 150,
  ),
  'dip' => ElbowRule('dip', setupHint: 'Put the chair or step side-on to the camera.', downBelow: 115, upAbove: 150),
  'knee_drive' => KneeLiftRule(high: true, upright: false),
  'short_arc' => KneeExtensionRule(small: true),
  'small_knee_bend' => SmallKneeBendRule(),
  'lateral_raise' => LateralRaiseRule(),
  'leg_swing' => LegSwingRule(),
  'leg_spread' => LegSpreadRule(),
  'knee_spread' => LegSpreadRule(knees: true),
  'pull_apart' => PullApartRule(),
  'side_bend' => SideBendRule(),
  'hang' => HangRule(),
  'quad_stretch' => QuadStretchRule(),
  'bridge_hold' => BridgeHoldRule(),
  'tall_hold' => TallHoldRule(),
  'lying_leg_stretch' => LyingLegStretchRule(),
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
