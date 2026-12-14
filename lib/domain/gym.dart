import 'dart:math' as math;

import 'exercise_library.dart';
import 'models.dart';

// Gym tools: set types, reps in reserve, supersets and circuits, rest per exercise, weight suggestions,
// plateau spotting, planned easy weeks and the person's own exercises. Pure functions, so they can be tested.

/// The kind of an extra set. Working sets are the planned ones; warm-up and drop sets are extra and never count
/// toward personal bests or weight trends.
enum SetKind { warmUp, drop }

String setKindLabel(SetKind k) => switch (k) {
  SetKind.warmUp => 'Warm-up set',
  SetKind.drop => 'Drop set',
};

/// An extra (warm-up or drop) set, saved apart from the working sets.
class ExtraSet {
  const ExtraSet(this.kind, {this.reps, this.kg});
  final SetKind kind;
  final int? reps;
  final double? kg;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'reps': ?reps, 'kg': ?kg};

  static ExtraSet? fromJson(Object? j) {
    if (j is! Map) return null;
    final k = SetKind.values.where((v) => v.name == j['kind']).firstOrNull;
    if (k == null) return null;
    return ExtraSet(k, reps: (j['reps'] as num?)?.toInt(), kg: (j['kg'] as num?)?.toDouble());
  }
}

/// A drop set is about 20% lighter than the set before it, rounded to the weight step.
double dropSetKg(double kg, double stepKg) {
  final lighter = roundToStep(kg * 0.8, stepKg);
  return lighter >= kg ? math.max(stepKg, kg - stepKg) : math.max(stepKg, lighter);
}

/// A warm-up set uses about half the working weight.
double warmUpSetKg(double kg, double stepKg) => math.max(stepKg, roundToStep(kg * 0.5, stepKg));

double roundToStep(double kg, double stepKg) => (kg / stepKg).round() * stepKg;

// ---------------------------------------------------------------------------------------------------------------
// Reps in reserve: "How many more could you have done?" after a set.

/// Choices shown after a set. 4 means "4 or more".
const rirChoices = [0, 1, 2, 3, 4];

String rirLabel(int r) => r >= 4 ? '4+' : '$r';

/// Stored when the person didn't answer, so the list stays in step with the sets.
const rirUnknown = -1;

/// Who sees the reps-in-reserve question and set types: teenagers and adults (13+). Children keep it simple.
bool gymToolsAllowed(Profile p) => p.age >= 13;

// ---------------------------------------------------------------------------------------------------------------
// Supersets and circuits.

enum Grouping { oneAtATime, superset, circuit }

String groupingLabel(Grouping g) => switch (g) {
  Grouping.oneAtATime => 'One at a time',
  Grouping.superset => 'Pairs (superset)',
  Grouping.circuit => 'Circuit',
};

String groupingHelp(Grouping g) => switch (g) {
  Grouping.oneAtATime => 'Finish all sets of one exercise, then move on.',
  Grouping.superset => 'Two exercises back to back, then rest. Saves time.',
  Grouping.circuit => 'One set of each strength exercise in a row, rest, then go round again.',
};

/// One step of a session: a set of one exercise.
typedef SessionStep = ({int item, int set});

/// Strength moves done for reps or holds can be grouped. Warm-up, cardio, physio and stretches stay in order.
bool groupable(Exercise e) => e.category == ExerciseCategory.strength;

/// Runs of neighbouring groupable items, as [start, end) index pairs.
List<(int, int)> _runs(List<PlannedExercise> items) {
  final out = <(int, int)>[];
  var i = 0;
  while (i < items.length) {
    if (!groupable(items[i].exercise)) {
      i++;
      continue;
    }
    final s = i;
    while (i < items.length && groupable(items[i].exercise)) {
      i++;
    }
    out.add((s, i));
  }
  return out;
}

/// The groups the session will use: each group is a list of item indexes done in rounds.
List<List<int>> groupsFor(List<PlannedExercise> items, Grouping g) {
  final grouped = <int, List<int>>{};
  if (g != Grouping.oneAtATime) {
    for (final (s, e) in _runs(items)) {
      if (e - s < 2) continue;
      if (g == Grouping.circuit) {
        grouped[s] = [for (var i = s; i < e; i++) i];
      } else {
        for (var i = s; i + 1 < e; i += 2) {
          grouped[i] = [i, i + 1];
        }
      }
    }
  }
  final out = <List<int>>[];
  final used = <int>{};
  for (var i = 0; i < items.length; i++) {
    if (used.contains(i)) continue;
    final grp = grouped[i] ?? [i];
    used.addAll(grp);
    out.add(grp);
  }
  return out;
}

