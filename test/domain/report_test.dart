import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/report.dart';
import 'package:ai_exercise/domain/safety.dart';
import 'package:flutter_test/flutter_test.dart';

final testProfile = Profile(
  id: 'p',
  name: 'Test',
  age: 35,
  sex: Sex.male,
  heightCm: 175,
  weightKg: 80,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  conditionIds: const {},
  safetyAnswers: const {},
);

void main() {
  WorkoutLog log(int day, List<String> ids, {int? rpe}) =>
      WorkoutLog(id: '$day', date: DateTime(2026, 12, day), exerciseIds: ids, minutes: 20, rpe: rpe);
  PainCheck pain(int day, int level) => PainCheck(date: DateTime(2026, 12, day), level: level);

  test('weekly report counts sessions, strength days, physio and adherence', () {
    final profile = testProfile;
    final r = buildReport(
      profile: profile,
      logs: [
        log(1, ['wall_pushup', 'quad_set'], rpe: 3),
        log(3, ['quad_set'], rpe: 5),
        log(9, ['wall_pushup']), // outside the week
      ],
      pains: [pain(1, 6), pain(2, 6), pain(5, 3), pain(6, 2)],
      moods: [(DateTime(2026, 12, 2), Mood.great), (DateTime(2026, 12, 20), Mood.low)],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 8),
    );
    expect(r.sessions, 2);
    expect(r.activeMinutes, 40);
    expect(r.strengthDays, 1);
    expect(r.physioDone, {'quad_set': 2});
    expect(r.planned, profile.daysPerWeek);
    expect(r.adherence, (200 / profile.daysPerWeek).clamp(0, 100).round());
    expect(r.avgRpe, 4);
    expect(r.painTrend, 'down');
    expect(r.moods, {Mood.great: 1});
  });

  test('no pain trend with too few check-ins', () {
    final r = buildReport(
      profile: testProfile,
      logs: const [],
      pains: [pain(1, 5)],
      moods: const [],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 8),
    );
    expect(r.painTrend, isNull);
    expect(r.adherence, 0);
    expect(r.avgRpe, isNull);
  });
}
