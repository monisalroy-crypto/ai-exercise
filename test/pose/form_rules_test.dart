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
