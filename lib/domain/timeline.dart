import 'exercise_library.dart';
import 'models.dart';

/// One month of the lifetime record.
class TimelineMonth {
  TimelineMonth(this.month);
  final DateTime month;
  int workouts = 0;
  int minutes = 0;
  final List<String> events = [];
}

/// The person's whole history, month by month, newest first: workouts and minutes, first workout, new heaviest
/// weights, body scans, measurements and real-life wins. Built from what's already saved; nothing new is stored.
List<TimelineMonth> buildTimeline({
  required List<WorkoutLog> logs,
  List<DateTime> scans = const [],
  List<Measurement> measurements = const [],
  List<RealWin> wins = const [],
  List<OtherActivity> activities = const [],
}) {
  final months = <DateTime, TimelineMonth>{};
  TimelineMonth at(DateTime d) =>
      months.putIfAbsent(DateTime(d.year, d.month), () => TimelineMonth(DateTime(d.year, d.month)));
  final sorted = [...logs]..sort((a, b) => a.date.compareTo(b.date));
  final best = <String, double>{};
  for (final l in sorted) {
    final m = at(l.date);
    if (l.exerciseIds.isNotEmpty) m.workouts++;
    m.minutes += l.minutes;
    for (final e in l.loadsKg.entries) {
      if (e.value.isEmpty) continue;
      final kg = e.value.reduce((a, b) => a > b ? a : b);
      final before = best[e.key];
      if (before != null && kg > before) {
        m.events.add('New heaviest: ${exercisesById[e.key]?.name ?? e.key} ${_kg(kg)} kg (was ${_kg(before)} kg)');
      }
      if (before == null || kg > before) best[e.key] = kg;
    }
  }
  for (final a in activities) {
    at(a.date).minutes += a.minutes;
  }
  final firstWorkout = sorted.where((l) => l.exerciseIds.isNotEmpty).firstOrNull;
  if (firstWorkout != null) at(firstWorkout.date).events.insert(0, 'First workout in the app');
  for (final d in scans) {
    at(d).events.add('Body scan');
  }
  for (final m in measurements) {
    at(m.date).events.add('${m.name}: ${_kg(m.value)} ${m.unit}');
  }
  for (final w in wins) {
    at(w.date).events.add('Win: ${w.text}');
  }
  return months.values.toList()..sort((a, b) => b.month.compareTo(a.month));
}

String _kg(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Heaviest weight for each exercise: first time with a weight against the latest, for exercises done with a
/// weight at least twice up to [until]. Biggest change first.
List<({String id, double firstKg, DateTime firstDate, double lastKg, DateTime lastDate})> liftChanges(
  List<WorkoutLog> logs, {
  DateTime? until,
}) {
  final byId = <String, List<(DateTime, double)>>{};
  for (final l in logs) {
    if (until != null && !l.date.isBefore(until)) continue;
    for (final e in l.loadsKg.entries) {
      if (e.value.isEmpty) continue;
      byId.putIfAbsent(e.key, () => []).add((l.date, e.value.reduce((a, b) => a > b ? a : b)));
    }
  }
  final out = [
    for (final e in byId.entries)
      if (e.value.length >= 2)
        () {
          final s = [...e.value]..sort((a, b) => a.$1.compareTo(b.$1));
          return (id: e.key, firstKg: s.first.$2, firstDate: s.first.$1, lastKg: s.last.$2, lastDate: s.last.$1);
        }(),
  ];
  out.sort((a, b) => (b.lastKg - b.firstKg).compareTo(a.lastKg - a.firstKg));
  return out;
}
