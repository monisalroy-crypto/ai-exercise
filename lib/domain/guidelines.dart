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

/// WHO 2020: children 5 to 17 do bone-strengthening activity (jumping, hopping, skipping) 3 days a week.
const boneDaysTarget = 3;

/// Days since Monday with at least one bone-loading exercise (jumping, stamping, heel drops).
int boneDaysThisWeek(List<WorkoutLog> logs, Set<String> boneIds, {DateTime? now}) =>
    strengthDaysThisWeek(logs, boneIds, now: now);

/// WHO 2020 (all ages, strong recommendation): sit less and replace sitting with any movement.
/// Diabetes care guidance suggests a short break every 30 to 60 minutes; 6 a day is a simple start.
const moveBreaksPerDay = 6;

/// Days since Monday on which the person logged at least [moveBreaksPerDay] breaks from sitting.
int moveBreakDaysThisWeek(List<DateTime> breaks, {DateTime? now}) {
  final monday = _monday(now ?? DateTime.now());
  final perDay = <DateTime, int>{};
  for (final b in breaks.where((b) => !b.isBefore(monday))) {
    final d = DateTime(b.year, b.month, b.day);
    perDay[d] = (perDay[d] ?? 0) + 1;
  }
  return perDay.values.where((n) => n >= moveBreaksPerDay).length;
}

/// Breaks logged today.
int moveBreaksToday(List<DateTime> breaks, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return breaks.where((b) => b.year == n.year && b.month == n.month && b.day == n.day).length;
}

/// Sleep to aim for, by age. Children and teens: AASM consensus (2016). Adults: AASM and Sleep Research Society
/// (2015), 7 hours or more.
String sleepTargetText(int age) => age < 6
    ? '10 to 13 hours, naps included'
    : age <= 12
    ? '9 to 12 hours'
    : age <= 17
    ? '8 to 10 hours'
    : '7 hours or more';
