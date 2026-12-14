import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/programs.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/stretching.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(Set<String> conditions) => Profile(
  id: 'm',
  name: 'M',
  age: 31,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 68,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
  conditionIds: conditions,
);

Program _prog(String id) => programs.firstWhere((p) => p.id == id);

void main() {
  test('the pregnancy programme fits a pregnant person and keeps out lying on the back and jumping', () {
    final p = _p({'pregnancy'});
    expect(programFits(p, _prog('pregnancy')), isTrue);
    final plan = PlanBuilder().build(p, program: _prog('pregnancy'));
    final moves = [for (final d in plan.days) ...d.main];
    expect(moves.map((m) => m.exercise.id), contains('pelvic_floor_slow'));
    for (final m in moves) {
      expect(m.exercise.traits.contains(Trait.lyingOnBack), isFalse, reason: m.exercise.id);
      expect(m.exercise.traits.contains(Trait.highImpact), isFalse, reason: m.exercise.id);
    }
  });

  test('both after-birth programmes fit someone who had a baby, with no high-impact moves', () {
    final p = _p({'postpartum'});
    for (final id in ['after_birth_early', 'after_birth_strength']) {
      expect(programFits(p, _prog(id)), isTrue, reason: id);
      final plan = PlanBuilder().build(p, program: _prog(id));
      final moves = [for (final d in plan.days) ...d.main];
      expect(moves.map((m) => m.exercise.id), contains('pelvic_floor_quick'), reason: id);
      expect(moves.any((m) => m.exercise.traits.contains(Trait.highImpact)), isFalse, reason: id);
    }
  });

  test('the pelvic floor routine has long and quick squeezes', () {
    final r = stretchRoutines.firstWhere((r) => r.id == 'pelvic_floor');
    expect(r.chains.expand((c) => c), containsAll(['pelvic_floor_slow', 'pelvic_floor_quick']));
  });
}
