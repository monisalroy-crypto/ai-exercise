import 'package:ai_exercise/domain/cardio.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p({int age = 35, Set<String> conditions = const {}, bool seated = false, bool safe = false}) => Profile(
  id: 'p',
  name: 'T',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 65,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
  conditionIds: conditions,
  seatedOnly: seated,
  safeMode: safe,
);

void main() {
  test('every plan has 3 sessions a week, sensible lengths and parts', () {
    for (final plan in cardioPlans) {
      expect(plan.weeks, isNotEmpty, reason: plan.id);
      for (final w in plan.weeks) {
        expect(w, hasLength(3), reason: plan.id);
        for (final s in w) {
          expect(s.parts, isNotEmpty);
          expect(s.parts.every((p) => p.seconds > 0), isTrue, reason: '${plan.id} ${s.title}');
          expect(s.minutes, inInclusiveRange(5, 75), reason: '${plan.id} ${s.title}');
        }
      }
    }
  });

  test('5K plan builds gradually to 30 minutes of running', () {
    final plan = cardioPlanById('run_5k')!;
    int runSeconds(CardioSession s) => s.parts.where((p) => p.hard).fold(0, (a, p) => a + p.seconds);
    final firsts = [for (final w in plan.weeks) runSeconds(w.first)];
    for (var i = 1; i < firsts.length; i++) {
      // Never more than about 40% more running than the week before.
      expect(firsts[i], lessThanOrEqualTo((firsts[i - 1] * 1.4).ceil() + 60), reason: 'week ${i + 1}');
    }
    expect(runSeconds(plan.weeks.last.last), 30 * 60);
  });

  test('running follows the safety rules; walking suits nearly everyone', () {
    final run = cardioPlanById('run_5k')!;
    final walk = cardioPlanById('walk_30')!;
    expect(cardioPlanSuits(run, _p()), isTrue);
    expect(cardioPlanSuits(run, _p(age: 70)), isFalse);
    expect(cardioPlanSuits(run, _p(age: 11)), isFalse);
    expect(cardioPlanSuits(run, _p(safe: true)), isFalse);
    expect(cardioPlanSuits(walk, _p(age: 80)), isTrue);
    expect(cardioPlanSuits(walk, _p(seated: true)), isFalse);
    expect(cardioPlanSuits(cardioPlanById('chair_cardio')!, _p(seated: true)), isTrue);
    expect(cardioPlanSuits(run, _p(), pacing: true), isFalse);
    expect(cardioPlanSuits(cardioPlanById('run_10k')!, _p(age: 15)), isFalse);
  });

  test('pacing caps a session and keeps the warm-up', () {
    final s = cardioPlanById('walk_30')!.weeks.last.first;
    final c = capSession(s, 15);
    expect(c.minutes, lessThanOrEqualTo(15));
    expect(c.parts.first.label, s.parts.first.label);
  });

  test('progress: next session, mark done, repeat a week, survives save', () {
    final plan = cardioPlanById('walk_30')!;
    var p = const CardioProgress(planId: 'walk_30');
    expect(p.next(plan), (1, 1));
    p = p.markDone(1, 1).markDone(1, 2).markDone(1, 3).markDone(2, 1);
    expect(p.next(plan), (2, 2));
    p = p.repeatWeek(2);
    expect(p.next(plan), (2, 1));
    expect(CardioProgress.fromJson(p.toJson())!.done, p.done);
    expect(CardioProgress.fromJson({'planId': 'nope'}), isNull);
  });

  group('distance', () {
    final t0 = DateTime(2026, 12, 13, 8);
    test('adds real movement, skips jumps, wobble and poor fixes', () {
      final d = DistanceTracker();
      d.add(51.5, -0.12, accuracyM: 5, at: t0);
      // about 111 m north in 60 s: walking
      d.add(51.501, -0.12, accuracyM: 5, at: t0.add(const Duration(seconds: 60)));
      expect(d.meters, closeTo(111, 2));
      // 11 km jump in 5 s: ignored
      d.add(51.6, -0.12, accuracyM: 5, at: t0.add(const Duration(seconds: 65)));
      expect(d.meters, closeTo(111, 2));
      // poor accuracy: ignored
      d.add(51.502, -0.12, accuracyM: 80, at: t0.add(const Duration(seconds: 120)));
      expect(d.meters, closeTo(111, 2));
      d.add(51.502, -0.12, accuracyM: 5, at: t0.add(const Duration(seconds: 120)));
      expect(d.meters, closeTo(222, 3));
    });
    test('pace text', () {
      expect(paceText(5000, const Duration(minutes: 30)), '6:00 per km');
      expect(paceText(50, const Duration(minutes: 1)), isNull);
      expect(distanceText(1609.344, miles: true), '1.00 miles');
    });
  });
}
