import 'dart:math' as math;

import 'package:ai_exercise/pose/form_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Side-on skeleton (left side visible) with a given knee angle and torso lean.
Skeleton squatPose(double kneeDeg, {double leanDeg = 20}) {
  const ankle = Point(100, 400);
  const knee = Point(100, 300);
  // Thigh direction: rotate "up" vector by (180 - kneeDeg) towards -x.
  final t = (180 - kneeDeg) * math.pi / 180;
  final hip = Point(knee.x - 100 * math.sin(t), knee.y - 100 * math.cos(t));
  final l = leanDeg * math.pi / 180;
  final shoulder = Point(hip.x + 120 * math.sin(l), hip.y - 120 * math.cos(l));
  return {
    Joint.leftAnkle: ankle,
    Joint.leftKnee: knee,
    Joint.leftHip: hip,
    Joint.leftShoulder: shoulder,
    Joint.leftElbow: shoulder,
    Joint.leftWrist: shoulder,
  };
}

void feed(FormRule r, List<Skeleton> frames) {
  for (final f in frames) {
    for (var i = 0; i < 4; i++) {
      r.update(f); // repeat so smoothing settles
    }
  }
}

void main() {
  moreRules();
  rules31();
  test('angle helper', () {
    expect(angleDeg(const Point(0, 0), const Point(1, 0), const Point(1, 1)), closeTo(90, 0.01));
    expect(angleDeg(const Point(0, 0), const Point(1, 0), const Point(2, 0)), closeTo(180, 0.01));
  });

  test('squat counts full reps', () {
    final r = SquatRule();
    for (var i = 0; i < 3; i++) {
      feed(r, [squatPose(175), squatPose(130), squatPose(85), squatPose(130), squatPose(175)]);
    }
    expect(r.reps, 3);
    expect(r.score, 100);
  });

  test('losing sight of the person mid-rep never finishes that rep', () {
    final r = SquatRule();
    feed(r, [squatPose(175), squatPose(85)]); // down
    final out = r.update(<Joint, Point>{});
    expect(out.inFrame, isFalse);
    feed(r, [squatPose(175)]); // back in view standing
    expect(r.reps, 0);
    feed(r, [squatPose(85), squatPose(175)]); // a real rep still counts
    expect(r.reps, 1);
  });

  test('no score until a rep is checked', () {
    expect(SquatRule().score, isNull);
    expect(PlankRule().score, isNull);
  });

  test('squat warns about leaning forward and lowers score', () {
    final r = SquatRule();
    feed(r, [squatPose(175), squatPose(85, leanDeg: 65), squatPose(175)]);
    expect(r.reps, 1);
    expect(r.score, 0);
    late FormFeedback fb;
    for (var i = 0; i < 4; i++) {
      fb = r.update(squatPose(85, leanDeg: 65));
    }
    expect(fb.cue, 'Keep your chest up');
  });

  test('half squat does not count and asks to go lower', () {
    final r = SquatRule();
    feed(r, [squatPose(175), squatPose(125)]);
    FormFeedback? last;
    for (var i = 0; i < 6; i++) {
      last = r.update(squatPose(175));
      if (last.cue != null) break;
    }
    expect(r.reps, 0);
    expect(last!.cue, 'Go a little lower');
  });

  test('asks the person to step back when joints are missing', () {
    final r = SquatRule();
    final fb = r.update({Joint.leftShoulder: const Point(0, 0)});
    expect(fb.inFrame, isFalse);
  });

  test('plank detects sagging hips', () {
    final r = PlankRule();
    // Shoulder at left, ankle at right, hip dropped (larger y).
    final sag = {
      Joint.leftShoulder: const Point(0, 100),
      Joint.leftHip: const Point(100, 160),
      Joint.leftAnkle: const Point(200, 110),
    };
    expect(r.update(sag).cue, contains('Lift your hips'));
    final good = {
      Joint.leftShoulder: const Point(0, 100),
      Joint.leftHip: const Point(100, 105),
      Joint.leftAnkle: const Point(200, 110),
    };
    final fb = r.update(good, dtSeconds: 1);
    expect(fb.cue, isNull);
    expect(fb.holdSeconds, 1);
  });

  test('every form-check id in the library has a rule', () {
    for (final id in ['squat', 'sit_to_stand', 'lunge', 'pushup', 'glute_bridge', 'shoulder_raise', 'plank']) {
      expect(ruleFor(id), isNotNull, reason: id);
    }
  });
}

