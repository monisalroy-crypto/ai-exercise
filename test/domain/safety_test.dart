import 'package:ai_exercise/domain/conditions.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PainCheck pc(int l, {PainKind k = PainKind.ache, bool worse = false, int daysAgo = 0}) => PainCheck(
    date: DateTime(2026, 12, 6).subtract(Duration(days: daysAgo)),
    level: l,
    kind: k,
    worseNextMorning: worse,
  );

  test('traffic-light pain rule', () {
    expect(adviseFor(pc(2)), PainAdvice.fine);
    expect(adviseFor(pc(5)), PainAdvice.okIfSettles);
    expect(adviseFor(pc(6)), PainAdvice.easier);
    expect(adviseFor(pc(3, worse: true)), PainAdvice.easier);
    expect(adviseFor(pc(1, k: PainKind.sharp)), PainAdvice.stopAndCheck);
  });

  test('recent pain window', () {
    final now = DateTime(2026, 12, 6, 12);
    expect(recentPainNeedsEasier([pc(7, daysAgo: 1)], now: now), isTrue);
    expect(recentPainNeedsEasier([pc(7, daysAgo: 5)], now: now), isFalse);
    expect(recentPainNeedsEasier([pc(3)], now: now), isFalse);
  });

  test('support resources for low mood', () {
    expect(showSupport([Mood.veryLow]), isTrue);
    expect(showSupport([Mood.low, Mood.low]), isFalse);
    expect(showSupport([Mood.low, Mood.low, Mood.low]), isTrue);
    expect(showSupport([Mood.low, Mood.great, Mood.low]), isFalse);
  });

  test('fall risk', () {
    expect(atFallRisk({}), isFalse);
    expect(atFallRisk({'worry': true}), isTrue);
  });

  test('action plan sentence', () {
    const a = ActionPlan(
      when: 'Tuesday 7am',
      where: 'living room',
      anchor: 'coffee',
      backup: 'do the 10-minute chair routine',
    );
    expect(
      a.sentence,
      "I'll exercise Tuesday 7am, in the living room, after coffee. If that doesn't work, do the 10-minute chair routine.",
    );
  });

  test('very high blood pressure in the last 2 days pauses hard exercise', () {
    final now = DateTime(2026, 12, 12, 9);
    Measurement m(String name, double v, int hoursAgo) => Measurement(
      id: '$name$hoursAgo',
      date: now.subtract(Duration(hours: hoursAgo)),
      name: name,
      value: v,
      unit: 'mmHg',
    );
    const top = 'Blood pressure, top number';
    const bottom = 'Blood pressure, bottom number';
    expect(bloodPressureTooHigh([m(top, 185, 2)], now), isTrue);
    expect(bloodPressureTooHigh([m(bottom, 112, 2)], now), isTrue);
    expect(bloodPressureTooHigh([m(top, 150, 2)], now), isFalse);
    // A lower reading after the high one lifts the pause.
    expect(bloodPressureTooHigh([m(top, 185, 20), m(top, 140, 1)], now), isFalse);
    // Old readings don't count.
    expect(bloodPressureTooHigh([m(top, 190, 72)], now), isFalse);
  });

  test('back-pain emergency signs are in the stop list and the sharp-pain advice', () {
    expect(warningSigns.any((s) => s.contains('peeing or pooing')), isTrue);
    expect(painMessage(PainAdvice.stopAndCheck), contains('emergency department'));
  });

  test('new conditions: surgery, after birth, blood thinners, low-sugar medicine', () {
    for (final id in ['recent_surgery', 'postpartum', 'blood_thinner', 'low_sugar_medicine']) {
      expect(conditionById(id)?.strict, isTrue, reason: id);
      expect(conditionById(id)?.note, isNotNull, reason: id);
    }
    Profile who(String c) => Profile(
      id: 'a',
      name: 'A',
      age: 32,
      sex: Sex.female,
      heightCm: 165,
      weightKg: 62,
      goal: Goal.generalFitness,
      conditionIds: {c},
      safetyAnswers: healthCheckAllNo,
    );
    final afterBirth = suitsPrescribed(who('postpartum'));
    expect(exerciseLibrary.where((e) => e.traits.contains(Trait.spinalFlexion)).any(afterBirth), isFalse);
    final surgery = PlanBuilder().build(who('recent_surgery'));
    expect(surgery.gentleOnly, isTrue);
    final thinner = suitsPrescribed(who('blood_thinner'));
    expect(exerciseLibrary.where((e) => e.traits.contains(Trait.highImpact)).any(thinner), isFalse);
  });
}
