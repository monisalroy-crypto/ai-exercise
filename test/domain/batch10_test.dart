import 'dart:convert';

import 'package:ai_exercise/core/sealed_file.dart';
import 'package:ai_exercise/domain/coach.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/rotation.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/week_changes.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(Set<Equipment> eq) => Profile(
  id: 'a',
  name: 'A',
  age: 35,
  sex: Sex.male,
  heightCm: 178,
  weightKg: 80,
  goal: Goal.buildStrength,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
  equipment: eq,
);

WorkoutLog _log(DateTime d) => WorkoutLog(id: '${d.millisecondsSinceEpoch}', date: d, exerciseIds: const ['squat']);

void main() {
  group('exercise rotation', () {
    test('every pair exists, is the same kind of move and the same difficulty', () {
      for (final e in rotationPartners.entries) {
        final a = exercisesById[e.key], b = exercisesById[e.value];
        expect(a, isNotNull, reason: e.key);
        expect(b, isNotNull, reason: e.value);
        expect(b!.category, a!.category, reason: e.key);
        expect(b.level, a.level, reason: e.key);
      }
    });

    test('blocks are 4 weeks: weeks 5 to 8 rotate, and week 5 is a check week', () {
      final start = DateTime(2026, 1, 5); // a Monday
      final logs = [_log(start)];
      expect(rotateExercises(logs, start.add(const Duration(days: 10))), isFalse);
      expect(blockCheckDue(logs, start.add(const Duration(days: 10))), isFalse);
      final week5 = start.add(const Duration(days: 29));
      expect(rotateExercises(logs, week5), isTrue);
      expect(blockCheckDue(logs, week5), isTrue);
      expect(blockCheckDue(logs, start.add(const Duration(days: 36))), isFalse);
      expect(rotateExercises(logs, start.add(const Duration(days: 57))), isFalse);
      expect(blockCheckDue(const [], week5), isFalse);
    });

    test('a rotated plan swaps in partners and says so', () {
      final p = _p({Equipment.dumbbells, Equipment.resistanceBand});
      final normal = PlanBuilder().build(p);
      final rotated = PlanBuilder().build(p, rotate: true);
      final a = {for (final d in normal.days) ...d.main.map((m) => m.exercise.id)};
      final b = {for (final d in rotated.days) ...d.main.map((m) => m.exercise.id)};
      expect(a, isNot(equals(b)));
      expect(b.any((id) => rotationPartners.containsValue(id)), isTrue);
      expect(rotated.notes, contains(rotationNote));
      expect(normal.notes, isNot(contains(rotationNote)));
    });
  });

  group('move a workout', () {
    WeeklyPlan plan() => PlanBuilder().build(_p({Equipment.none}));

    test('swapping a workout day with a rest day moves the session and keeps 7 days', () {
      final p = plan();
      final from = p.days.firstWhere((d) => d.type == DayType.workout);
      final to = p.days.firstWhere((d) => d.type == DayType.rest);
      final moved = applyWeekMoves(p, {from.weekday: to.weekday});
      expect(moved.days.length, 7);
      expect(moved.forWeekday(to.weekday).title, from.title);
      expect(moved.forWeekday(to.weekday).type, DayType.workout);
      expect(moved.forWeekday(from.weekday).type, DayType.rest);
    });

    test('targets are today or later, never another workout day', () {
      final p = plan();
      final from = p.days.firstWhere((d) => d.type == DayType.workout).weekday;
      final wed = DateTime(2026, 12, 16); // Wednesday
      final t = moveTargets(p, from, wed);
      for (final wd in t) {
        expect(wd, greaterThanOrEqualTo(3));
        expect(p.forWeekday(wd).type, isNot(DayType.workout));
      }
      expect(mondayOf(wed), DateTime(2026, 12, 14));
    });
  });

  test('equipment setups survive saving and skip unknown items', () {
    const s = EquipmentSetup('Hotel', {Equipment.resistanceBand, Equipment.mat});
    final back = EquipmentSetup.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map)!;
    expect(back.name, 'Hotel');
    expect(back.equipment, s.equipment);
    expect(
      EquipmentSetup.fromJson({
        'name': 'Gym',
        'equipment': ['dumbbells', 'laser'],
      })!.equipment,
      {Equipment.dumbbells},
    );
    expect(EquipmentSetup.fromJson({'name': ' '}), isNull);
  });

  test('a locked plan pasted with words around it opens only with the right password', () async {
    final plan = CoachPlan(
      id: 'x',
      coachName: 'Sam',
      clientName: 'Ali',
      created: DateTime(2026, 12, 1),
      days: const {
        1: [Prescribed(exerciseId: 'squat', sets: 3, reps: 10)],
      },
      note: 'Go slow on the way down.',
    );
    final sealed = await sealText(jsonEncode(plan.toJson()), 'blue-kettle');
    final message = 'Your exercise plan from Sam, locked with a password.\n\n$sealed';
    final found = findSealed(message);
    expect(found, isNotNull);
    expect(await openSealed(found!, 'wrong'), isNull);
    final opened = await openSealed(found, 'blue-kettle');
    expect(planFromText(opened!)?.note, 'Go slow on the way down.');
    expect(planFromText(message), isNull);
    expect(findSealed(planToCode(plan)), isNull);
  });
}
