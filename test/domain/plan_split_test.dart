import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/muscles.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({
  int age = 35,
  int days = 4,
  Goal goal = Goal.buildStrength,
  Set<Equipment> gear = const {Equipment.dumbbells, Equipment.resistanceBand},
  bool seated = false,
}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 65,
  goal: goal,
  daysPerWeek: days,
  equipment: gear,
  seatedOnly: seated,
);

void main() {
  test('1 to 3 days a week: full-body sessions', () {
    for (final d in [1, 2, 3]) {
      final plan = PlanBuilder().build(person(days: d));
      expect(plan.days.where((x) => x.type == DayType.workout).every((x) => x.title == 'Workout'), isTrue);
    }
  });

  test('4 days: upper and lower body alternate', () {
    final plan = PlanBuilder().build(person(days: 4));
    final titles = [for (final d in plan.days.where((x) => x.type == DayType.workout)) d.title];
    expect(titles, ['Upper body', 'Lower body', 'Upper body', 'Lower body']);
    final upper = plan.days.firstWhere((d) => d.title == 'Upper body');
    final lower = plan.days.firstWhere((d) => d.title == 'Lower body');
    Set<MuscleGroup> worked(PlanDay d) => {for (final x in d.main) ...?musclesFor[x.exercise.id]};
    expect(worked(upper), containsAll([MuscleGroup.chest, MuscleGroup.back, MuscleGroup.shoulders]));
    expect(worked(lower), containsAll([MuscleGroup.legs, MuscleGroup.glutes]));
    expect(worked(upper).contains(MuscleGroup.legs), isFalse);
  });

  test('5 or 6 days: chest/shoulders, legs, back/arms; never the same session two days running', () {
    for (final d in [5, 6]) {
      final plan = PlanBuilder().build(person(days: d));
      final titles = {for (final x in plan.days.where((x) => x.type == DayType.workout)) x.title};
      expect(titles, {'Chest, shoulders and triceps', 'Legs and glutes', 'Back, core and arms'});
      for (var i = 0; i < 6; i++) {
        final a = plan.days[i], b = plan.days[i + 1];
        if (a.type == DayType.workout && b.type == DayType.workout) expect(a.title == b.title, isFalse);
      }
    }
  });

  test('no equipment still gets a split if each day has enough to do', () {
    final plan = PlanBuilder().build(person(days: 4, gear: const {Equipment.none}));
    for (final d in plan.days.where((x) => x.type == DayType.workout)) {
      expect(d.main.length, greaterThanOrEqualTo(4), reason: d.title);
    }
  });

  test('seated, children and seniors keep simple full-body plans', () {
    for (final p in [person(seated: true, days: 5), person(age: 10, days: 5), person(age: 70, days: 5)]) {
      final plan = PlanBuilder().build(p);
      expect(
        plan.days.where((x) => x.type == DayType.workout).every((x) => x.title.contains('orkout')),
        isTrue,
        reason: '${p.age} ${p.seatedOnly}',
      );
    }
  });
}
