import 'package:ai_exercise/domain/insights.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorkoutLog log(int day, {int? rpe}) =>
      WorkoutLog(id: '$day', date: DateTime(2026, 11, day), exerciseIds: const ['squat'], rpe: rpe);
  PainCheck pain(int day, int level, {bool worse = false}) =>
      PainCheck(date: DateTime(2026, 11, day, 9), level: level, worseNextMorning: worse);

  test('says nothing without enough data', () {
    expect(insightsFor(logs: [log(1)], pains: [pain(2, 3)], moods: const []), isEmpty);
  });

  test('notices lower pain the day after exercise', () {
    final logs = [log(1), log(5), log(9)];
    final pains = [pain(2, 2), pain(6, 2), pain(10, 3), pain(3, 5), pain(7, 5), pain(12, 6)];
    final i = insightsFor(logs: logs, pains: pains, moods: const []);
    expect(i.single.text, contains('lower the day after'));
    expect(i.single.good, isTrue);
  });

  test('flags higher pain after hard sessions', () {
    final logs = [log(1, rpe: 5), log(5, rpe: 5), log(9, rpe: 4), log(13, rpe: 2), log(17, rpe: 2), log(21, rpe: 3)];
    final pains = [pain(2, 6), pain(6, 6), pain(10, 7), pain(14, 3), pain(18, 3), pain(22, 2)];
    final i = insightsFor(logs: logs, pains: pains, moods: const []);
    expect(i.any((x) => x.text.contains('rated hard') && !x.good), isTrue);
  });

  test('notices better mood on active days, and repeated worse mornings', () {
    final logs = [log(1), log(2), log(3)];
    final moods = [
      for (final d in [1, 2, 3]) (DateTime(2026, 11, d, 8), Mood.great),
      for (final d in [10, 11, 12]) (DateTime(2026, 11, d, 8), Mood.low),
    ];
    final i = insightsFor(logs: logs, pains: [pain(4, 4, worse: true), pain(8, 4, worse: true)], moods: moods);
    expect(i.map((x) => x.text).join(), allOf(contains('feel better'), contains('worse the next morning 2 times')));
  });

  test('weeks on goal counts any activity and forgives the current week', () {
    // Mondays: Nov 16, Nov 23, Nov 30. Goal 2 days a week.
    final all = [
      for (final d in [16, 18, 23, 25, 30]) WorkoutLog(id: '$d', date: DateTime(2026, 11, d), exerciseIds: const []),
    ];
    // Current week (starting Nov 30) has 1 day so far: not counted, not breaking.
    expect(weeksOnTarget(all, 2, now: DateTime(2026, 12, 1)), 2);
    expect(weeksOnTarget(all, 3, now: DateTime(2026, 12, 1)), 0);
  });
}
