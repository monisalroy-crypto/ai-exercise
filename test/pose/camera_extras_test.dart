import 'dart:math' as math;

import 'package:ai_exercise/pose/camera_setup.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:ai_exercise/pose/recognize.dart';
import 'package:flutter_test/flutter_test.dart';

import 'form_rules_test.dart' show squatPose;

void feedFor(FormRule r, Skeleton s, {int frames = 4, double dt = 1 / 15}) {
  for (var i = 0; i < frames; i++) {
    r.update(s, dtSeconds: dt);
  }
}

Point _at(Point from, double len, double degFromDown) {
  final t = degFromDown * math.pi / 180;
  return Point(from.x + len * math.sin(t), from.y + len * math.cos(t));
}

/// Standing, facing the camera, both sides visible. [arm] = degrees the arms are raised out to the side
/// (0 = down, 90 = shoulder height), [feet] = how far apart the ankles are, [elbow] bend (180 = straight).
Skeleton facingPose({double arm = 0, double feet = 40, double kneeBend = 0}) {
  const ls = Point(150, 200), rs = Point(250, 200), lh = Point(165, 340), rh = Point(235, 340);
  final lw = _at(ls, 130, -arm), rw = _at(rs, 130, arm);
  final le = _at(ls, 65, -arm), re = _at(rs, 65, arm);
  final lk = Point(200 - feet / 2 - kneeBend, 440), rk = Point(200 + feet / 2 + kneeBend, 440);
  final la = Point(200 - feet / 2, 540), ra = Point(200 + feet / 2, 540);
  return {
    Joint.nose: const Point(200, 150),
    Joint.leftShoulder: ls,
    Joint.rightShoulder: rs,
    Joint.leftElbow: le,
    Joint.rightElbow: re,
    Joint.leftWrist: lw,
    Joint.rightWrist: rw,
    Joint.leftHip: lh,
    Joint.rightHip: rh,
    Joint.leftKnee: lk,
    Joint.rightKnee: rk,
    Joint.leftAnkle: la,
    Joint.rightAnkle: ra,
  };
}

