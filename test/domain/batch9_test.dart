import 'package:ai_exercise/core/walk_beat.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/programs.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/stretching.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(int age) => Profile(
  id: 'g',
  name: 'G',
  age: age,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 62,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
);

void main() {
  test('walking beat: 100 steps a minute is a click every 600 ms, and every choice is in the safe range', () {
    expect(beatIntervalMs(100), 600);
    expect(beatIntervalMs(120), 500);
    for (final b in walkBeatChoices) {
      expect(beatIntervalMs(b), inInclusiveRange(300, 1500));
    }
  });

  test('think and balance fits a 72-year-old and uses the dual-task moves', () {
    final prog = programs.firstWhere((p) => p.id == 'think_and_balance');
    final p = _p(72);
    expect(programFits(p, prog), isTrue);
    final plan = PlanBuilder().build(p, program: prog);
    final ids = {for (final d in plan.days) ...d.main.map((m) => m.exercise.id)};
    expect(ids, containsAll(['dual_stand_count', 'dual_march_names', 'dual_heel_toe_months']));
  });

  test('moves in bed are all lying or seated moves that exist', () {
    final r = stretchRoutines.firstWhere((r) => r.id == 'in_bed');
    final ids = r.chains.expand((c) => c).toList();
    expect(ids, containsAll(['bed_glute_squeeze', 'bed_arm_raise']));
    for (final id in ids) {
      final e = exercisesById[id]!;
      expect(e.traits.contains(Trait.lyingOnBack) || e.seated, isTrue, reason: id);
      expect(e.traits.contains(Trait.highImpact), isFalse, reason: id);
    }
  });
}
