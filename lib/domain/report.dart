import 'exercise_library.dart';
import 'models.dart';
import 'safety.dart';

/// Summary of a week or month, for the reports screen and the PDF.
class PeriodReport {
  PeriodReport({
    required this.from,
    required this.to,
    required this.sessions,
    required this.planned,
    required this.activeMinutes,
    required this.strengthDays,
    required this.physioDone,
    required this.pains,
    required this.moods,
    required this.avgRpe,
    this.wins = const [],
  });

  final DateTime from;
  final DateTime to;
  final int sessions;
  final int planned;
  final int activeMinutes;
  final int strengthDays;

  /// Physio exercise id -> times done.
  final Map<String, int> physioDone;
  final List<PainCheck> pains;
  final Map<Mood, int> moods;
  final double? avgRpe;

  /// Real-life wins logged in the period.
  final List<RealWin> wins;

  /// Share of planned workout days done, 0..100.
  int get adherence => planned == 0 ? 0 : (sessions * 100 / planned).clamp(0, 100).round();

  double? get avgPain => pains.isEmpty ? null : pains.fold<int>(0, (s, p) => s + p.level) / pains.length;

  /// "down", "up" or "steady" comparing the first and second half of the period.
  String? get painTrend {
    if (pains.length < 4) return null;
    final sorted = [...pains]..sort((a, b) => a.date.compareTo(b.date));
    final half = sorted.length ~/ 2;
    double avg(Iterable<PainCheck> x) => x.fold<int>(0, (s, p) => s + p.level) / x.length;
    final d = avg(sorted.skip(half)) - avg(sorted.take(half));
    return d <= -1
        ? 'down'
        : d >= 1
        ? 'up'
        : 'steady';
  }
}

PeriodReport buildReport({
  required Profile profile,
  required List<WorkoutLog> logs,
  required List<PainCheck> pains,
  required List<(DateTime, Mood)> moods,
  required DateTime from,
  required DateTime to,
  List<RealWin> wins = const [],
}) {
  bool inRange(DateTime d) => !d.isBefore(from) && d.isBefore(to);
  final l = logs.where((x) => inRange(x.date)).toList();
  final days = l.map((x) => DateTime(x.date.year, x.date.month, x.date.day)).toSet();
  final strengthIds = {
    for (final e in exerciseLibrary)
      if (e.category == ExerciseCategory.strength) e.id,
  };
  final physioIds = {
    for (final e in exerciseLibrary)
      if (e.category == ExerciseCategory.physio) e.id,
  };
  final physio = <String, int>{};
  for (final x in l) {
    for (final id in x.exerciseIds.where(physioIds.contains)) {
      physio[id] = (physio[id] ?? 0) + 1;
    }
  }
  final weeks = (to.difference(from).inDays / 7).ceil().clamp(1, 1000);
  final rated = l.where((x) => x.rpe != null).toList();
  final moodCounts = <Mood, int>{};
  for (final (d, m) in moods) {
    if (inRange(d)) moodCounts[m] = (moodCounts[m] ?? 0) + 1;
  }
  return PeriodReport(
    from: from,
    to: to,
    sessions: days.length,
    planned: profile.daysPerWeek * weeks,
    activeMinutes: l.fold(0, (s, x) => s + x.minutes),
    strengthDays: l
        .where((x) => x.exerciseIds.any(strengthIds.contains))
        .map((x) => DateTime(x.date.year, x.date.month, x.date.day))
        .toSet()
        .length,
    physioDone: physio,
    pains: pains.where((p) => inRange(p.date)).toList(),
    moods: moodCounts,
    avgRpe: rated.isEmpty ? null : rated.fold<int>(0, (s, x) => s + x.rpe!) / rated.length,
    wins: wins.where((w) => inRange(w.date)).toList(),
  );
}
