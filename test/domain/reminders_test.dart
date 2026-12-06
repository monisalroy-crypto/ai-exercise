import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/reminders.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog log(DateTime d) => WorkoutLog(id: d.toIso8601String(), date: d, exerciseIds: const ['squat']);

void main() {
  final now = DateTime(2026, 12, 10, 9);
  final p = Profile(
    id: 'a',
    name: 'Sam',
    age: 40,
    sex: Sex.female,
    heightCm: 165,
    weightKg: 65,
    goal: Goal.generalFitness,
    daysPerWeek: 3,
    why: 'keep up with my kids',
  );

  test('usual hour is the median of recent sessions, 6 PM by default', () {
    expect(usualHour([]), 18);
    expect(
      usualHour([log(DateTime(2026, 12, 1, 7)), log(DateTime(2026, 12, 2, 8)), log(DateTime(2026, 12, 3, 20))]),
      8,
    );
  });

  test('welcome back after 3+ days without activity, not for new users', () {
    expect(needsWelcomeBack([], now), isFalse);
    expect(needsWelcomeBack([log(DateTime(2026, 12, 8, 19))], now), isFalse);
    expect(needsWelcomeBack([log(DateTime(2026, 12, 7, 19))], now), isTrue);
  });

  test('reminder uses the personal why, or welcome back wording', () {
    expect(reminderText(p, [log(DateTime(2026, 12, 9))], now).body, contains('keep up with my kids'));
    final back = reminderText(p, [log(DateTime(2026, 12, 1))], now);
    expect(back.title, contains('Welcome back'));
    expect(back.body, isNot(contains('missed')));
  });

  test('starter session is short: one set each, at most 5 moves', () {
    final plan = PlanBuilder().build(p);
    final day = plan.days.firstWhere((d) => d.main.isNotEmpty);
    final s = starterSession(day);
    expect(s.length, lessThanOrEqualTo(5));
    expect(s.where((x) => day.main.any((m) => m.exercise.id == x.exercise.id)).every((x) => x.sets == 1), isTrue);
  });
}
