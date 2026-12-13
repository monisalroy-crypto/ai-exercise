import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/stretching.dart';
import 'package:ai_exercise/features/library/exercise_demo.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({
  int age = 35,
  int days = 4,
  Goal goal = Goal.buildStrength,
  bool seated = false,
  Set<String> conditions = const {},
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
  equipment: const {Equipment.dumbbells, Equipment.resistanceBand},
  seatedOnly: seated,
  conditionIds: conditions,
);

void main() {
  test('every routine move is a real exercise', () {
    for (final r in stretchRoutines) {
      for (final chain in r.chains) {
        for (final id in chain) {
          expect(exercisesById.containsKey(id), isTrue, reason: '${r.id} $id');
        }
      }
    }
  });

  test('the new stretches and warm-up moves all have a demo, apart from the side-lying open book', () {
    const added = [
      'arm_circles',
      'leg_swings',
      'hip_circles',
      'trunk_turns',
      'standing_knee_hug',
      'thread_the_needle',
      'lying_figure4_stretch',
      'wall_lean_stretch',
      'upper_back_stretch',
      'wrist_extensor_stretch',
      'sphinx_stretch',
      'kneeling_hip_flexor_stretch',
      'seated_hip_flexor_stretch',
      'standing_side_reach',
      'side_lunge_stretch',
    ];
    for (final id in added) {
      expect(hasDemo(id), isTrue, reason: id);
    }
  });

  test('every routine works for a typical adult', () {
    final suits = suitsPerson(person());
    for (final r in stretchRoutines) {
      expect(routineFits(r, suits), isTrue, reason: r.id);
      final moves = routineFor(r, suits, age: 35);
      expect(moves.every((m) => (m.sets ?? m.exercise.sets) == 1), isTrue, reason: r.id);
    }
  });

  test('seated-only people get chair-only routines, including every routine but the leg one', () {
    final p = person(seated: true);
    final suits = suitsPerson(p);
    final fits = stretchRoutines.where((r) => routineFits(r, suits)).map((r) => r.id).toSet();
    expect(fits, containsAll(['morning', 'desk', 'bedtime', 'before', 'after', 'back_hips', 'neck_shoulders']));
    for (final r in stretchRoutines) {
      for (final m in routineFor(r, suits, age: p.age)) {
        expect(m.exercise.seated, isTrue, reason: '${r.id} ${m.exercise.id}');
      }
    }
  });

  test('children hold stretches for 15 seconds at most', () {
    final p = person(age: 9);
    for (final r in stretchRoutines) {
      for (final m in routineFor(r, suitsPerson(p), age: p.age)) {
        expect(m.seconds ?? 0, lessThanOrEqualTo(15), reason: '${r.id} ${m.exercise.id}');
      }
    }
  });

  test('routines leave out moves a condition rules out', () {
    final p = person(conditions: {'osteoporosis'});
    final suits = suitsPerson(p);
    for (final r in stretchRoutines) {
      for (final m in routineFor(r, suits, age: p.age)) {
        expect(m.exercise.traits.contains(Trait.spinalFlexion), isFalse, reason: '${r.id} ${m.exercise.id}');
      }
    }
  });

  test('warm-up and cool-down match the day: upper body and lower body differ', () {
    final plan = PlanBuilder().build(person(days: 4));
    final upper = plan.days.firstWhere((d) => d.title == 'Upper body');
    final lower = plan.days.firstWhere((d) => d.title == 'Lower body');
    expect(upper.warmUp.first.exercise.id, 'march');
    expect(upper.warmUp.length, greaterThanOrEqualTo(2));
    expect(upper.warmUp.map((x) => x.exercise.id), contains('arm_circles'));
    expect(lower.warmUp.map((x) => x.exercise.id), anyOf(contains('leg_swings'), contains('hip_circles')));
    final upperCool = upper.coolDown.map((x) => x.exercise.id).toSet();
    final lowerCool = lower.coolDown.map((x) => x.exercise.id).toSet();
    expect(upperCool.length, greaterThanOrEqualTo(2));
    expect(lowerCool.length, greaterThanOrEqualTo(2));
    expect(upperCool, isNot(equals(lowerCool)));
    expect(
      lowerCool.intersection({'standing_quad_stretch', 'hamstring_stretch', 'calf_stretch', 'figure4_stretch'}),
      isNotEmpty,
    );
  });

  test('rest days get whole-body stretches; seated plans only chair moves', () {
    for (final seated in [false, true]) {
      final plan = PlanBuilder().build(person(days: 3, seated: seated));
      final rest = plan.days.firstWhere((d) => d.type == DayType.rest);
      expect(rest.coolDown.length, greaterThanOrEqualTo(3));
      if (seated) {
        for (final d in plan.days) {
          for (final x in d.all) {
            expect(x.exercise.seated, isTrue, reason: x.exercise.id);
          }
        }
      }
    }
  });
}
