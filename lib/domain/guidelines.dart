import 'models.dart';

/// Weekly activity targets from the World Health Organization's 2020
/// guidelines on physical activity.
class WeeklyGuideline {
  const WeeklyGuideline(this.minutes, this.strengthDays, this.source);
  final int minutes;
  final int strengthDays;
  final String source;
}

WeeklyGuideline guidelineFor(int age) => age < 18
    ? const WeeklyGuideline(
        420,
        3,
        'WHO: an average of 60 active minutes a day for ages 5 to 17, with muscle and bone strengthening 3 days a week.',
      )
    : const WeeklyGuideline(
        150,
        2,
        'WHO: at least 150 to 300 minutes of moderate activity a week, plus strength work on 2 or more days.',
      );

DateTime _monday(DateTime now) {
  final d = DateTime(now.year, now.month, now.day);
  return d.subtract(Duration(days: d.weekday - 1));
}

/// Active minutes since Monday from every source (app sessions, other
/// activities and watch workouts).
int activeMinutesThisWeek(List<WorkoutLog> logs, {DateTime? now}) {
  final monday = _monday(now ?? DateTime.now());
  return logs.where((l) => !l.date.isBefore(monday)).fold(0, (s, l) => s + l.minutes);
}

/// Days since Monday with at least one strength exercise logged in the app.
int strengthDaysThisWeek(List<WorkoutLog> logs, Set<String> strengthIds, {DateTime? now}) {
  final monday = _monday(now ?? DateTime.now());
  return logs
      .where((l) => !l.date.isBefore(monday) && l.exerciseIds.any(strengthIds.contains))
      .map((l) => DateTime(l.date.year, l.date.month, l.date.day))
      .toSet()
      .length;
}
