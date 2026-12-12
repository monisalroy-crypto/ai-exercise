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
  final items = [...day.warmUp.take(2), ...day.main.take(2).map(one), ...day.coolDown.take(1)];
  return items.isNotEmpty ? items : day.all.take(4).map(one).toList();
}

/// Rough seconds one planned exercise takes: about 3 seconds a rep, plus [restSeconds] between sets and 20 seconds
/// to get set up.
int estimateSeconds(PlannedExercise p, {int restSeconds = 60}) {
  final sets = p.sets ?? p.exercise.sets;
  final reps = p.reps ?? p.exercise.reps;
  final work = reps != null ? reps * 3 : (p.seconds ?? p.exercise.seconds ?? 30);
  return 20 + sets * work + (sets - 1) * restSeconds;
}

/// Rough minutes a list of exercises takes, rounded up.
int estimateMinutes(List<PlannedExercise> items, {int restSeconds = 60}) =>
    (items.fold<int>(0, (a, p) => a + estimateSeconds(p, restSeconds: restSeconds)) / 60).ceil();

/// "Make me a 20-minute session now": today's plan fitted into [minutes]. Keeps a short warm-up and one cool-down
/// stretch, then adds main and physio moves in plan order, cutting sets before dropping moves. Never adds sets.
List<PlannedExercise> sessionForMinutes(PlanDay day, int minutes, {int restSeconds = 60}) {
  final budget = minutes * 60;
  final warm = day.warmUp.take(minutes >= 15 ? 3 : 2).toList();
  final cool = day.coolDown.take(minutes >= 20 ? 2 : 1).toList();
  var used = [...warm, ...cool].fold<int>(0, (a, p) => a + estimateSeconds(p, restSeconds: restSeconds));
  final middle = <PlannedExercise>[];
  for (final p in [...day.main, ...day.physio]) {
    for (var sets = p.sets ?? p.exercise.sets; sets >= 1; sets--) {
      final cut = PlannedExercise(p.exercise, sets: sets, reps: p.reps, seconds: p.seconds);
      final s = estimateSeconds(cut, restSeconds: restSeconds);
      if (used + s <= budget) {
        middle.add(cut);
        used += s;
        break;
      }
    }
  }
  if (middle.isEmpty && warm.isEmpty && cool.isEmpty) return starterSession(day);
  return [...warm, ...middle, ...cool];
}

/// "Fresh start" moments (a new month or a new week) make coming back feel like a clean slate. Null on other days.
String? freshStartMoment(DateTime now) {
  if (now.day <= 3) return 'A new month';
  if (now.weekday == DateTime.monday) return 'A new week';
  return null;
}

/// A short spoken pep talk after a workout, built from the person's own numbers (never made up). [logs] already
/// includes the session just saved.
String pepTalk(List<WorkoutLog> logs, DateTime now, {List<String> bestNames = const []}) {
  final month = logs.where((l) => l.date.year == now.year && l.date.month == now.month).length;
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final week = logs.where((l) => !l.date.isBefore(monday) && !l.date.isAfter(now)).length;
  final total = logs.length;
  final parts = <String>[
    if (total == 1)
      'Your very first workout. That\'s the hardest one done.'
    else if (total % 10 == 0)
      'That\'s workout number $total. What a milestone.'
    else
      'That\'s ${_ordinal(month)} workout this month${week > 1 ? ', and $week this week' : ''}.',
    if (bestNames.isNotEmpty) 'New personal best on ${bestNames.join(' and ')}.',
    'Well done.',
  ];
  return parts.join(' ');
}

String _ordinal(int n) {
  final s = (n % 100 >= 11 && n % 100 <= 13)
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return 'your $n$s';
}

/// Kids' mode companion: grows with every workout, never sad and never sends notifications (no guilt, no shop).
enum PetStage { egg, baby, kid, grown, champion }

PetStage petStage(int workouts) => workouts >= 60
    ? PetStage.champion
    : workouts >= 30
    ? PetStage.grown
    : workouts >= 12
    ? PetStage.kid
    : workouts >= 3
    ? PetStage.baby
    : PetStage.egg;

/// Workouts needed to reach the next stage, or null at the top.
int? workoutsToNextStage(int workouts) {
  for (final n in const [3, 12, 30, 60]) {
    if (workouts < n) return n - workouts;
  }
  return null;
}

/// What the pet is doing: bouncy after recent moving, otherwise just napping (never sad or hungry).
String petMood(String name, int? daysSinceLastWorkout) => switch (daysSinceLastWorkout) {
  null => '$name is waiting to hatch. Your first workout will wake it up!',
  0 => '$name is bouncing around. You moved today!',
  1 || 2 => '$name is happy and full of energy.',
  _ => '$name is having a cosy nap. Move together any time to wake it up.',
};
