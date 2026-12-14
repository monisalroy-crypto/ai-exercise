import 'models.dart';

/// Monday of the week [d] is in, at midnight.
DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

/// Swaps whole days for this week only: each entry moves the day on `key` (a weekday, 1 = Monday) to `value`,
/// and the day that was on `value` takes its place. Used for "I can't make Tuesday, do it Thursday instead".
WeeklyPlan applyWeekMoves(WeeklyPlan plan, Map<int, int> moves) {
  if (moves.isEmpty) return plan;
  final byDay = {for (final d in plan.days) d.weekday: d};
  for (final m in moves.entries) {
    final a = byDay[m.key];
    final b = byDay[m.value];
    if (a == null || b == null || m.key == m.value) continue;
    byDay[m.value] = _on(a, m.value);
    byDay[m.key] = _on(b, m.key);
  }
  return WeeklyPlan(
    days: [for (var wd = 1; wd <= 7; wd++) ?byDay[wd]],
    notes: plan.notes,
    gentleOnly: plan.gentleOnly,
    blocked: plan.blocked,
    maxLevel: plan.maxLevel,
  );
}

PlanDay _on(PlanDay d, int weekday) => PlanDay(
  weekday: weekday,
  type: d.type,
  title: d.title,
  warmUp: d.warmUp,
  main: d.main,
  physio: d.physio,
  coolDown: d.coolDown,
);

/// Days a workout can be moved to: today or later this week, not a workout day already, and not straight
/// after another workout day when that can be helped (muscles like about 48 hours between hard sessions).
List<int> moveTargets(WeeklyPlan plan, int from, DateTime now) {
  final today = now.weekday;
  final types = {for (final d in plan.days) d.weekday: d.type};
  final free = [
    for (var wd = today; wd <= 7; wd++)
      if (wd != from && types[wd] != DayType.workout) wd,
  ];
  bool nextToWorkout(int wd) => types[wd - 1] == DayType.workout || types[wd + 1] == DayType.workout;
  final spaced = free.where((wd) => !nextToWorkout(wd)).toList();
  return spaced.isNotEmpty ? [...spaced, ...free.where((wd) => !spaced.contains(wd))] : free;
}

/// A named set of equipment, for example "Home", "Gym" or "Hotel".
class EquipmentSetup {
  const EquipmentSetup(this.name, this.equipment);
  final String name;
  final Set<Equipment> equipment;

  Map<String, dynamic> toJson() => {
    'name': name,
    'equipment': [for (final e in equipment) e.name],
  };

  static EquipmentSetup? fromJson(Map<dynamic, dynamic> j) {
    final name = '${j['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    return EquipmentSetup(name, {
      for (final e in (j['equipment'] as List?) ?? const []) ?Equipment.values.where((x) => x.name == e).firstOrNull,
    });
  }
}

/// Most setups a person can keep.
const maxEquipmentSetups = 6;
