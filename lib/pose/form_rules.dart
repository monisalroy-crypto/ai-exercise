import 'dart:math' as math;

part 'form_rules_moves.dart';
part 'form_rules_generic.dart';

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
