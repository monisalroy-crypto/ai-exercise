import 'package:ai_exercise/domain/conditions.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/guidelines.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/programs.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10); // Thursday
  WorkoutLog log(DateTime d, List<String> ids) => WorkoutLog(id: '$d', date: d, exerciseIds: ids);

  test('bone days count days with jumping or heel drops this week', () {
    final logs = [
      log(DateTime(2026, 12, 8), ['heel_thump']),
      log(DateTime(2026, 12, 9), ['squat']),
      log(DateTime(2026, 12, 10), ['small_jumps', 'heel_thump']),
      log(DateTime(2026, 12, 3), ['small_jumps']),
    ];
    expect(boneDaysThisWeek(logs, {'heel_thump', 'small_jumps'}, now: now), 2);
  });

  test('move break days need 6 breaks on the same day', () {
    final breaks = [
      for (var i = 0; i < 6; i++) DateTime(2026, 12, 9, 9 + i),
      for (var i = 0; i < 3; i++) DateTime(2026, 12, 10, 9 + i),
    ];
    expect(moveBreakDaysThisWeek(breaks, now: now), 1);
    expect(moveBreaksToday(breaks, now: DateTime(2026, 12, 10, 18)), 3);
  });

  test('a spinal fracture rules out bone impact moves; osteoporosis allows heel drops', () {
    Profile p(Set<String> c) => Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'g',
      name: 'G',
      age: 70,
      sex: Sex.female,
      heightCm: 155,
      weightKg: 58,
      goal: Goal.generalFitness,
      conditionIds: c,
    );
    expect(conditionById('spine_fracture')!.avoid, contains(Trait.boneImpact));
    final bone = programById('bone_builder')!;
    List<String> ids(Profile x) => [
      for (final d in PlanBuilder().build(x, program: bone).days)
        for (final e in d.all) e.exercise.id,
    ];
    expect(ids(p({'osteoporosis'})), contains('heel_thump'));
    expect(ids(p({'osteoporosis', 'spine_fracture'})), isNot(contains('heel_thump')));
  });

  test('every new program only uses exercises that exist', () {
    for (final id in [
      'bone_builder',
      'tendon_achilles',
      'tendon_knee',
      'tendon_elbow',
      'tendon_shoulder',
      'tendon_hip',
      'blood_pressure',
      'after_cancer',
    ]) {
      final prog = programById(id)!;
      for (final s in prog.sessions) {
        for (final chain in s.chains) {
          for (final e in chain) {
            expect(exercisesById.containsKey(e), isTrue, reason: '$id uses $e');
          }
        }
      }
    }
  });
}