/// The order of sets for the whole session. In a group, the person does one set of each member, then goes round
/// again; members with fewer sets drop out of later rounds.
List<SessionStep> sessionOrder(List<PlannedExercise> items, Grouping g) {
  int sets(int i) => items[i].sets ?? items[i].exercise.sets;
  final out = <SessionStep>[];
  for (final grp in groupsFor(items, g)) {
    final rounds = grp.map(sets).fold(0, math.max);
    for (var r = 1; r <= rounds; r++) {
      for (final i in grp) {
        if (r <= sets(i)) out.add((item: i, set: r));
      }
    }
  }
  return out;
}

/// Whether to rest after step [pos]: after each set when done one at a time; in a group only at the end of a round.
/// No rest after the last set of the last group member (the next exercise starts with its own warm-up feel).
bool restAfter(List<SessionStep> order, int pos, List<List<int>> groups) {
  if (pos >= order.length - 1) return false;
  final now = order[pos];
  final next = order[pos + 1];
  final grp = groups.firstWhere((g) => g.contains(now.item), orElse: () => [now.item]);
  if (!grp.contains(next.item)) return false; // moving to a new exercise or group
  if (grp.length == 1) return true; // next set of the same exercise
  return next.set > now.set; // a new round starts
}

// ---------------------------------------------------------------------------------------------------------------
// Rest time per exercise.

/// Suggested rest between sets: longer for heavier strength work, short for gentle moves.
int defaultRestSeconds(Exercise e) {
  if (e.category != ExerciseCategory.strength) return 30;
  final weighted = e.equipment == Equipment.dumbbells || e.equipment == Equipment.kettlebell;
  if (weighted || e.level >= 3) return 90;
  return 60;
}

int clampRest(int s) => s.clamp(15, 300);

// ---------------------------------------------------------------------------------------------------------------
// Weight suggestions.

class WeightSuggestion {
  const WeightSuggestion(this.kg, this.reason, {this.change = 0});
  final double kg;
  final String reason;

  /// -1 lighter, 0 same, 1 heavier.
  final int change;
}

/// Suggests today's weight for an exercise from the last time it was done with a weight.
///
/// Heavier only when every working set reached the planned reps with at least 2 reps to spare (or the person said
/// "could do 2 more: yes, easily") and the camera form score, if any, was 70 or more. Lighter when form slipped or
/// reps fell short by 2 or more on average. Steps are small: one weight step under 20 kg, two steps above.
/// [allowHeavier] is false in safe mode, pacing, gentle-only plans, easy weeks and for under-16s. [comebackFactor]
/// is set in the first weeks back after a break (lib/domain/comeback.dart).
WeightSuggestion? suggestWeight(
  List<WorkoutLog> logs,
  String exerciseId, {
  required int? plannedReps,
  required double stepKg,
  bool allowHeavier = true,
  bool easyWeek = false,
  bool kettlebell = false,
  double? comebackFactor,
}) {
  WorkoutLog? last;
  for (final l in logs) {
    if ((l.loadsKg[exerciseId] ?? const []).isEmpty) continue;
    if (last == null || l.date.isAfter(last.date)) last = l;
  }
  if (last == null) return null;
  final loads = last.loadsKg[exerciseId]!;
  final lastKg = loads.last;
  if (comebackFactor != null) {
    return comebackFactor < 1
        ? WeightSuggestion(
            math.max(stepKg, roundToStep(lastKg * comebackFactor, stepKg)),
            'Back after a break: about ${((1 - comebackFactor) * 100).round()}% lighter than before, then build up.',
            change: -1,
          )
        : WeightSuggestion(lastKg, 'Back after a break: same weight as before, no step up yet.');
  }
  if (easyWeek) {
    return WeightSuggestion(
      math.max(stepKg, roundToStep(lastKg * 0.9, stepKg)),
      'Easy week: about 10% lighter than last time.',
      change: -1,
    );
  }
  final reps = last.setReps[exerciseId] ?? const <int>[];
  final rir = [
    for (final r in last.setRir[exerciseId] ?? const <int>[])
      if (r >= 0) r,
  ];
  final form = last.formScores[exerciseId];
  final effort = last.effort[exerciseId];
  final target = plannedReps;
  final hitAll = target == null || reps.isEmpty || reps.every((r) => r >= target);
  final shortBy = target == null || reps.isEmpty
      ? 0.0
      : reps.map((r) => math.max(0, target - r)).reduce((a, b) => a + b) / reps.length;

  if (form != null && form < 70) {
    return WeightSuggestion(
      math.max(stepKg, roundToStep(lastKg * 0.9, stepKg)),
      'Your form score was $form% last time, so go a little lighter and get the movement right.',
      change: -1,
    );
  }
  if (shortBy >= 2 || (rir.isNotEmpty && rir.every((r) => r == 0) && !hitAll)) {
    return WeightSuggestion(
      math.max(stepKg, roundToStep(lastKg * 0.9, stepKg)),
      'Last time the reps fell short, so try a little lighter.',
      change: -1,
    );
  }
  final spare = rir.isNotEmpty ? rir.reduce(math.min) >= 2 : effort == 'easy';
  if (hitAll && spare && allowHeavier) {
    if (kettlebell) {
      return WeightSuggestion(lastKg, 'That felt easy. Add 2 reps per set before moving to a heavier bell.');
    }
    final steps = lastKg < 20 ? 1 : 2;
    return WeightSuggestion(
      roundToStep(lastKg + steps * stepKg, stepKg),
      'You did every rep with some to spare last time, so try a small step up.',
      change: 1,
    );
  }
  return WeightSuggestion(
    lastKg,
    hitAll
        ? 'Same as last time. Aim for one more rep or smoother reps.'
        : 'Same as last time until all reps feel solid.',
  );
}

