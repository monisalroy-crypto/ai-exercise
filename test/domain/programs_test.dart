import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/programs.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({
  int age = 35,
  Set<Equipment> gear = const {Equipment.dumbbells, Equipment.resistanceBand, Equipment.pullUpBar},
  bool seated = false,
  Goal goal = Goal.buildStrength,
}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.male,
  heightCm: 178,
  weightKg: 80,
  goal: goal,
  equipment: gear,
  seatedOnly: seated,
);

void main() {
  test('every program move is a real exercise', () {
    for (final pr in programs) {
      for (final s in pr.sessions) {
        for (final chain in s.chains) {
          for (final id in chain) {
            expect(exercisesById.containsKey(id), isTrue, reason: '${pr.id} $id');
          }
        }
      }
    }
  });

  test('a program sets the days, session names and week', () {
    final ul = programById('upper_lower')!;
    final plan = PlanBuilder().build(person(), program: ul, programWeek: 3);
    final titles = [for (final d in plan.days.where((d) => d.type == DayType.workout)) d.title];
    expect(titles, ['Upper body', 'Lower body', 'Upper body', 'Lower body']);
    expect(
      plan.notes.first.contains('Program: Upper and lower, week 3 of 8') ||
          plan.notes.any((n) => n.contains('week 3 of 8')),
      isTrue,
    );
  });

  test('reps rise every two weeks', () {
    final hs = programById('home_strength')!;
    String firstReps(int week) {
      final plan = PlanBuilder().build(person(), program: hs, programWeek: week);
      return plan.days
          .firstWhere((d) => d.type == DayType.workout)
          .main
          .firstWhere((x) => x.exercise.reps != null)
          .dose;
    }

    expect(firstReps(1), '2 × 10 reps');
    expect(firstReps(2), '2 × 10 reps');
    expect(firstReps(3), '2 × 12 reps');
  });

  test('programs still respect safety: chair program for seated, hard ones not for children', () {
    final seated = person(seated: true, gear: const {Equipment.none});
    expect(programFits(seated, programById('chair')!), isTrue);
    expect(programFits(seated, programById('three_way')!), isFalse);
    final child = person(age: 10, goal: Goal.generalFitness);
    expect(programFits(child, programById('three_way')!), isFalse);
    final plan = PlanBuilder().build(child, program: programById('first_steps')!);
    final ok = suitsPerson(child);
    for (final d in plan.days) {
      for (final x in d.all) {
        expect(ok(x.exercise), isTrue, reason: x.exercise.id);
      }
    }
  });

  test('chair program: three seated sessions that work without equipment', () {
    final chair = programById('chair')!;
    expect(chair.sessions.length, 3);
    final seated = person(seated: true, gear: const {Equipment.none});
    final plan = PlanBuilder().build(seated, program: chair);
    final days = plan.days.where((d) => d.type == DayType.workout).toList();
    expect(days.length, 3);
    for (final d in days) {
      expect(d.main.length, greaterThanOrEqualTo(5), reason: d.title);
      for (final x in d.all) {
        expect(x.exercise.seated, isTrue, reason: x.exercise.id);
      }
    }
  });

  test('program week counts from the start date', () {
    expect(programWeek(DateTime(2026, 12, 7), DateTime(2026, 12, 7)), 1);
    expect(programWeek(DateTime(2026, 12, 7), DateTime(2026, 12, 13, 23)), 1);
    expect(programWeek(DateTime(2026, 12, 7), DateTime(2026, 12, 14)), 2);
  });
}
