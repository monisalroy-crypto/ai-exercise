import 'models.dart';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Food totals for one day.
class DayFood {
  DayFood(this.day);
  final DateTime day;
  int kcal = 0;
  double protein = 0, carbs = 0, fat = 0;
  int items = 0;
  bool get logged => items > 0;
}

/// One entry per day for the [days] days ending on [end] (oldest first).
List<DayFood> dailyFood(List<FoodEntry> entries, {required int days, DateTime? end}) {
  final last = _day(end ?? DateTime.now());
  final out = [for (var i = days - 1; i >= 0; i--) DayFood(DateTime(last.year, last.month, last.day - i))];
  final byDay = {for (final d in out) d.day: d};
  for (final e in entries) {
    final d = byDay[_day(e.date)];
    if (d == null) continue;
    d
      ..kcal += e.calories
      ..protein += e.proteinG
      ..carbs += e.carbsG
      ..fat += e.fatG
      ..items += 1;
  }
  return out;
}

/// Averages over the days that have food logged (empty days would drag the average down).
({int days, int kcal, int protein}) averageLogged(List<DayFood> days) {
  final logged = days.where((d) => d.logged).toList();
  if (logged.isEmpty) return (days: 0, kcal: 0, protein: 0);
  return (
    days: logged.length,
    kcal: (logged.fold<int>(0, (s, d) => s + d.kcal) / logged.length).round(),
    protein: (logged.fold<double>(0, (s, d) => s + d.protein) / logged.length).round(),
  );
}

/// Workouts and minutes for one week (starting Monday).
class WeekActivity {
  WeekActivity(this.start);
  final DateTime start;
  int sessions = 0;
  int minutes = 0;
}

/// The last [weeks] weeks up to the week containing [now], oldest first. Minutes include other activity.
List<WeekActivity> weeklyActivity(List<WorkoutLog> logs, List<OtherActivity> other, {int weeks = 8, DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final thisMonday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
  final out = [
    for (var i = weeks - 1; i >= 0; i--)
      WeekActivity(DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 7 * i)),
  ];
  WeekActivity? weekOf(DateTime t) {
    final d = _day(t);
    final monday = DateTime(d.year, d.month, d.day - (d.weekday - 1));
    for (final w in out) {
      if (w.start == monday) return w;
    }
    return null;
  }

  for (final l in logs) {
    final w = weekOf(l.date);
    if (w == null) continue;
    w.sessions++;
    w.minutes += l.minutes;
  }
  for (final o in other) {
    final w = weekOf(o.date);
    if (w == null) continue;
    w.sessions++;
    w.minutes += o.minutes;
  }
  return out;
}

/// Exercises that have a weight logged, most recently used first.
List<String> weightedExercises(List<WorkoutLog> logs) {
  final last = <String, DateTime>{};
  for (final l in logs) {
    for (final id in l.loadsKg.keys) {
      if (l.heaviestKg(id) != null && (last[id] == null || l.date.isAfter(last[id]!))) last[id] = l.date;
    }
  }
  return last.keys.toList()..sort((a, b) => last[b]!.compareTo(last[a]!));
}

/// Heaviest set per session for one exercise, oldest first.
List<(DateTime, double)> heaviestOverTime(List<WorkoutLog> logs, String exerciseId) {
  final out = [
    for (final l in logs)
      if (l.heaviestKg(exerciseId) case final kg?) (l.date, kg),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return out;
}

/// The weight used last time for an exercise (last set), in kg.
double? lastLoadKg(List<WorkoutLog> logs, String exerciseId) {
  WorkoutLog? best;
  for (final l in logs) {
    final sets = l.loadsKg[exerciseId];
    if (sets == null || sets.isEmpty) continue;
    if (best == null || l.date.isAfter(best.date)) best = l;
  }
  return best?.loadsKg[exerciseId]!.last;
}

const kgPerLb = 0.45359237;

/// "12.5 kg" or "27.5 lb".
String formatWeight(double kg, {required bool lb}) {
  final v = lb ? kg / kgPerLb : kg;
  final r = (v * 2).round() / 2; // nearest half
  final text = r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
  return '$text ${lb ? 'lb' : 'kg'}';
}
