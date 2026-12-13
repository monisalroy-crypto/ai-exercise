import 'dart:math' as math;

import 'package:ai_exercise/domain/kids_games.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/week_story.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:ai_exercise/pose/rep_replay.dart';
import 'package:flutter_test/flutter_test.dart';

Skeleton arms(double leftDeg, double rightDeg, {double shift = 0}) {
  Point arm(double sx, double deg, double side) {
    final r = deg * 3.14159265 / 180;
    return Point(sx + side * 0.2 * _sin(r), 0.3 + 0.2 * _cos(r));
  }

  return {
    Joint.leftShoulder: Point(0.45 + shift, 0.3),
    Joint.rightShoulder: Point(0.55 + shift, 0.3),
    Joint.leftHip: Point(0.46 + shift, 0.6),
    Joint.rightHip: Point(0.54 + shift, 0.6),
    Joint.leftWrist: arm(0.45 + shift, leftDeg, -1),
    Joint.rightWrist: arm(0.55 + shift, rightDeg, 1),
  };
}

double _sin(double r) => math.sin(r);
double _cos(double r) => math.cos(r);

void main() {
  group('rep replay', () {
    test('keeps clips per rep and picks the one with most cues', () {
      final r = RepRecorder(keep: 2);
      final t = DateTime(2026);
      for (var rep = 1; rep <= 3; rep++) {
        for (var i = 0; i < 5; i++) {
          r.add(arms(10, 10), t.add(Duration(milliseconds: i * 100)), cue: rep == 2 && i < 2 ? 'Knees out' : null);
        }
        r.repDone(rep);
      }
      expect(r.clips.map((c) => c.number), [2, 3]);
      expect(r.worst?.number, 2);
      expect(frameAt(r.clips.first, 250), isNotEmpty);
    });

    test('a rep with too few frames is skipped', () {
      final r = RepRecorder()..add(arms(10, 10), DateTime(2026));
      r.repDone(1);
      expect(r.clips, isEmpty);
    });
  });

  group('camera games', () {
    test('normalise scales and mirrors', () {
      final s = normalise({Joint.nose: const Point(100, 50)}, 400, 200, mirror: true);
      expect(s[Joint.nose]!.x, closeTo(0.75, 1e-9));
      expect(s[Joint.nose]!.y, closeTo(0.25, 1e-9));
    });

    test('a hand on a bubble pops it', () {
      final g = BubbleGame(seed: 1);
      g.step(const {}, 1.3);
      expect(g.bubbles, hasLength(1));
      final b = g.bubbles.first;
      final n = g.step({Joint.rightWrist: Point(b.x, b.y)}, 0.01);
      expect(n, 1);
      expect(g.popped, 1);
      expect(g.bubbles, isEmpty);
    });

    test('a tap on a bubble pops it, a tap on empty space does not', () {
      final g = BubbleGame(seed: 4);
      g.step(const {}, 1.3);
      final b = g.bubbles.first;
      expect(g.tapAt(0.0, 0.0), isFalse);
      expect(g.tapAt(b.x, b.y), isTrue);
      expect(g.popped, 1);
      expect(g.bubbles, isEmpty);
    });

    test('freeze dance: still scores a statue, moving is a wobble', () {
      final g = FreezeGame(seed: 2);
      FreezePhase? p;
      while (p != FreezePhase.freeze) {
        p = g.step(arms(10, 10), 0.1);
      }
      while (g.phase == FreezePhase.freeze) {
        g.step(arms(10, 10), 0.1);
      }
      expect(g.statues, 1);
      while (g.phase == FreezePhase.dance) {
        g.step(arms(10, 10), 0.1);
      }
      var flip = false;
      while (g.phase == FreezePhase.freeze) {
        flip = !flip;
        g.step(arms(10, 10, shift: flip ? 0.1 : 0), 0.1);
      }
      expect(g.wobbles, 1);
    });

    test('arm angles match shapes', () {
      expect(armRaise(arms(90, 175), left: true), closeTo(90, 3));
      expect(armRaise(arms(90, 175), left: false), closeTo(175, 3));
      expect(matchesShape(arms(90, 90), shapes[1]), isTrue);
      expect(matchesShape(arms(10, 10), shapes[1]), isFalse);
    });

    test('holding the shape for a second scores and moves on', () {
      final g = MirrorGame(seed: 3);
      final first = g.shape;
      var done = false;
      for (var i = 0; i < 12 && !done; i++) {
        done = g.step(arms(first.left, first.right), 0.1);
      }
      expect(done, isTrue);
      expect(g.matched, 1);
      expect(g.shape, isNot(same(first)));
    });
  });

  group('week in plain words', () {
    final now = DateTime(2026, 12, 13, 12);
    final profile = Profile(
      id: 'p',
      name: 'Sam',
      age: 40,
      sex: Sex.other,
      heightCm: 170,
      weightKg: 70,
      goal: Goal.generalFitness,
    );

    test('facts count this week and last week', () {
      final f = weekFacts(
        profile: profile,
        logs: [
          WorkoutLog(id: '1', date: now.subtract(const Duration(days: 1)), exerciseIds: const [], minutes: 20),
          WorkoutLog(id: '2', date: now.subtract(const Duration(days: 3)), exerciseIds: const [], minutes: 15),
          WorkoutLog(id: '3', date: now.subtract(const Duration(days: 9)), exerciseIds: const [], minutes: 15),
        ],
        pain: [PainCheck(date: now, level: 4)],
        wins: [RealWin(id: 'w', date: now, text: 'Carried the shopping')],
        now: now,
      );
      expect(f.workouts, 2);
      expect(f.minutes, 35);
      expect(f.lastWeekWorkouts, 1);
      expect(f.highestPain, 4);
      expect(f.lines.first, '2 workouts of 3 planned, 35 minutes in total.');
      expect(weekPrompt(f), contains('Do not add numbers'));
      expect(weekPrompt(f), isNot(contains('Sam')));
    });

    test('model answers with new numbers or too long are rejected', () {
      final f = weekFacts(profile: profile, logs: const [], pain: const [], wins: const [], now: now);
      expect(checkStory('Lovely week, keep going!', f), isNotNull);
      expect(checkStory('You did 5 workouts!', f), isNull);
      expect(checkStory('', f), isNull);
      expect(checkStory('a' * 800, f), isNull);
    });
  });
}
