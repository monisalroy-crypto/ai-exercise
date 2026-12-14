import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/nutrition.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/streaks.dart';
import 'package:flutter_test/flutter_test.dart';

Profile profile({
  int age = 35,
  Goal goal = Goal.generalFitness,
  Set<String> conditions = const {},
  Map<String, bool> safety = const {},
  Set<BodyArea> physio = const {},
  int days = 3,
  Sex sex = Sex.male,
  Set<Equipment> equipment = const {Equipment.none},
}) => Profile(
  equipment: equipment,
  id: 'p',
  name: 'Test',
  age: age,
  sex: sex,
  heightCm: 175,
  weightKg: 80,
  goal: goal,
  daysPerWeek: days,
  conditionIds: conditions,
  safetyAnswers: {...healthCheckAllNo, ...safety},
  physioAreas: physio,
);

Set<String> ids(WeeklyPlan p) => {for (final d in p.days) ...d.all.map((e) => e.exercise.id)};
Set<Trait> traits(WeeklyPlan p) => {
  for (final d in p.days)
    for (final e in d.all) ...e.exercise.traits,
};

void main() {
  final builder = PlanBuilder();

  test('plan has 7 days with the requested number of workouts', () {
    for (var n = 1; n <= 6; n++) {
      final plan = builder.build(profile(days: n));
      expect(plan.days, hasLength(7));
      expect(plan.days.where((d) => d.type == DayType.workout), hasLength(n));
    }
  });

  test('knee pain removes deep knee bends and jumping', () {
    final plan = builder.build(profile(conditions: {'knee_pain'}));
    expect(traits(plan).intersection({Trait.deepKneeBend, Trait.highImpact}), isEmpty);
    expect(ids(plan), contains('quad_set'));
  });

  test('shoulder pain removes overhead moves', () {
    final plan = builder.build(profile(conditions: {'shoulder_pain'}, goal: Goal.buildStrength));
    expect(traits(plan), isNot(contains(Trait.overhead)));
  });

  test('a serious safety answer makes the plan gentle', () {
    final plan = builder.build(profile(safety: {'chest_pain': true}));
    expect(plan.gentleOnly, isTrue);
    for (final d in plan.days) {
      for (final e in d.main) {
        expect(e.exercise.level, 1, reason: e.exercise.id);
      }
    }
    expect(plan.notes.first, contains('doctor'));
  });

  test('seniors get balance work and no high impact', () {
    final plan = builder.build(profile(age: 72));
    expect(ids(plan), containsAll(['single_leg_stand', 'heel_toe_walk']));
    expect(traits(plan), isNot(contains(Trait.highImpact)));
  });

  test('children get capped doses and no high intensity', () {
    final plan = builder.build(profile(age: 9));
    expect(traits(plan), isNot(contains(Trait.highIntensity)));
    for (final d in plan.days) {
      for (final e in d.all) {
        expect(e.exercise.minAge, lessThanOrEqualTo(9));
        if (e.seconds != null) expect(e.seconds, lessThanOrEqualTo(15));
      }
    }
  });

  test('physio areas add physio on rest days too', () {
    final plan = builder.build(profile(physio: {BodyArea.neck}, days: 3));
    final restDays = plan.days.where((d) => d.type != DayType.workout);
    expect(restDays.every((d) => d.physio.isNotEmpty), isTrue);
    expect(ids(plan), contains('chin_tuck'));
  });

  test('pregnancy avoids lying on back and front', () {
    final plan = builder.build(profile(conditions: {'pregnancy'}, sex: Sex.female));
    expect(traits(plan).intersection({Trait.lyingOnBack, Trait.lyingOnFront}), isEmpty);
    expect(plan.gentleOnly, isTrue);
  });

  test('equipment at home changes the exercises', () {
    final bodyweight = ids(builder.build(profile()));
    expect(bodyweight.intersection({'goblet_squat', 'db_row', 'step_up', 'jump_rope'}), isEmpty);

    final kit = ids(builder.build(profile(equipment: {Equipment.kettlebell, Equipment.stairs})));
    expect(kit, containsAll(['goblet_squat', 'db_row']));

    final bottles = ids(builder.build(profile(equipment: {Equipment.waterBottles})));
    expect(bottles, contains('goblet_squat'));
  });

  test('equipment never overrides a condition', () {
    final plan = builder.build(profile(equipment: {Equipment.dumbbells}, conditions: {'low_back_pain', 'knee_pain'}));
    expect(ids(plan).intersection({'db_rdl', 'goblet_squat'}), isEmpty);
  });

  test('safe mode and recent pain make the plan gentler', () {
    final safe = builder.build(profile(goal: Goal.buildStrength).copyWith(safeMode: true));
    expect(safe.gentleOnly, isTrue);
    final easier = builder.build(profile(goal: Goal.buildStrength), easier: true);
    for (final d in easier.days) {
      for (final e in d.main) {
        expect(e.exercise.level, lessThanOrEqualTo(2));
      }
    }
    expect(easier.notes.join(), contains('pain'));
  });

  test('fall risk adds balance work for 65+', () {
    final plan = builder.build(profile(age: 70).copyWith(fallAnswers: {'fell': true}));
    expect(ids(plan), contains('single_leg_stand'));
    expect(plan.notes.join(), contains('prevent falls'));
  });

  test('swaps replace an exercise with a safe alternative', () {
    final p = profile();
    final plan = builder.build(p, swaps: {'glute_bridge': 'bird_dog'});
    expect(ids(plan), isNot(contains('glute_bridge')));
    final unsafe = builder.build(profile(conditions: {'knee_pain'}), swaps: {'glute_bridge': 'squat'});
    expect(ids(unsafe), isNot(contains('squat')));
  });

  test('safety evaluation', () {
    expect(evaluateSafety({}).anyYes, isFalse);
    expect(evaluateSafety({...healthCheckAllNo, 'joint': true}).gentleOnly, isFalse);
    expect(evaluateSafety(healthCheckAllNo).gentleOnly, isFalse);
    expect(evaluateSafety({'supervised': true}).gentleOnly, isTrue);
    expect(evaluateSafety({'supervised': true}).clearanceNeeded, isTrue);
    expect(evaluateSafety({'heart': true}).clearanceNeeded, isFalse);
  });

  test('an unanswered health question is never read as "no"', () {
    final r = evaluateSafety({...healthCheckAllNo}..remove('heart'));
    expect(r.unanswered, 1);
    expect(r.gentleOnly, isTrue);
    expect(evaluateSafety({}).gentleOnly, isTrue);
    final plan = builder.build(profile().copyWith(safetyAnswers: const {}));
    expect(plan.gentleOnly, isTrue);
    expect(plan.notes, contains(unansweredMessage));
    // A blocking yes still holds workouts even with other questions unanswered.
    expect(evaluateSafety({'chest_pain': true}).clearanceNeeded, isTrue);
  });

  test('nutrition targets', () {
    final adult = targetsFor(profile(goal: Goal.loseWeight));
    // Mifflin-St Jeor male 80kg 175cm 35y: 800 + 1093.75 - 175 + 5 = 1723.75
    // 3 workout days -> x1.55 = 2671.8, -400 = 2271.8 -> 2270
    expect(adult.calories, 2270);
    expect(adult.proteinG, 128);
    expect(activityFactor(1), 1.375);
    expect(activityFactor(6), 1.725);
    final teen = targetsFor(profile(age: 15));
    expect(teen.calories, isNull);
  });

  test('streaks', () {
    final now = DateTime(2026, 12, 6, 18);
    WorkoutLog log(int daysAgo) => WorkoutLog(
      id: '$daysAgo',
      date: now.subtract(Duration(days: daysAgo)),
      exerciseIds: const [],
    );
    // One missed day (day 3) is forgiven.
    expect(currentStreak([log(0), log(1), log(2), log(4)], now: now), 4);
    expect(currentStreak([log(1), log(2)], now: now), 2);
    // Two missed days in a row break it.
    expect(currentStreak([log(0), log(3)], now: now), 1);
    // Only one forgiven day per week.
    expect(currentStreak([log(0), log(2), log(4)], now: now), 2);
    expect(currentStreak([], now: now), 0);
    // Children get no streak badges.
    final logs = [log(0), log(1), log(2)];
    expect(badgesFor(logs, now: now).map((b) => b.title), contains('3-day streak'));
    expect(badgesFor(logs, now: now, child: true).where((b) => b.title.contains('streak')), isEmpty);
  });

  test('seated-only plan uses only chair exercises, including swaps', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 's',
      name: 'Rae',
      age: 78,
      sex: Sex.female,
      heightCm: 160,
      weightKg: 60,
      goal: Goal.stayActiveSenior,
      seatedOnly: true,
      physioAreas: {BodyArea.knee, BodyArea.shoulder},
    );
    final plan = PlanBuilder().build(p);
    final all = [for (final d in plan.days) ...d.all.map((x) => x.exercise)];
    expect(all, isNotEmpty);
    expect(all.where((e) => !e.seated).map((e) => e.id), isEmpty);
    expect(plan.days.firstWhere((d) => d.type == DayType.workout).main.length, greaterThanOrEqualTo(3));
    for (final e in all) {
      expect(alternativesFor(p, e).where((x) => !x.seated), isEmpty);
    }
  });

  test('flare-up day is gentle; travel day needs no equipment', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'f',
      name: 'Kai',
      age: 35,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.buildStrength,
      equipment: {Equipment.dumbbells, Equipment.jumpRope},
    );
    final flare = PlanBuilder().build(p, dayMode: DayMode.flareUp);
    final ex = [for (final d in flare.days) ...d.all.map((x) => x.exercise)];
    expect(ex.every((e) => e.level == 1 || e.category != ExerciseCategory.strength), isTrue);
    expect(ex.any((e) => e.traits.contains(Trait.highImpact)), isFalse);
    final travel = PlanBuilder().build(p, dayMode: DayMode.travel);
    final tex = [for (final d in travel.days) ...d.all.map((x) => x.exercise)];
    expect(tex.every((e) => e.equipment == Equipment.none || e.equipment == Equipment.chair), isTrue);
  });

  test('chest pain holds all workouts until a doctor OK; then gentle', () {
    final p = Profile(
      id: 'c',
      name: 'Lee',
      age: 50,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 85,
      goal: Goal.generalFitness,
      safetyAnswers: {'chest_pain': true},
    );
    final held = PlanBuilder().build(p);
    expect(held.blocked, isTrue);
    expect(held.days.every((d) => d.all.isEmpty), isTrue);
    final cleared = PlanBuilder().build(p.copyWith(doctorCleared: true));
    expect(cleared.blocked, isFalse);
    expect(cleared.gentleOnly, isTrue);
    expect([for (final d in cleared.days) ...d.main].every((x) => x.exercise.level == 1), isTrue);
  });

  test('a swap cannot pick an exercise above the allowed level', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 's',
      name: 'Ann',
      age: 70,
      sex: Sex.female,
      heightCm: 160,
      weightKg: 60,
      goal: Goal.stayActiveSenior,
    );
    final plan = PlanBuilder().build(p);
    final main = plan.days.firstWhere((d) => d.main.isNotEmpty).main;
    final from = main.firstWhere((x) => x.exercise.category == ExerciseCategory.strength).exercise;
    final hard = exerciseLibrary.firstWhere(
      (e) =>
          e.level == 3 &&
          e.category == from.category &&
          e.equipment == Equipment.none &&
          !e.traits.contains(Trait.highImpact),
    );
    final swapped = PlanBuilder().build(p, swaps: {from.id: hard.id});
    expect([for (final d in swapped.days) ...d.all].any((x) => x.exercise.id == hard.id), isFalse);
    expect(alternativesFor(p, from).every((e) => e.level <= plan.maxLevel), isTrue);
  });

  test('paused exercises are left out of plans and alternatives', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'q',
      name: 'Bo',
      age: 30,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 75,
      goal: Goal.generalFitness,
    );
    final first = PlanBuilder().build(p).days.firstWhere((d) => d.main.isNotEmpty).main.first.exercise;
    final paused = p.copyWith(pausedExercises: {first.id});
    final plan = PlanBuilder().build(paused);
    expect([for (final d in plan.days) ...d.all].any((x) => x.exercise.id == first.id), isFalse);
  });
}
