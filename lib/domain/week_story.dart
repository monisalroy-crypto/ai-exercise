import 'models.dart';

/// The facts for "your week in plain words". The on-device AI only rewords these; it never adds advice, so a
/// missing or unavailable model just means the plain list is shown instead.
class WeekFacts {
  const WeekFacts({
    required this.name,
    required this.workouts,
    required this.planned,
    required this.minutes,
    required this.lastWeekWorkouts,
    this.highestPain,
    this.wins = const [],
    this.kid = false,
  });
  final String name;
  final int workouts;
  final int planned;
  final int minutes;
  final int lastWeekWorkouts;
  final int? highestPain;
  final List<String> wins;
  final bool kid;

  /// One short line per fact, always shown, and the only thing the AI is given.
  List<String> get lines => [
    if (workouts == 0)
      'No workouts this week. That is fine: a short one any day counts.'
    else
      '$workouts workout${workouts == 1 ? '' : 's'}${planned > 0 ? ' of $planned planned' : ''}, $minutes minutes in total.',
    if (lastWeekWorkouts > 0 || workouts > 0)
      workouts > lastWeekWorkouts
          ? 'More than last week ($lastWeekWorkouts).'
          : workouts == lastWeekWorkouts
          ? 'Same as last week.'
          : 'Last week was $lastWeekWorkouts. Every week is different.',
    if (highestPain != null) 'Highest pain you noted: $highestPain out of 10.',
    for (final w in wins.take(3)) 'Real-life win: $w',
  ];
}

WeekFacts weekFacts({
  required Profile profile,
  required List<WorkoutLog> logs,
  required List<PainCheck> pain,
  required List<RealWin> wins,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final from = today.subtract(const Duration(days: 6));
  final lastFrom = from.subtract(const Duration(days: 7));
  bool inWeek(DateTime d) => !d.isBefore(from) && !d.isAfter(now);
  bool inLast(DateTime d) => !d.isBefore(lastFrom) && d.isBefore(from);
  final week = logs.where((l) => inWeek(l.date)).toList();
  final p = pain.where((c) => inWeek(c.date)).map((c) => c.level).toList();
  return WeekFacts(
    name: profile.name,
    workouts: week.length,
    planned: profile.daysPerWeek,
    minutes: week.fold(0, (a, l) => a + l.minutes),
    lastWeekWorkouts: logs.where((l) => inLast(l.date)).length,
    highestPain: p.isEmpty ? null : p.reduce((a, b) => a > b ? a : b),
    wins: [for (final w in wins.where((w) => inWeek(w.date))) w.text],
    kid: profile.age < 13,
  );
}

/// The prompt for Gemini Nano. Facts only, no names, and a firm rule against adding medical advice.
String weekPrompt(WeekFacts f) {
  final reader = f.kid ? 'a child under 13, using very simple words' : 'an adult, using plain everyday words';
  return 'Write a warm, encouraging summary of 3 or 4 short sentences for $reader, about their exercise week. '
      'Use only these facts. Do not add numbers, medical advice, diet advice or new exercises. '
      'If pain is mentioned, only say to rest and tell a doctor or physio if it stays high. '
      'Never shame or compare to other people.\n\nFacts:\n${f.lines.map((l) => '- $l').join('\n')}';
}

/// Rejects a model answer that strays: too long, empty, or bringing in numbers that are not in the facts.
String? checkStory(String? answer, WeekFacts f) {
  final a = answer?.trim() ?? '';
  if (a.isEmpty || a.length > 700) return null;
  final allowed = RegExp(r'\d+').allMatches(f.lines.join(' ')).map((m) => m.group(0)).toSet();
  final used = RegExp(r'\d+').allMatches(a).map((m) => m.group(0));
  if (used.any((n) => !allowed.contains(n))) return null;
  return a;
}
