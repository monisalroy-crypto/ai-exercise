import 'package:intl/intl.dart';

import 'exercise_library.dart';
import 'models.dart';
import 'trends.dart' show kgPerLb;

/// Spreadsheet (CSV) export of your records, and import of workout history from other apps' CSV exports.

String _cell(Object? v) {
  final s = v == null ? '' : (v is double ? (v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2)) : '$v');
  return s.contains(RegExp('[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String toCsv(List<List<Object?>> rows) => rows.map((r) => r.map(_cell).join(',')).join('\r\n');

String _date(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d);

String _name(String id) => exercisesById[id]?.name ?? id;

/// One row per set: date, exercise, set number, reps, weight.
String workoutSetsCsv(List<WorkoutLog> logs) => toCsv([
  ['date', 'exercise', 'set', 'reps', 'weight_kg'],
  for (final l in logs..sort((a, b) => a.date.compareTo(b.date)))
    for (final id in l.exerciseIds)
      if (l.setReps[id] case final reps? when reps.isNotEmpty)
        for (var i = 0; i < reps.length; i++)
          [_date(l.date), _name(id), i + 1, reps[i], (l.loadsKg[id]?.length ?? 0) > i ? l.loadsKg[id]![i] : null]
      else
        [_date(l.date), _name(id), null, l.amounts[id], null],
]);

/// One row per session.
String sessionsCsv(List<WorkoutLog> logs) => toCsv([
  ['date', 'minutes', 'exercises', 'how_hard_1_to_5'],
  for (final l in logs..sort((a, b) => a.date.compareTo(b.date)))
    [_date(l.date), l.minutes, l.exerciseIds.map(_name).join('; '), l.rpe],
]);

String foodCsv(List<FoodEntry> food) => toCsv([
  ['date', 'meal', 'food', 'calories', 'protein_g', 'carbs_g', 'fat_g', 'fibre_g', 'sugar_g'],
  for (final f in food..sort((a, b) => a.date.compareTo(b.date)))
    [_date(f.date), f.meal, f.name, f.calories, f.proteinG, f.carbsG, f.fatG, f.fibreG, f.sugarG],
]);

String weightsCsv(List<WeightEntry> w) => toCsv([
  ['date', 'weight_kg'],
  for (final e in w..sort((a, b) => a.date.compareTo(b.date))) [_date(e.date), e.kg],
]);

String measurementsCsv(List<Measurement> m) => toCsv([
  ['date', 'measurement', 'value', 'unit'],
  for (final e in m..sort((a, b) => a.date.compareTo(b.date))) [_date(e.date), e.name, e.value, e.unit],
]);

/// Splits CSV text into rows. Handles quotes, doubled quotes, and comma or semicolon separators.
List<List<String>> parseCsv(String text) {
  final t = text.startsWith('﻿') ? text.substring(1) : text;
  final firstLine = t.split('\n').first;
  final sep = ';'.allMatches(firstLine).length > ','.allMatches(firstLine).length ? ';' : ',';
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < t.length; i++) {
    final c = t[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < t.length && t[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == sep) {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < t.length && t[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      if (row.any((x) => x.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(c);
    }
  }
  row.add(cell.toString());
  if (row.any((x) => x.trim().isNotEmpty)) rows.add(row);
  return rows;
}

final _dateFormats = [
  DateFormat('yyyy-MM-dd HH:mm:ss'),
  DateFormat('yyyy-MM-dd HH:mm'),
  DateFormat('d MMM yyyy, HH:mm'),
  DateFormat('d MMM yyyy HH:mm'),
  DateFormat('MMM d, yyyy, HH:mm'),
  DateFormat('MMM d, yyyy HH:mm'),
  DateFormat('yyyy-MM-dd'),
  DateFormat('dd/MM/yyyy HH:mm'),
  DateFormat('dd/MM/yyyy'),
];

DateTime? parseFlexibleDate(String s) {
  final v = s.trim();
  if (v.isEmpty) return null;
  final iso = DateTime.tryParse(v);
  if (iso != null) return iso.isUtc ? iso.toLocal() : iso;
  final noZone = v.replaceAll(RegExp(r'\s*[+-]\d{4}$'), '');
  for (final f in _dateFormats) {
    try {
      return f.parseStrict(noZone);
    } catch (_) {}
  }
  return null;
}

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .replaceAll(RegExp(r'\b(the|a|an|with|of)\b'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Finds the app's exercise for another app's exercise name, or null.
String? matchExercise(String name) {
  final n = _norm(name);
  if (n.isEmpty) return null;
  for (final e in exercisesById.values) {
    if (_norm(e.name) == n) return e.id;
  }
  final words = n.split(' ').toSet();
  String? best;
  var bestScore = 0.0;
  for (final e in exercisesById.values) {
    final w = _norm(e.name).split(' ').toSet();
    final score = w.intersection(words).length / w.union(words).length;
    if (score > bestScore) {
      bestScore = score;
      best = e.id;
    }
  }
  return bestScore >= 0.6 ? best : null;
}

/// What an import found.
class WorkoutImport {
  const WorkoutImport({required this.logs, required this.unmatched, required this.sets, required this.skippedRows});
  final List<WorkoutLog> logs;

  /// Exercise names with no match in the app: imported as the person's own exercises.
  final Set<String> unmatched;
  final int sets;
  final int skippedRows;
}

/// Reads workout history from a CSV with a header row (Strong, Hevy and similar apps, or this app's own
/// "workout sets" export). [lb]: weights without a unit are in pounds. [idFor] maps an unmatched name to the id
/// of the own exercise made for it.
WorkoutImport importWorkoutsCsv(String text, {bool lb = false, required String Function(String name) idFor}) {
  final rows = parseCsv(text);
  if (rows.length < 2) return const WorkoutImport(logs: [], unmatched: {}, sets: 0, skippedRows: 0);
  final head = [for (final h in rows.first) h.trim().toLowerCase()];
  int? col(List<String> names) {
    for (final n in names) {
      final i = head.indexOf(n);
      if (i >= 0) return i;
    }
    return null;
  }

  final cDate = col(['date', 'start_time', 'start time', 'workout date']);
  final cName = col(['exercise', 'exercise name', 'exercise_title', 'exercise title']);
  final cWorkout = col(['workout name', 'title', 'workout']);
  final cReps = col(['reps']);
  final cKg = col(['weight_kg', 'weight (kg)', 'weight kg']);
  final cLb = col(['weight_lbs', 'weight_lb', 'weight (lbs)', 'weight (lb)', 'weight lbs']);
  final cWeight = col(['weight']);
  final cUnit = col(['weight unit', 'unit']);
  final cSecs = col(['seconds', 'duration_seconds', 'duration (seconds)']);
  final cMinutes = col(['minutes']);
  final cDuration = col(['duration']);
  if (cDate == null || cName == null) {
    return WorkoutImport(logs: const [], unmatched: const {}, sets: 0, skippedRows: rows.length - 1);
  }

  String at(List<String> r, int? i) => i == null || i >= r.length ? '' : r[i].trim();
  double? num(String s) => double.tryParse(s.replaceAll(',', '.'));

  final groups = <String, ({DateTime date, List<(String, int?, double?, int?)> sets, int minutes})>{};
  final unmatched = <String>{};
  var skipped = 0;
  var count = 0;
  for (final r in rows.skip(1)) {
    final date = parseFlexibleDate(at(r, cDate));
    final name = at(r, cName);
    if (date == null || name.isEmpty) {
      skipped++;
      continue;
    }
    var id = matchExercise(name);
    if (id == null) {
      unmatched.add(name);
      id = idFor(name);
    }
    final reps = num(at(r, cReps))?.round();
    double? kg;
    if (num(at(r, cKg)) case final v?) {
      kg = v;
    } else if (num(at(r, cLb)) case final v?) {
      kg = v * kgPerLb;
    } else if (num(at(r, cWeight)) case final v?) {
      final unit = at(r, cUnit).toLowerCase();
      kg = unit.startsWith('lb') || (unit.isEmpty && lb) ? v * kgPerLb : v;
    }
    if (kg != null && kg <= 0) kg = null;
    final secs = num(at(r, cSecs))?.round();
    final key = '${date.toIso8601String()}|${at(r, cWorkout)}';
    var minutes = num(at(r, cMinutes))?.round() ?? 0;
    final dur = at(r, cDuration);
    if (minutes == 0 && dur.isNotEmpty) minutes = _durationMinutes(dur);
    final g = groups[key] ?? (date: date, sets: <(String, int?, double?, int?)>[], minutes: minutes);
    g.sets.add((id, reps, kg, secs));
    groups[key] = g;
    count++;
  }

  final logs = <WorkoutLog>[];
  for (final g in groups.values) {
    final ids = <String>[];
    final setReps = <String, List<int>>{};
    final loads = <String, List<double>>{};
    final amounts = <String, int>{};
    for (final (id, reps, kg, secs) in g.sets) {
      if (!ids.contains(id)) ids.add(id);
      if (reps != null && reps > 0) {
        (setReps[id] ??= []).add(reps);
        if (kg != null) (loads[id] ??= []).add(double.parse(kg.toStringAsFixed(2)));
      }
      final amount = reps ?? secs;
      if (amount != null && amount > (amounts[id] ?? 0)) amounts[id] = amount;
    }
    // Weights only line up with sets when every set had one.
    loads.removeWhere((id, l) => l.length != setReps[id]?.length);
    logs.add(
      WorkoutLog(
        id: 'import:${g.date.millisecondsSinceEpoch}:${ids.length}',
        date: g.date,
        exerciseIds: ids,
        minutes: g.minutes,
        setReps: setReps,
        loadsKg: loads,
        amounts: amounts,
      ),
    );
  }
  logs.sort((a, b) => a.date.compareTo(b.date));
  return WorkoutImport(logs: logs, unmatched: unmatched, sets: count, skippedRows: skipped);
}

/// "1h 5m", "45m", "01:05:00" or "3900" (seconds) to minutes.
int _durationMinutes(String s) {
  final hm = RegExp(r'(?:(\d+)\s*h)?\s*(?:(\d+)\s*m)?').firstMatch(s);
  if (hm != null && (hm.group(1) != null || hm.group(2) != null)) {
    return (int.tryParse(hm.group(1) ?? '0') ?? 0) * 60 + (int.tryParse(hm.group(2) ?? '0') ?? 0);
  }
  final parts = s.split(':');
  if (parts.length == 3) return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  final secs = int.tryParse(s);
  return secs == null ? 0 : (secs / 60).round();
}