/// Builds a side-on skeleton (left side) from a few named points; both sides
/// get the same points unless given.
Skeleton sk(Map<Joint, Point> left, {Map<Joint, Point> right = const {}}) {
  final out = <Joint, Point>{...left};
  const mirror = {
    Joint.leftShoulder: Joint.rightShoulder,
    Joint.leftElbow: Joint.rightElbow,
    Joint.leftWrist: Joint.rightWrist,
    Joint.leftHip: Joint.rightHip,
    Joint.leftKnee: Joint.rightKnee,
    Joint.leftAnkle: Joint.rightAnkle,
  };
  for (final e in left.entries) {
    final m = mirror[e.key];
    if (m != null) out[m] = right[m] ?? Point(e.value.x, e.value.y, 0.4);
  }
  out.addAll(right);
  return out;
}

void reps(FormRule r, List<Skeleton> cycle, int n) {
  for (var i = 0; i < n; i++) {
    feed(r, cycle);
  }
}

void moreRules() {
  test('march counts knee lifts on either leg', () {
    const sh = Point(100, 100), hip = Point(100, 250);
    final standing = sk({Joint.leftShoulder: sh, Joint.leftHip: hip, Joint.leftKnee: const Point(100, 350)});
    final lifted = sk(
      {Joint.leftShoulder: sh, Joint.leftHip: hip, Joint.leftKnee: const Point(100, 350)},
      right: {Joint.rightShoulder: sh, Joint.rightHip: hip, Joint.rightKnee: const Point(190, 290)},
    );
    final r = ruleFor('march')!;
    reps(r, [standing, lifted, standing], 3);
    expect(r.reps, 3);
  });

  test('shoulder press counts and warns when pressing forward', () {
    const sh = Point(100, 100), hip = Point(100, 250);
    final bottom = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftElbow: const Point(130, 110),
      Joint.leftWrist: const Point(130, 60),
    });
    final top = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftElbow: const Point(105, 40),
      Joint.leftWrist: const Point(108, -20),
    });
    final forward = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftElbow: const Point(160, 105),
      Joint.leftWrist: const Point(220, 110),
    });
    final r = ruleFor('shoulder_press')!;
    reps(r, [bottom, top, bottom], 2);
    expect(r.reps, 2);
    expect(r.score, 100);
    FormFeedback? fb;
    for (var i = 0; i < 6; i++) {
      fb = r.update(forward);
    }
    expect(fb!.cue, 'Press up overhead, not forward');
  });

  test('wall sit hold only counts near a right angle', () {
    const sh = Point(100, 100), hip = Point(100, 250), knee = Point(250, 250);
    final good = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftKnee: knee,
      Joint.leftAnkle: const Point(250, 400),
    });
    final high = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftKnee: const Point(160, 380),
      Joint.leftAnkle: const Point(180, 520),
    });
    final r = ruleFor('wall_sit')! as HoldRule;
    expect(r.update(good, dtSeconds: 1).cue, isNull);
    expect(r.update(high, dtSeconds: 1).cue, 'Slide a little lower');
    expect(r.hold, 1);
  });

  test('single-leg stand needs one foot off the floor', () {
    final base = {
      Joint.leftShoulder: const Point(100, 100),
      Joint.leftHip: const Point(100, 250),
      Joint.leftKnee: const Point(100, 350),
      Joint.leftAnkle: const Point(100, 450),
    };
    final r = ruleFor('single_leg_stand')! as HoldRule;
    expect(
      r.update(sk(base, right: {Joint.rightAnkle: const Point(100, 450)})).cue,
      'Lift one foot just off the floor',
    );
    expect(r.update(sk(base, right: {Joint.rightAnkle: const Point(110, 400)})).cue, isNull);
  });

  test('straight leg raise counts lifts and wants a straight knee', () {
    const sh = Point(0, 300), hip = Point(150, 300);
    final down = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftKnee: const Point(250, 300),
      Joint.leftAnkle: const Point(350, 300),
    });
    final up = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftKnee: const Point(237, 250),
      Joint.leftAnkle: const Point(323, 200),
    });
    final r = ruleFor('straight_leg_raise')!;
    reps(r, [down, up, down], 2);
    expect(r.reps, 2);
    expect(r.score, 100);
  });

  test('hip hinge counts and flags squatting instead of hinging', () {
    const knee = Point(110, 350), ankle = Point(110, 450);
    final stand = sk({
      Joint.leftShoulder: const Point(100, 100),
      Joint.leftHip: const Point(100, 250),
      Joint.leftKnee: knee,
      Joint.leftAnkle: ankle,
    });
    final hinge = sk({
      Joint.leftShoulder: const Point(230, 200),
      Joint.leftHip: const Point(80, 250),
      Joint.leftKnee: knee,
      Joint.leftAnkle: ankle,
    });
    final squatty = sk({
      Joint.leftShoulder: const Point(200, 180),
      Joint.leftHip: const Point(20, 300),
      Joint.leftKnee: const Point(150, 330),
      Joint.leftAnkle: ankle,
    });
    final r = ruleFor('hip_hinge')!;
    reps(r, [stand, hinge, stand], 1);
    expect(r.reps, 1);
    expect(r.score, 100);
    reps(r, [stand, squatty, stand, stand], 1);
    expect(r.reps, 2);
    expect(r.score, 50);
  });

  test('every form check in the library has a rule and a demo', () {
    // Checked against the real library in demo_test too.
    for (final id in [
      'wall_sit',
      'single_leg_stand',
      'bird_dog',
      'march',
      'high_knees',
      'shoulder_press',
      'knee_extension',
      'straight_leg_raise',
      'heel_slide',
      'hip_hinge',
    ]) {
      expect(ruleFor(id), isNotNull, reason: id);
    }
  });
}

