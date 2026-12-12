import 'models.dart';

/// Everything logged for one exercise, for history and personal bests.
class ExerciseHistory {
  ExerciseHistory(this.exerciseId);
  final String exerciseId;
  final List<DateTime> dates = [];
  int? bestAmount;
  int? bestForm;
  DateTime? bestAmountDate;

  /// Heaviest weight used in any set, in kg.
  double? heaviestKg;
  DateTime? heaviestDate;

  DateTime? get last => dates.isEmpty ? null : dates.reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Groups app sessions by exercise, most recently done first.
List<ExerciseHistory> historyFrom(List<WorkoutLog> logs) {
  final byId = <String, ExerciseHistory>{};
  for (final l in logs) {
    for (final id in l.exerciseIds.toSet()) {
      final h = byId.putIfAbsent(id, () => ExerciseHistory(id));
      h.dates.add(l.date);
      final a = l.amounts[id];
      if (a != null && (h.bestAmount == null || a > h.bestAmount!)) {
        h.bestAmount = a;
        h.bestAmountDate = l.date;
      }
      final kg = l.heaviestKg(id);
      if (kg != null && (h.heaviestKg == null || kg > h.heaviestKg!)) {
        h.heaviestKg = kg;
        h.heaviestDate = l.date;
      }
      final f = l.formScores[id];
      if (f != null && (h.bestForm == null || f > h.bestForm!)) h.bestForm = f;
    }
  }
  return byId.values.toList()..sort((a, b) => b.last!.compareTo(a.last!));
}

/// A personal best set in this session, compared with all earlier sessions.
List<String> newBestsIn(WorkoutLog session, List<WorkoutLog> earlier) {
  final before = {for (final h in historyFrom(earlier)) h.exerciseId: h};
  return [
    for (final MapEntry(key: id, value: amount) in session.amounts.entries)
      if (before[id]?.bestAmount case final b? when amount > b) id,
  ];
}
