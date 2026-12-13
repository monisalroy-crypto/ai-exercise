import 'package:ai_exercise/domain/goal_home.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(Goal goal, {int age = 35, bool noNumbers = false, bool seated = false}) => Profile(
  id: 'p',
  name: 'T',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 65,
  goal: goal,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
  noNumbers: noNumbers,
  seatedOnly: seated,
);

final now = DateTime(2026, 12, 13, 10);

GoalFocus focus(
  Profile p, {
  List<WorkoutLog> logs = const [],
  List<WeightEntry> weights = const [],
  List<PainCheck> pains = const [],
  int? kcal,
  int? target,
}) => goalFocus(
  profile: p,
  now: now,
  logs: logs,
  weights: weights,
  pains: pains,
  activeMinutesWeek: 40,
  guidelineMinutes: 150,
  kcalToday: kcal,
  kcalTarget: target,
  nameOf: (id) => id == 'squat' ? 'Squat' : id,
  stretchRoutineId: 'morning',
);

void main() {
  test('every goal orders all five cards once', () {
    for (final g in Goal.values) {
      expect(homeOrder(g).toSet(), HomeCard.values.toSet(), reason: g.name);
      expect(homeOrder(g).length, HomeCard.values.length);
    }
    expect(homeOrder(Goal.mobilityAndPain).first, HomeCard.stretch);
    expect(homeOrder(Goal.loseWeight).first, HomeCard.cardio);
  });

  test('lose weight shows food and weight trend, unless numbers are hidden', () {
    final weights = [
      WeightEntry(id: '1', date: now.subtract(const Duration(days: 28)), kg: 80),
      WeightEntry(id: '2', date: now, kg: 78.5),
    ];
    final f = focus(_p(Goal.loseWeight), weights: weights, kcal: 1200, target: 1900);
    expect(f.lines.join(' '), contains('Food today: 1200 of about 1900 kcal'));
    expect(f.lines.join(' '), contains('Down 1.5 kg'));
    final hidden = focus(_p(Goal.loseWeight, noNumbers: true), weights: weights, kcal: 1200, target: 1900);
    expect(hidden.lines.join(' '), isNot(contains('kcal')));
    expect(hidden.lines.join(' '), isNot(contains('kg')));
    final teen = focus(_p(Goal.loseWeight, age: 16), weights: weights);
    expect(teen.lines.join(' '), isNot(contains('kg')));
  });

  test('strength shows the most improved lift', () {
    final logs = [
      WorkoutLog(
        id: 'a',
        date: now.subtract(const Duration(days: 30)),
        exerciseIds: const ['squat'],
        loadsKg: const {
          'squat': [40, 40],
        },
      ),
      WorkoutLog(
        id: 'b',
        date: now.subtract(const Duration(days: 2)),
        exerciseIds: const ['squat'],
        loadsKg: const {
          'squat': [45, 47.5],
        },
      ),
    ];
    expect(bestLiftGain(logs, now), ('squat', 7.5));
    expect(focus(_p(Goal.buildStrength), logs: logs).lines.join(' '), contains('Squat, up 7.5 kg'));
  });

  test('pain goal compares this week with last', () {
    final pains = [
      PainCheck(date: now.subtract(const Duration(days: 10)), level: 6),
      PainCheck(date: now.subtract(const Duration(days: 1)), level: 3),
    ];
    final f = focus(_p(Goal.mobilityAndPain), pains: pains);
    expect(f.lines.first, contains('lower than last week'));
    expect(f.route, '/workout?stretch=morning');
  });

  test('seated people get a seated next step', () {
    expect(focus(_p(Goal.stayActiveSenior, age: 75, seated: true)).route, '/workout?min=10');
    expect(focus(_p(Goal.stayActiveSenior, age: 75)).route, '/snack/sts');
  });

  test('active days counts distinct days in the last week', () {
    final logs = [
      WorkoutLog(id: 'a', date: now, exerciseIds: const ['x']),
      WorkoutLog(id: 'b', date: now, exerciseIds: const ['x']),
      WorkoutLog(id: 'c', date: now.subtract(const Duration(days: 3)), exerciseIds: const ['x']),
      WorkoutLog(id: 'd', date: now.subtract(const Duration(days: 9)), exerciseIds: const ['x']),
    ];
    expect(activeDaysLast7(logs, now), 2);
  });
}
