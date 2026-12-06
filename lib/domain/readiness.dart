import 'models.dart';

/// Answers to the 10-second morning check. 0 = poor, 1 = okay, 2 = good.
class ReadinessCheck {
  const ReadinessCheck({required this.date, required this.sleep, required this.soreness, required this.energy});
  final DateTime date;
  final int sleep;

  /// 2 = not sore, 1 = a bit sore, 0 = very sore.
  final int soreness;
  final int energy;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'sleep': sleep,
    'soreness': soreness,
    'energy': energy,
  };
  factory ReadinessCheck.fromJson(Map<dynamic, dynamic> j) => ReadinessCheck(
    date: DateTime.parse(j['date'] as String),
    sleep: (j['sleep'] as num).toInt(),
    soreness: (j['soreness'] as num).toInt(),
    energy: (j['energy'] as num).toInt(),
  );
}

enum Readiness { ready, easier, recovery }

/// A wellness estimate, not a medical measure. Starts from how the person
/// feels, then allows for a hard session yesterday or several days in a row.
Readiness readinessFor(ReadinessCheck c, List<WorkoutLog> logs, {DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime day(int back) => DateTime(today.year, today.month, today.day - back);
  bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  var score = c.sleep + c.soreness + c.energy;
  if (logs.any((l) => sameDay(l.date, day(1)) && (l.rpe ?? 0) >= 4)) score--;
  if ([1, 2, 3].every((b) => logs.any((l) => sameDay(l.date, day(b))))) score--;
  if (c.soreness == 0 || score <= 2) return Readiness.recovery;
  return score >= 5 ? Readiness.ready : Readiness.easier;
}

String readinessTitle(Readiness r) => switch (r) {
  Readiness.ready => 'Ready to go',
  Readiness.easier => 'Take it a bit easier today',
  Readiness.recovery => 'Recovery day',
};

String readinessDetail(Readiness r) => switch (r) {
  Readiness.ready => 'Your plan is unchanged. Enjoy it.',
  Readiness.easier => 'Today\'s session uses easier versions and skips high-intensity moves.',
  Readiness.recovery => 'Gentle moves only today. Rest is fine too, and it still counts as part of the plan.',
};
