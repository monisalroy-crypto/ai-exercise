import 'models.dart';

/// Hour the person usually exercises: the median start hour of their last 14
/// sessions, or 6 PM when there isn't enough history yet.
int usualHour(List<WorkoutLog> logs, {int fallback = 18}) {
  if (logs.length < 3) return fallback;
  final recent = [...logs]..sort((a, b) => b.date.compareTo(a.date));
  final hours = recent.take(14).map((l) => l.date.hour).toList()..sort();
  return hours[hours.length ~/ 2];
}

/// Whole days since the last logged activity, or null if there is none.
int? daysSinceLast(List<WorkoutLog> logs, DateTime now) {
  if (logs.isEmpty) return null;
  final last = logs.map((l) => l.date).reduce((a, b) => a.isAfter(b) ? a : b);
  final today = DateTime(now.year, now.month, now.day);
  final lastDay = DateTime(last.year, last.month, last.day);
  return today.difference(lastDay).inDays;
}

/// "Welcome back" shows after 3 or more days without any activity, for
/// someone who has exercised before. Never shaming: it offers a short start.
bool needsWelcomeBack(List<WorkoutLog> logs, DateTime now) {
  final d = daysSinceLast(logs, now);
  return d != null && d >= 3;
}

/// Text for the single daily reminder. Uses the person's own why and plan.
({String title, String body}) reminderText(Profile p, List<WorkoutLog> logs, DateTime now) {
  if (needsWelcomeBack(logs, now)) {
    return (
      title: 'Welcome back, ${p.name}',
      body: 'No catching up needed. A 5-minute starter session is ready when you are.',
    );
  }
  final why = p.why.trim();
  final plan = p.actionPlan.sentence;
  return (
    title: 'Time to move, ${p.name}',
    body: why.isNotEmpty
        ? 'Remember why: $why'
        : plan.isNotEmpty
        ? plan
        : 'Today\'s session is ready. Even 5 minutes counts.',
  );
}

/// A short starter session (about 5 minutes): two warm-up moves, the first two
/// main moves for one set, and one cool-down stretch.
List<PlannedExercise> starterSession(PlanDay day) {
  PlannedExercise one(PlannedExercise p) =>
      PlannedExercise(p.exercise, sets: 1, reps: p.reps ?? p.exercise.reps, seconds: p.seconds ?? p.exercise.seconds);
  final items = [
    ...day.warmUp.take(2),
    ...day.main.take(2).map(one),
    ...day.coolDown.take(1),
  ];
  return items.isNotEmpty ? items : day.all.take(4).map(one).toList();
}
