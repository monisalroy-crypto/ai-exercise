import 'package:ai_exercise/domain/guidelines.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10, 12); // a Thursday
  WorkoutLog log(DateTime d, int m, [List<String> ids = const []]) =>
      WorkoutLog(id: '$d', date: d, exerciseIds: ids, minutes: m);

  test('WHO targets by age', () {
    expect(guidelineFor(40).minutes, 150);
    expect(guidelineFor(40).strengthDays, 2);
    expect(guidelineFor(10).minutes, 420);
    expect(guidelineFor(10).strengthDays, 3);
  });

  test('counts minutes and strength days since Monday only', () {
    final logs = [
      log(DateTime(2026, 12, 6), 60, ['squat']), // last Sunday: not counted
      log(DateTime(2026, 12, 8), 30, ['squat']),
      log(DateTime(2026, 12, 8, 18), 20), // watch walk, same day
      log(DateTime(2026, 12, 9), 25, ['pushup']),
    ];
    expect(activeMinutesThisWeek(logs, now: now), 75);
    expect(strengthDaysThisWeek(logs, {'squat', 'pushup'}, now: now), 2);
  });
}