void rules31() {
  test('row counts pulls', () {
    const sh = Point(100, 100), hip = Point(100, 250);
    final out = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftElbow: const Point(170, 105),
      Joint.leftWrist: const Point(240, 110),
    });
    final pulled = sk({
      Joint.leftShoulder: sh,
      Joint.leftHip: hip,
      Joint.leftElbow: const Point(80, 170),
      Joint.leftWrist: const Point(140, 140),
    });
    final r = ruleFor('row')!;
    reps(r, [out, pulled, out, out], 2);
    expect(r.reps, 2);
    expect(r.score, 100);
  });

  test('jumping jacks count arms overhead', () {
    Skeleton pose(bool up) => {
      Joint.leftShoulder: const Point(80, 100),
      Joint.rightShoulder: const Point(120, 100),
      Joint.leftHip: const Point(85, 250),
      Joint.rightHip: const Point(115, 250),
      Joint.leftWrist: up ? const Point(60, 0) : const Point(75, 240),
      Joint.rightWrist: up ? const Point(140, 0) : const Point(125, 240),
    };
    final r = ruleFor('jumping_jacks')!;
    reps(r, [pose(false), pose(true), pose(false), pose(false)], 3);
    expect(r.reps, 3);
  });

  test('calf raise counts heel lifts', () {
    Skeleton pose(bool up) => sk({
      Joint.leftHip: const Point(100, 200),
      Joint.leftKnee: const Point(100, 300),
      Joint.leftAnkle: Point(100, up ? 385 : 400),
      Joint.leftHeel: Point(95, up ? 385 : 410),
      Joint.leftFootIndex: const Point(140, 410),
      Joint.leftShoulder: const Point(100, 60),
    })..addAll({Joint.rightHeel: const Point(0, 0, 0.1), Joint.rightFootIndex: const Point(0, 0, 0.1)});
    final r = ruleFor('calf_raise')!;
    reps(r, [pose(false), pose(true), pose(false), pose(false)], 2);
    expect(r.reps, 2);
  });

  test('stretch holds check position', () {
    final ham = ruleFor('hamstring_stretch')! as HoldRule;
    final upright = sk({
      Joint.leftShoulder: const Point(100, 100),
      Joint.leftHip: const Point(100, 250),
      Joint.leftKnee: const Point(200, 250),
      Joint.leftAnkle: const Point(300, 250),
    });
    final leaning = sk({
      Joint.leftShoulder: const Point(200, 180),
      Joint.leftHip: const Point(100, 250),
      Joint.leftKnee: const Point(200, 250),
      Joint.leftAnkle: const Point(300, 250),
    });
    expect(ham.update(upright).cue, 'Lean forward from your hips');
    expect(ham.update(leaning).cue, isNull);

    final calf = ruleFor('calf_stretch')! as HoldRule;
    final split = {
      Joint.leftHip: const Point(100, 200),
      Joint.leftKnee: const Point(140, 300),
      Joint.leftAnkle: const Point(120, 400),
      Joint.rightHip: const Point(100, 200),
      Joint.rightKnee: const Point(60, 300),
      Joint.rightAnkle: const Point(20, 400),
      Joint.leftShoulder: const Point(120, 60),
    };
    expect(calf.update(split).cue, isNull);
  });
}
