import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/readiness.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 6, 8);
  ReadinessCheck check(int sleep, int soreness, int energy) =>
      ReadinessCheck(date: now, sleep: sleep, soreness: soreness, energy: energy);
  WorkoutLog log(int day, {int? rpe}) =>
      WorkoutLog(id: '$day', date: DateTime(2026, 12, day, 18), exerciseIds: const [], rpe: rpe);

  test('feeling good means ready', () {
    expect(readinessFor(check(2, 2, 2), const [], now: now), Readiness.ready);
    expect(readinessFor(check(2, 2, 1), const [], now: now), Readiness.ready);
  });

  test('so-so answers mean easier, very sore or exhausted means recovery', () {
    expect(readinessFor(check(1, 1, 1), const [], now: now), Readiness.easier);
    expect(readinessFor(check(2, 0, 2), const [], now: now), Readiness.recovery);
    expect(readinessFor(check(0, 1, 1), const [], now: now), Readiness.recovery);
  });

  test('a hard session yesterday or 3 days in a row lowers readiness', () {
    expect(readinessFor(check(2, 2, 1), [log(5, rpe: 5)], now: now), Readiness.easier);
    expect(readinessFor(check(2, 2, 1), [log(3), log(4), log(5)], now: now), Readiness.easier);
  });

  test('plan follows readiness', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'p',
      name: 'T',
      age: 35,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 80,
      goal: Goal.buildStrength,
      daysPerWeek: 3,
    );
    final normal = PlanBuilder().build(p);
    final easier = PlanBuilder().build(p, readiness: Readiness.easier);
    final recovery = PlanBuilder().build(p, readiness: Readiness.recovery);
    expect(easier.maxLevel, lessThan(normal.maxLevel));
    expect(easier.notes.any((n) => n.contains('morning check')), isTrue);
    expect(recovery.maxLevel, 1);
    expect(recovery.notes.any((n) => n.startsWith('Recovery day')), isTrue);
    expect(recovery.notes.any((n) => n.contains('condition you chose')), isFalse);
  });
}
