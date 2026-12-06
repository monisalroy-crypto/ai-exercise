import 'models.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Days in a row with a workout, ending today or yesterday. Forgiving: one
/// missed day per 7 days doesn't break the streak, so a single busy day
/// doesn't wipe out progress.
int currentStreak(List<WorkoutLog> logs, {DateTime? now}) {
  final days = logs.map((l) => _day(l.date)).toSet();
  var cursor = _day(now ?? DateTime.now());
  if (!days.contains(cursor)) cursor = cursor.subtract(const Duration(days: 1));
  var streak = 0;
  DateTime? lastGrace;
  for (var i = 0; i < 1000; i++) {
    if (days.contains(cursor)) {
      streak++;
    } else {
      final prev = cursor.subtract(const Duration(days: 1));
      final graceOk = lastGrace == null || lastGrace.difference(cursor).inDays >= 7;
      if (!graceOk || !days.contains(prev)) break;
      lastGrace = cursor;
    }
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

int workoutsThisWeek(List<WorkoutLog> logs, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final monday = today.subtract(Duration(days: today.weekday - 1));
  return logs.map((l) => _day(l.date)).where((d) => !d.isBefore(monday)).toSet().length;
}

class Badge {
  const Badge(this.title, this.earned);
  final String title;
  final bool earned;
}

List<Badge> badgesFor(List<WorkoutLog> logs, {DateTime? now}) {
  final streak = currentStreak(logs, now: now);
  final total = logs.length;
  return [
    Badge('First workout', total >= 1),
    Badge('3-day streak', streak >= 3),
    Badge('7-day streak', streak >= 7),
    Badge('10 workouts', total >= 10),
    Badge('50 workouts', total >= 50),
  ];
}
