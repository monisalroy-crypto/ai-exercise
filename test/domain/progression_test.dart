import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/progression.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10);
  WorkoutLog log(int daysAgo, int? rpe, {bool lighter = false}) => WorkoutLog(
    id: '$daysAgo',
    date: now.subtract(Duration(days: daysAgo)),
    exerciseIds: const ['squat'],
    rpe: rpe,
    lighter: lighter,
  );

  test('steps up after 3 easy sessions, down after two "too hard"', () {
    expect(progressFor([], now: now), Progress.same);
    expect(progressFor([log(1, 2), log(3, 1), log(5, 2)], now: now), Progress.harder);
    expect(progressFor([log(1, 2), log(3, 1), log(5, 2, lighter: true)], now: now), Progress.same);
    expect(progressFor([log(1, 5), log(3, 5)], now: now), Progress.easier);
    expect(progressFor([log(1, 2), log(3, 2), log(5, 2), log(6, 5)], now: now), Progress.same);
    expect(progressFor([log(20, 1), log(21, 1), log(22, 1)], now: now), Progress.same);
  });

  test('harder plan adds about 15% reps, never for gentle plans', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'A',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.generalFitness,
    );
    final base = PlanBuilder().build(p).days.firstWhere((d) => d.main.isNotEmpty).main.first;
    final up = PlanBuilder().build(p, progress: Progress.harder).days.firstWhere((d) => d.main.isNotEmpty).main.first;
    final baseAmount = base.reps ?? base.exercise.reps ?? base.seconds ?? base.exercise.seconds!;
    final upAmount = up.reps ?? up.seconds!;
    expect(upAmount, greaterThan(baseAmount));
    final gentle = PlanBuilder().build(p.copyWith(safeMode: true), progress: Progress.harder);
    expect(gentle.notes.any((n) => n.startsWith('Stepping up')), isFalse);
  });

  test('power cue is for adults without heart, bone or pregnancy conditions, on rep-based strength moves', () {
    Profile who({int age = 40, Set<String> c = const {}}) => Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'A',
      age: age,
      sex: Sex.female,
      heightCm: 165,
      weightKg: 65,
      goal: Goal.generalFitness,
      conditionIds: c,
    );
    expect(powerAllowedFor(who()), isTrue);
    expect(powerAllowedFor(who(age: 16)), isFalse);
    expect(powerAllowedFor(who(c: {'heart'})), isFalse);
    expect(powerAllowedFor(who(c: {'osteoporosis'})), isFalse);
    expect(powerAllowedFor(who(c: {'pregnancy'})), isFalse);
    expect(powerSuits(exercisesById['squat']!), isTrue);
    expect(powerSuits(exercisesById['plank']!), isFalse);
  });
}