// ---------------------------------------------------------------------------------------------------------------
// Plateau spotting.

/// Score of one session for an exercise: estimated strength from the best set (weight x (1 + reps / 30)),
/// or the most reps or seconds when there's no weight.
double? sessionScore(WorkoutLog l, String id) {
  final reps = l.setReps[id] ?? const <int>[];
  final loads = l.loadsKg[id] ?? const <double>[];
  if (loads.isNotEmpty) {
    var best = 0.0;
    for (var i = 0; i < loads.length; i++) {
      final r = i < reps.length ? reps[i] : (l.amounts[id] ?? 1);
      best = math.max(best, loads[i] * (1 + r / 30));
    }
    return best;
  }
  if (reps.isNotEmpty) return reps.reduce(math.max).toDouble();
  return l.amounts[id]?.toDouble();
}

/// Exercises that haven't improved: done at least 4 times over at least 3 weeks in the last 8 weeks, and the best
/// of the last 2 weeks is no better than the best before that.
List<String> plateauedExercises(List<WorkoutLog> logs, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final since = today.subtract(const Duration(days: 56));
  final byId = <String, List<(DateTime, double)>>{};
  for (final l in logs) {
    if (l.date.isBefore(since)) continue;
    for (final id in l.exerciseIds) {
      final s = sessionScore(l, id);
      if (s != null) (byId[id] ??= []).add((l.date, s));
    }
  }
  final out = <String>[];
  final cut = today.subtract(const Duration(days: 14));
  for (final MapEntry(key: id, value: v) in byId.entries) {
    if (v.length < 4) continue;
    v.sort((a, b) => a.$1.compareTo(b.$1));
    if (v.last.$1.difference(v.first.$1).inDays < 21) continue;
    final recent = v.where((x) => !x.$1.isBefore(cut)).map((x) => x.$2);
    final before = v.where((x) => x.$1.isBefore(cut)).map((x) => x.$2);
    if (recent.isEmpty || before.isEmpty) continue;
    if (recent.reduce(math.max) <= before.reduce(math.max)) out.add(id);
  }
  out.sort();
  return out;
}

/// Ideas to get moving again, in plain words. Never "push through pain".
List<String> plateauTips(Exercise e) => [
  'Change the reps for 3 weeks: if you do 10, try 6 to 8 slower reps, or 12 to 15.',
  if (e.harderId != null) 'Try the harder version: ${exercisesById[e.harderId]?.name ?? 'next step'}.',
  'Take an easy week, then go again. Muscles often catch up after a lighter week.',
  'Check sleep, food and stress. Progress slows when they slip.',
];

// ---------------------------------------------------------------------------------------------------------------
// Planned easy weeks.

/// Every how many weeks an easy week comes: 0 = off.
const easyWeekChoices = [0, 4, 6];

String easyWeekLabel(int every) => every == 0 ? 'Off' : 'Every ${every}th week';

/// Default: every 4th week for 16+, off for younger people (their plans are already capped).
int defaultEasyWeekEvery(Profile p) => p.age >= 16 ? 4 : 0;

/// Week number since the first logged workout, starting at 1 (weeks run Monday to Sunday).
int trainingWeek(List<WorkoutLog> logs, DateTime now) {
  if (logs.isEmpty) return 1;
  final first = logs.map((l) => l.date).reduce((a, b) => a.isBefore(b) ? a : b);
  final mon = DateTime(first.year, first.month, first.day).subtract(Duration(days: first.weekday - 1));
  final today = DateTime(now.year, now.month, now.day);
  return today.difference(mon).inDays ~/ 7 + 1;
}

/// True in a planned easy week. Needs at least 3 weeks of training first.
bool isEasyWeek(List<WorkoutLog> logs, DateTime now, int every) {
  if (every <= 0) return false;
  final w = trainingWeek(logs, now);
  return w >= every && w % every == 0;
}

