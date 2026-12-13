import 'package:ai_exercise/domain/conditions.dart';
import 'package:ai_exercise/domain/fasting.dart';
import 'package:ai_exercise/domain/lessons.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/programs.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/stretching.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({int age = 40, Set<String> conds = const {}, Set<Equipment> gear = const {Equipment.none}}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 70,
  goal: Goal.generalFitness,
  equipment: gear,
  conditionIds: conds,
);

void main() {
  test('wheelchair users get a seated plan, including the wheelchair program', () {
    final p = person(conds: {'wheelchair_user'}, gear: {Equipment.resistanceBand, Equipment.dumbbells});
    expect(p.sitsOnly, isTrue);
    for (final prog in [null, programById('wheelchair')]) {
      final plan = PlanBuilder().build(p, program: prog);
      final all = [for (final d in plan.days) ...d.all];
      expect(all, isNotEmpty);
      for (final x in all) {
        expect(x.exercise.seated, isTrue, reason: x.exercise.id);
      }
    }
    final plan = PlanBuilder().build(p, program: programById('wheelchair'));
    final ids = {
      for (final d in plan.days)
        for (final x in d.all) x.exercise.id,
    };
    expect(ids, containsAll(['wheelchair_push', 'pressure_relief', 'seated_band_external_rotation']));
    expect(plan.notes.any((n) => n.startsWith('Wheelchair plan')), isTrue);
  });

  test('new programs build for a typical person and respect strict conditions', () {
    for (final id in ['joint_care', 'steady_sugar', 'easier_breathing', 'prehab', 'balance_12']) {
      final plan = PlanBuilder().build(person(age: 68), program: programById(id));
      expect([for (final d in plan.days) ...d.main], isNotEmpty, reason: id);
    }
    final lung = person(conds: {'lung_condition'});
    final plan = PlanBuilder().build(lung, program: programById('steady_sugar'));
    for (final x in [for (final d in plan.days) ...d.all]) {
      expect(x.exercise.traits.contains(Trait.highIntensity), isFalse, reason: x.exercise.id);
    }
    expect(conditionById('lung_condition')!.strict, isTrue);
  });

  test('sport warm-up: teens get the full version, young children an easier one', () {
    final r = stretchRoutineById('sport_warmup')!;
    final teen = person(age: 15);
    final kid = person(age: 8);
    final teenIds = routineFor(r, suitsPerson(teen), age: 15).map((x) => x.exercise.id).toList();
    final kidIds = routineFor(r, suitsPerson(kid), age: 8).map((x) => x.exercise.id).toList();
    expect(teenIds, containsAll(['nordic_hamstring', 'squat_jump', 'plant_and_cut']));
    expect(kidIds, isNot(contains('nordic_hamstring')));
    expect(kidIds, isNot(contains('squat_jump')));
    // Knee pain: no jumping or cutting.
    final sore = routineFor(r, suitsPerson(person(age: 15, conds: {'knee_pain'})), age: 15).map((x) => x.exercise.id);
    expect(sore, isNot(contains('squat_jump')));
    expect(sore, isNot(contains('plant_and_cut')));
  });

  test('fasting mode dates', () {
    final f = FastingMode(until: DateTime(2027, 3, 10));
    expect(f.activeAt(DateTime(2027, 3, 10, 23)), isTrue);
    expect(f.activeAt(DateTime(2027, 3, 11)), isFalse);
    expect(const FastingMode().activeAt(DateTime(2027)), isFalse);
    expect(FastingMode.fromJson(f.toJson()).until, DateTime(2027, 3, 10));
  });

  test('lessons: matching conditions come first, red flags included', () {
    final back = lessonsFor({'low_back_pain'});
    expect(back.first.id, 'back_moving');
    final knee = lessonsFor({'arthritis'});
    expect(knee.first.id, 'joints_movement');
    expect(lessons.firstWhere((l) => l.id == 'get_checked').paragraphs.join(), contains('peeing'));
    expect(lessonsSuit({'knee_pain'}), isTrue);
    expect(lessonsSuit({'asthma'}), isFalse);
  });
}