void main() {
  group('personal range', () {
    test('a smaller range makes reps count, never a bigger ask', () {
      final c = RangeCalibration(low: 125, high: 170, date: DateTime(2026, 12, 1));
      final t = personalThresholds(100, 160, c);
      expect(t.personal, isTrue);
      expect(t.down, greaterThan(100));
      expect(t.down, lessThan(t.up));
      expect(t.up, lessThanOrEqualTo(160));

      // Someone who already goes deeper than standard keeps the standard thresholds.
      final deep = personalThresholds(100, 160, RangeCalibration(low: 60, high: 178, date: DateTime(2026)));
      expect(deep.down, 100);
      expect(deep.up, 160);
      expect(deep.personal, isFalse);
    });

    test('range wholly below the standard one still gives working thresholds', () {
      final t = personalThresholds(100, 160, RangeCalibration(low: 40, high: 90, date: DateTime(2026)));
      expect(t.down, lessThan(t.up));
      expect(t.up, lessThan(90));
    });

    test('too small a range is ignored', () {
      final t = personalThresholds(100, 160, RangeCalibration(low: 150, high: 160, date: DateTime(2026)));
      expect(t.personal, isFalse);
      expect(RangeCalibration.fromJson({'low': 150, 'high': 160, 'date': '2026-12-01'}), isNull);
    });

    test('shallow squats count once the personal range is set', () {
      final plain = SquatRule();
      for (var i = 0; i < 3; i++) {
        feedFor(plain, squatPose(175));
        feedFor(plain, squatPose(125));
      }
      feedFor(plain, squatPose(175));
      expect(plain.reps, 0);

      final rec = RangeRecorder(SquatRule());
      for (var i = 0; i < 3; i++) {
        for (var a = 175.0; a >= 120; a -= 5) {
          rec.add(squatPose(a));
        }
        for (var a = 120.0; a <= 175; a += 5) {
          rec.add(squatPose(a));
        }
      }
      final c = rec.result(DateTime(2026, 12, 13));
      expect(c, isNotNull);
      expect(c!.low, lessThan(130));

      final mine = SquatRule()..calibration = c;
      expect(mine.usingPersonalRange, isTrue);
      for (var i = 0; i < 3; i++) {
        feedFor(mine, squatPose(175));
        feedFor(mine, squatPose(122));
      }
      feedFor(mine, squatPose(175));
      expect(mine.reps, 3);
    });

    test('standing still is not a range', () {
      final rec = RangeRecorder(SquatRule());
      for (var i = 0; i < 60; i++) {
        rec.add(squatPose(172));
      }
      expect(rec.result(DateTime(2026)), isNull);
    });

    test('json round trip', () {
      final c = RangeCalibration(low: 90, high: 170, date: DateTime(2026, 12, 13));
      final back = RangeCalibration.fromJson(c.toJson())!;
      expect(back.low, 90);
      expect(back.high, 170);
      expect(back.date, DateTime(2026, 12, 13));
    });
  });

  group('tempo', () {
    test('rushed reps get a slow down cue, steady ones do not', () {
      final r = SquatRule()..tempo = Tempo.steady;
      feedFor(r, squatPose(175));
      feedFor(r, squatPose(85), frames: 8, dt: 0.05);
      FormFeedback? fb;
      for (var i = 0; i < 4; i++) {
        fb = r.update(squatPose(175), dtSeconds: 0.05);
        if (fb.repJustCompleted) break;
      }
      expect(fb!.repJustCompleted, isTrue);
      expect(fb.cue, contains('Slow down'));
      expect(r.lastRepSeconds, lessThan(2));

      final slow = SquatRule()..tempo = Tempo.steady;
      feedFor(slow, squatPose(175));
      feedFor(slow, squatPose(85), frames: 20, dt: 0.1);
      for (var i = 0; i < 4; i++) {
        fb = slow.update(squatPose(175), dtSeconds: 0.1);
        if (fb.repJustCompleted) break;
      }
      expect(fb!.repJustCompleted, isTrue);
      expect(fb.cue, isNull);
      expect(fb.repSeconds, greaterThanOrEqualTo(2));
    });

    test('tempo off and quick moves never nag', () {
      final r = SquatRule()..tempo = Tempo.off;
      feedFor(r, squatPose(175));
      feedFor(r, squatPose(85), frames: 8);
      FormFeedback? fb;
      for (var i = 0; i < 4; i++) {
        fb = r.update(squatPose(175));
        if (fb.repJustCompleted) break;
      }
      expect(fb!.cue, isNull);
      expect(JumpingJackRule().checksTempo, isFalse);
      expect(ruleFor('march')!.checksTempo, isFalse);
      expect(ruleFor('squat')!.checksTempo, isTrue);
    });
  });

  group('setup guide', () {
    test('a well framed side-on squatter passes', () {
      final items = checkSetup(squatPose(175), SquatRule(), width: 200, height: 450);
      expect(items.map((i) => i.label), containsAll(['Body in view', 'Distance', 'Light', 'Turned side-on']));
      expect(setupReady(items), isTrue, reason: items.where((i) => !i.ok).map((i) => i.fix).join(', '));
    });

    test('too far, too close, cut off and dim are flagged', () {
      final far = checkSetup(squatPose(175), SquatRule(), width: 2000, height: 3000);
      expect(far.firstWhere((i) => i.label == 'Distance').fix, 'Come a little closer');

      final close = checkSetup(squatPose(175), SquatRule(), width: 120, height: 330);
      expect(close.firstWhere((i) => i.label == 'Distance').ok, isFalse);

      final cut = Map.of(squatPose(175))..remove(Joint.leftAnkle);
      final items = checkSetup(cut, SquatRule(), width: 200, height: 450);
      expect(items.first.ok, isFalse);
      expect(items.first.fix, contains('your feet'));

      final dim = {for (final e in squatPose(175).entries) e.key: Point(e.value.x, e.value.y, 0.6)};
      expect(checkSetup(dim, SquatRule(), width: 200, height: 450).firstWhere((i) => i.label == 'Light').ok, isFalse);
    });

    test('facing the camera when side-on is wanted is flagged, and the other way round', () {
      final facing = facingPose();
      final squat = checkSetup(facing, SquatRule(), width: 400, height: 700);
      expect(squat.firstWhere((i) => i.label == 'Turned side-on').ok, isFalse);
      final jacks = checkSetup(facing, JumpingJackRule(), width: 400, height: 700);
      expect(jacks.firstWhere((i) => i.label == 'Facing the camera').ok, isTrue);
    });
  });

  group('recognition', () {
    String? watch(List<Skeleton> cycle, {int repeats = 8}) {
      final r = ExerciseRecognizer();
      for (var i = 0; i < repeats; i++) {
        for (final f in cycle) {
          r.add(f);
        }
      }
      return r.guess;
    }

    test('squats are recognised', () {
      final cycle = [
        for (var a = 175.0; a >= 85; a -= 10) squatPose(a),
        for (var a = 85.0; a <= 175; a += 10) squatPose(a),
      ];
      expect(watch(cycle), 'squat');
    });

    test('side arm raises and jumping jacks are told apart', () {
      final raise = [
        for (var a = 0.0; a <= 90; a += 10) facingPose(arm: a),
        for (var a = 90.0; a >= 0; a -= 10) facingPose(arm: a),
      ];
      expect(watch(raise), 'lateral_raise');
      final jacks = [
        for (var a = 0.0; a <= 160; a += 20) facingPose(arm: a, feet: 40 + a / 2),
        for (var a = 160.0; a >= 0; a -= 20) facingPose(arm: a, feet: 40 + a / 2),
      ];
      expect(watch(jacks), 'jumping_jacks');
    });

    test('standing still gives no guess', () {
      expect(watch([facingPose(), facingPose()], repeats: 40), isNull);
    });

    test('every recognisable move has a rule', () {
      for (final id in recognizableMoves.keys) {
        expect(ruleFor(id), isNotNull, reason: id);
      }
    });
  });
}