const easyWeekNote =
    'Easy week: about half the sets and a little lighter, so your body can catch up and come back stronger.';

/// Halves the main strength sets (at least 1). Warm-ups, physio, stretches and cardio stay the same.
WeeklyPlan applyEasyWeek(WeeklyPlan plan) {
  PlannedExercise ease(PlannedExercise p) {
    if (p.exercise.category != ExerciseCategory.strength) return p;
    final s = p.sets ?? p.exercise.sets;
    return PlannedExercise(p.exercise, sets: math.max(1, (s / 2).ceil()), reps: p.reps, seconds: p.seconds);
  }

  return WeeklyPlan(
    days: [
      for (final d in plan.days)
        PlanDay(
          weekday: d.weekday,
          type: d.type,
          title: d.title,
          warmUp: d.warmUp,
          main: d.main.map(ease).toList(),
          physio: d.physio,
          coolDown: d.coolDown,
        ),
    ],
    blocked: plan.blocked,
    maxLevel: plan.maxLevel,
    notes: [easyWeekNote, ...plan.notes],
    gentleOnly: plan.gentleOnly,
  );
}

// ---------------------------------------------------------------------------------------------------------------
// The person's own exercises.

const myExercisePrefix = 'my_';

bool isMyExercise(String id) => id.startsWith(myExercisePrefix);

/// An exercise the person made. It goes through the same safety checks as built-in ones, using the answers they
/// gave (jumping, kneeling or lying down, overhead, deep knee bend, body areas worked).
class MyExercise {
  const MyExercise({
    required this.id,
    required this.name,
    required this.category,
    this.steps = const [],
    this.sets = 3,
    this.reps,
    this.seconds,
    this.equipment = Equipment.none,
    this.seated = false,
    this.traits = const {},
    this.areas = const {},
    this.level = 2,
    this.restSeconds,
  });

  final String id;
  final String name;
  final ExerciseCategory category;
  final List<String> steps;
  final int sets;
  final int? reps;
  final int? seconds;
  final Equipment equipment;
  final bool seated;
  final Set<Trait> traits;
  final Set<BodyArea> areas;
  final int level;
  final int? restSeconds;

  /// Own exercises are for 13+: the app can't check them, so children use the built-in ones.
  Exercise toExercise() => Exercise(
    id: id,
    name: name,
    category: category,
    steps: steps.isEmpty ? const ['Your own exercise. Move slowly and stop if anything hurts.'] : steps,
    sets: sets.clamp(1, 10),
    reps: reps,
    seconds: reps == null ? (seconds ?? 30) : null,
    level: level.clamp(1, 3),
    traits: traits,
    areas: areas,
    minAge: 13,
    equipment: equipment,
    seated: seated,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.name,
    'steps': steps,
    'sets': sets,
    'reps': ?reps,
    'seconds': ?seconds,
    'equipment': equipment.name,
    'seated': seated,
    'traits': [for (final t in traits) t.name],
    'areas': [for (final a in areas) a.name],
    'level': level,
    'restSeconds': ?restSeconds,
  };

  static MyExercise? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    if (id is! String || !isMyExercise(id) || name is! String || name.trim().isEmpty) return null;
    T? byName<T extends Enum>(List<T> values, Object? n) => values.where((v) => v.name == n).firstOrNull;
    final reps = (j['reps'] as num?)?.toInt();
    final seconds = (j['seconds'] as num?)?.toInt();
    return MyExercise(
      id: id,
      name: name.trim(),
      category: byName(ExerciseCategory.values, j['category']) ?? ExerciseCategory.strength,
      steps: [for (final s in (j['steps'] as List?) ?? const []) '$s'],
      sets: ((j['sets'] as num?)?.toInt() ?? 3).clamp(1, 10),
      reps: reps,
      seconds: reps == null ? (seconds ?? 30) : null,
      equipment: byName(Equipment.values, j['equipment']) ?? Equipment.none,
      seated: j['seated'] == true,
      traits: {for (final t in (j['traits'] as List?) ?? const []) ?byName(Trait.values, t)},
      areas: {for (final a in (j['areas'] as List?) ?? const []) ?byName(BodyArea.values, a)},
      level: ((j['level'] as num?)?.toInt() ?? 2).clamp(1, 3),
      restSeconds: (j['restSeconds'] as num?)?.toInt(),
    );
  }
}

/// Puts the person's own exercises into the shared lookup, so sessions, history and favourites find them.
/// Removes ones that were deleted.
void registerMyExercises(List<MyExercise> mine) {
  exercisesById.removeWhere((id, _) => isMyExercise(id));
  for (final m in mine) {
    exercisesById[m.id] = m.toExercise();
  }
}
