import 'package:ai_exercise/domain/comeback.dart';
import 'package:ai_exercise/domain/gym.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog _log(DateTime d, {Map<String, List<double>> kg = const {}}) =>
    WorkoutLog(id: '${d.millisecondsSinceEpoch}', date: d, exerciseIds: const ['squat'], loadsKg: kg);

List<WorkoutLog> _before(DateTime lastDay) => [
  for (var i = 0; i < 4; i++) _log(lastDay.subtract(Duration(days: i * 3))),
];

void main() {
  final last = DateTime(2026, 11, 1);

  test('a break under 2 weeks changes nothing', () {
    expect(comebackAt(_before(last), last.add(const Duration(days: 13))), isNull);
  });

  test('2 to 4 weeks off: first week has fewer sets, same weights', () {
    final c = comebackAt(_before(last), last.add(const Duration(days: 20)))!;
    expect(c.week, 1);
    expect(c.setsFactor, closeTo(2 / 3, 0.01));
    expect(c.weightFactor, 1);
  });

  test('after returning, the ramp follows the weeks back and then ends', () {
    final back = last.add(const Duration(days: 40));
    final logs = [..._before(last), _log(back), _log(back.add(const Duration(days: 8)))];
    expect(comebackAt(logs, back.add(const Duration(days: 2)))!.week, 1);
    expect(comebackAt(logs, back.add(const Duration(days: 2)))!.weightFactor, 0.9);
    expect(comebackAt(logs, back.add(const Duration(days: 9)))!.week, 2);
    expect(comebackAt(logs, back.add(const Duration(days: 15))), isNull);
  });

  test('3 months off starts 20% lighter', () {
    expect(comebackAt(_before(last), last.add(const Duration(days: 100)))!.weightFactor, 0.8);
  });

  test('beginners with fewer than 3 sessions before the break are left alone', () {
    expect(comebackAt([_log(last)], last.add(const Duration(days: 30))), isNull);
  });

  test('weights and sets go down in the comeback week', () {
    final logs = [
      ..._before(last),
      _log(
        last,
        kg: {
          'goblet_squat': [20, 20],
        },
      ),
    ];
    final s = suggestWeight(logs, 'goblet_squat', plannedReps: 10, stepKg: 2, comebackFactor: 0.8)!;
    expect(s.kg, 16);
    expect(s.change, -1);
    final same = suggestWeight(logs, 'goblet_squat', plannedReps: 10, stepKg: 2, comebackFactor: 1)!;
    expect(same.kg, 20);
    expect(same.change, 0);

    final p = Profile(
      id: 'a',
      name: 'A',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.buildStrength,
      daysPerWeek: 3,
      safetyAnswers: healthCheckAllNo,
    );
    final plan = PlanBuilder().build(p);
    final c = comebackAt(_before(last), last.add(const Duration(days: 40)))!;
    final eased = applyComeback(plan, c);
    expect(eased.notes.first, contains('Welcome back'));
    for (var d = 0; d < plan.days.length; d++) {
      for (var i = 0; i < plan.days[d].main.length; i++) {
        final before = plan.days[d].main[i], after = eased.days[d].main[i];
        if (before.exercise.category == ExerciseCategory.strength) {
          expect(after.sets!, lessThanOrEqualTo(before.sets ?? before.exercise.sets));
          expect(after.sets!, greaterThanOrEqualTo(1));
        }
      }
    }
  });
}
