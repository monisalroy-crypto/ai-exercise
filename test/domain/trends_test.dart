import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/trends.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_test/flutter_test.dart';

FoodEntry food(DateTime d, int kcal, double p) =>
    FoodEntry(id: '$d$kcal', date: d, name: 'x', calories: kcal, proteinG: p);

void main() {
  final end = DateTime(2026, 12, 12, 20);

  test('daily food totals and averages over logged days only', () {
    final days = dailyFood(
      [
        food(DateTime(2026, 12, 12, 8), 400, 20),
        food(DateTime(2026, 12, 12, 13), 600, 30),
        food(DateTime(2026, 12, 10, 9), 1500, 60),
        food(DateTime(2026, 12, 1, 9), 999, 9), // outside the 7 days
      ],
      days: 7,
      end: end,
    );
    expect(days.length, 7);
    expect(days.first.day, DateTime(2026, 12, 6));
    expect(days.last.kcal, 1000);
    expect(days.last.items, 2);
    final avg = averageLogged(days);
    expect(avg.days, 2);
    expect(avg.kcal, 1250);
    expect(avg.protein, 55);
    expect(averageLogged(dailyFood(const [], days: 7, end: end)).days, 0);
  });

  test('weekly sessions and minutes, Monday to Sunday, including other activity', () {
    final weeks = weeklyActivity(
      [
        WorkoutLog(id: '1', date: DateTime(2026, 12, 7), exerciseIds: const ['squat'], minutes: 20), // Mon
        WorkoutLog(id: '2', date: DateTime(2026, 12, 12), exerciseIds: const ['squat'], minutes: 15), // Sat
        WorkoutLog(id: '3', date: DateTime(2026, 12, 6), exerciseIds: const ['squat'], minutes: 10), // Sun before
      ],
      [OtherActivity(id: 'o', date: DateTime(2026, 12, 9), name: 'Walk', minutes: 30)],
      weeks: 4,
      now: end,
    );
    expect(weeks.length, 4);
    expect(weeks.last.start, DateTime(2026, 12, 7));
    expect(weeks.last.sessions, 3);
    expect(weeks.last.minutes, 65);
    expect(weeks[2].sessions, 1);
    expect(weeks[2].minutes, 10);
  });

  test('set-by-set reps and weights are saved and give heaviest, trend and last weight', () {
    final a = WorkoutLog(
      id: 'a',
      date: DateTime(2026, 12, 1),
      exerciseIds: const ['db_curl'],
      setReps: const {
        'db_curl': [12, 10, 8],
      },
      loadsKg: const {
        'db_curl': [6, 8, 8],
      },
    );
    final b = WorkoutLog.fromJson(
      WorkoutLog(
        id: 'b',
        date: DateTime(2026, 12, 8),
        exerciseIds: const ['db_curl'],
        setReps: const {
          'db_curl': [10, 10],
        },
        loadsKg: const {
          'db_curl': [9, 10],
        },
      ).toJson(),
    );
    expect(b.setReps['db_curl'], [10, 10]);
    expect(b.loadsKg['db_curl'], [9.0, 10.0]);
    expect(a.heaviestKg('db_curl'), 8);
    expect(heaviestOverTime([b, a], 'db_curl'), [(DateTime(2026, 12, 1), 8.0), (DateTime(2026, 12, 8), 10.0)]);
    expect(lastLoadKg([a, b], 'db_curl'), 10);
    expect(lastLoadKg([a, b], 'squat'), isNull);
    expect(weightedExercises([a, b]), ['db_curl']);
    // Old logs without the new fields still load.
    final old = WorkoutLog.fromJson({'id': 'o', 'date': '2026-01-01T00:00:00.000', 'exerciseIds': <String>[]});
    expect(old.setReps, isEmpty);
    expect(old.loadsKg, isEmpty);
  });

  test('weights show in kg or lb, to the nearest half', () {
    expect(formatWeight(10, lb: false), '10 kg');
    expect(formatWeight(12.3, lb: false), '12.5 kg');
    expect(formatWeight(10, lb: true), '22 lb');
    expect(formatWeight(2.5 * kgPerLb * 10, lb: true), '25 lb');
  });

  test('food added while looking at an earlier day is dated that day', () {
    final y = DateTime.now().subtract(const Duration(days: 1));
    final t = foodTimeFor(dayOf(y), 'Dinner');
    expect(sameDay(t, y), isTrue);
    expect(t.hour, 19);
    expect(sameDay(foodTimeFor(dayOf(DateTime.now()), 'Dinner'), DateTime.now()), isTrue);
  });
}
