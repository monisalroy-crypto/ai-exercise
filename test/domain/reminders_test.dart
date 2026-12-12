import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/reminders.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog log(DateTime d) => WorkoutLog(id: d.toIso8601String(), date: d, exerciseIds: const ['squat']);

void main() {
  final now = DateTime(2026, 12, 10, 9);
  final p = Profile(
    safetyAnswers: healthCheckAllNo,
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

  test('a session fitted to the minutes stays within them and never adds sets', () {
    final plan = PlanBuilder().build(p);
    final day = plan.days.firstWhere((d) => d.main.isNotEmpty);
    for (final m in [10, 15, 20, 30]) {
      final s = sessionForMinutes(day, m);
      expect(s, isNotEmpty);
      expect(estimateMinutes(s), lessThanOrEqualTo(m), reason: '$m minutes');
      for (final x in s) {
        final orig = day.all.firstWhere((o) => o.exercise.id == x.exercise.id);
        expect(x.sets ?? x.exercise.sets, lessThanOrEqualTo(orig.sets ?? orig.exercise.sets));
      }
    }
    expect(sessionForMinutes(day, 30).length, greaterThanOrEqualTo(sessionForMinutes(day, 10).length));
  });

  test('fresh start on a new month or a Monday', () {
    expect(freshStartMoment(DateTime(2027, 1, 2)), 'A new month');
    expect(freshStartMoment(DateTime(2026, 12, 14)), 'A new week');
    expect(freshStartMoment(DateTime(2026, 12, 10)), isNull);
  });

  test('pep talk uses real counts', () {
    final n = DateTime(2026, 12, 10, 19);
    expect(pepTalk([log(n)], n), contains('very first'));
    final logs = [log(DateTime(2026, 11, 30)), log(DateTime(2026, 12, 2)), log(DateTime(2026, 12, 8)), log(n)];
    expect(
      pepTalk(logs, n, bestNames: ['Squat']),
      'That\'s your 3rd workout this month, and 2 this week. '
      'New personal best on Squat. Well done.',
    );
    expect(pepTalk([for (var i = 1; i <= 10; i++) log(DateTime(2026, 12, i))], n), contains('number 10'));
  });

  test('kids pet grows with workouts and is never sad', () {
    expect(petStage(0), PetStage.egg);
    expect(petStage(3), PetStage.baby);
    expect(petStage(60), PetStage.champion);
    expect(workoutsToNextStage(10), 2);
    expect(workoutsToNextStage(99), isNull);
    for (final d in [null, 0, 1, 5, 40]) {
      expect(petMood('Sprout', d), isNot(matches(RegExp('sad|hungry|miss|cry', caseSensitive: false))));
    }
  });
}
