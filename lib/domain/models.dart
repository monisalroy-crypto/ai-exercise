/// Core data types. Plain Dart so they are easy to test and store as JSON.
library;

enum Sex { female, male, other }

enum Goal { generalFitness, loseWeight, buildStrength, mobilityAndPain, stayActiveSenior }

enum Equipment {
  none,
  dumbbells,
  kettlebell,
  waterBottles,
  resistanceBand,
  pullUpBar,
  stairs,
  jumpRope,
  chair,
  mat,
}

/// Whether someone with [have] can do an exercise that needs [need].
/// Kettlebells and household weights (water bottles, a backpack) stand in for
/// dumbbells. Almost every home has a chair, so we assume one.
bool equipmentSatisfies(Set<Equipment> have, Equipment need) => switch (need) {
  Equipment.none || Equipment.chair => true,
  Equipment.dumbbells =>
    have.contains(Equipment.dumbbells) ||
        have.contains(Equipment.kettlebell) ||
        have.contains(Equipment.waterBottles),
  _ => have.contains(need),
};

enum AgeGroup { child, teen, adult, senior }

AgeGroup ageGroupFor(int age) {
  if (age < 13) return AgeGroup.child;
  if (age < 18) return AgeGroup.teen;
  if (age < 65) return AgeGroup.adult;
  return AgeGroup.senior;
}

/// Body areas used for physiotherapy routines.
enum BodyArea { knee, hip, lowerBack, shoulder, neck, ankle, wrist }

class Profile {
  Profile({
    required this.id,
    required this.name,
    required this.age,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    this.daysPerWeek = 3,
    this.equipment = const {Equipment.none},
    this.conditionIds = const {},
    this.customConditions = const [],
    this.physioAreas = const {},
    this.safetyAnswers = const {},
    this.simpleMode = false,
    this.parentManaged = false,
  });

  final String id;
  final String name;
  final int age;
  final Sex sex;
  final double heightCm;
  final double weightKg;
  final Goal goal;
  final int daysPerWeek;
  final Set<Equipment> equipment;
  final Set<String> conditionIds;
  final List<String> customConditions;
  final Set<BodyArea> physioAreas;

  /// Safety question id -> answered yes.
  final Map<String, bool> safetyAnswers;
  final bool simpleMode;
  final bool parentManaged;

  AgeGroup get ageGroup => ageGroupFor(age);

  Profile copyWith({
    String? name,
    int? age,
    Sex? sex,
    double? heightCm,
    double? weightKg,
    Goal? goal,
    int? daysPerWeek,
    Set<Equipment>? equipment,
    Set<String>? conditionIds,
    List<String>? customConditions,
    Set<BodyArea>? physioAreas,
    Map<String, bool>? safetyAnswers,
    bool? simpleMode,
    bool? parentManaged,
  }) {
    return Profile(
      id: id,
      name: name ?? this.name,
      age: age ?? this.age,
      sex: sex ?? this.sex,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      goal: goal ?? this.goal,
      daysPerWeek: daysPerWeek ?? this.daysPerWeek,
      equipment: equipment ?? this.equipment,
      conditionIds: conditionIds ?? this.conditionIds,
      customConditions: customConditions ?? this.customConditions,
      physioAreas: physioAreas ?? this.physioAreas,
      safetyAnswers: safetyAnswers ?? this.safetyAnswers,
      simpleMode: simpleMode ?? this.simpleMode,
      parentManaged: parentManaged ?? this.parentManaged,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'sex': sex.name,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'goal': goal.name,
    'daysPerWeek': daysPerWeek,
    'equipment': equipment.map((e) => e.name).toList(),
    'conditionIds': conditionIds.toList(),
    'customConditions': customConditions,
    'physioAreas': physioAreas.map((e) => e.name).toList(),
    'safetyAnswers': safetyAnswers,
    'simpleMode': simpleMode,
    'parentManaged': parentManaged,
  };

  factory Profile.fromJson(Map<dynamic, dynamic> j) => Profile(
    id: j['id'] as String,
    name: j['name'] as String,
    age: (j['age'] as num).toInt(),
    sex: Sex.values.byName(j['sex'] as String),
    heightCm: (j['heightCm'] as num).toDouble(),
    weightKg: (j['weightKg'] as num).toDouble(),
    goal: Goal.values.byName(j['goal'] as String),
    daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 3,
    equipment: ((j['equipment'] as List?) ?? const [])
        .map((e) => Equipment.values.byName(e as String))
        .toSet(),
    conditionIds: ((j['conditionIds'] as List?) ?? const []).cast<String>().toSet(),
    customConditions: ((j['customConditions'] as List?) ?? const []).cast<String>(),
    physioAreas: ((j['physioAreas'] as List?) ?? const [])
        .map((e) => BodyArea.values.byName(e as String))
        .toSet(),
    safetyAnswers: Map<String, bool>.from((j['safetyAnswers'] as Map?) ?? const {}),
    simpleMode: j['simpleMode'] as bool? ?? false,
    parentManaged: j['parentManaged'] as bool? ?? false,
  );
}

enum ExerciseCategory { strength, cardio, balance, physio, mobility }

/// Movement traits used to filter out exercises that clash with a condition.
enum Trait {
  highImpact,
  deepKneeBend,
  kneeLoad,
  spinalFlexion,
  spinalExtension,
  overhead,
  wristLoad,
  lyingOnBack,
  lyingOnFront,
  highIntensity,
  balanceChallenge,
  floorWork,
  breathHoldRisk,
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    required this.steps,
    this.sets = 2,
    this.reps,
    this.seconds,
    this.level = 1,
    this.traits = const {},
    this.areas = const {},
    this.formCheck,
    this.minAge = 6,
    this.equipment = Equipment.none,
    this.easierId,
    this.harderId,
  }) : assert(reps != null || seconds != null);

  final String id;
  final String name;
  final ExerciseCategory category;
  final List<String> steps;
  final int sets;
  final int? reps;
  final int? seconds;

  /// 1 = gentle, 2 = moderate, 3 = hard.
  final int level;
  final Set<Trait> traits;

  /// Body areas a physio or mobility exercise targets.
  final Set<BodyArea> areas;

  /// Id of the camera form-check rule, if this exercise supports it.
  final String? formCheck;
  final int minAge;
  final Equipment equipment;
  final String? easierId;
  final String? harderId;

  String get dose => reps != null ? '$sets × $reps reps' : '$sets × ${seconds}s';
}

class PlannedExercise {
  const PlannedExercise(this.exercise, {this.sets, this.reps, this.seconds});
  final Exercise exercise;
  final int? sets;
  final int? reps;
  final int? seconds;

  String get dose {
    final s = sets ?? exercise.sets;
    final r = reps ?? exercise.reps;
    final t = seconds ?? exercise.seconds;
    return r != null ? '$s × $r reps' : '$s × ${t}s';
  }
}

enum DayType { workout, physioOnly, rest }

class PlanDay {
  const PlanDay({
    required this.weekday,
    required this.type,
    required this.title,
    this.warmUp = const [],
    this.main = const [],
    this.physio = const [],
    this.coolDown = const [],
  });

  /// 1 = Monday ... 7 = Sunday (matches DateTime.weekday).
  final int weekday;
  final DayType type;
  final String title;
  final List<PlannedExercise> warmUp;
  final List<PlannedExercise> main;
  final List<PlannedExercise> physio;
  final List<PlannedExercise> coolDown;

  List<PlannedExercise> get all => [...warmUp, ...main, ...physio, ...coolDown];
}

class WeeklyPlan {
  const WeeklyPlan({required this.days, required this.notes, required this.gentleOnly});
  final List<PlanDay> days;

  /// Safety and personalisation notes shown above the plan.
  final List<String> notes;
  final bool gentleOnly;

  PlanDay forWeekday(int weekday) => days.firstWhere((d) => d.weekday == weekday);
}

class FoodEntry {
  FoodEntry({
    required this.id,
    required this.date,
    required this.name,
    required this.calories,
    this.proteinG = 0,
    this.meal = 'Snack',
  });

  final String id;
  final DateTime date;
  final String name;
  final int calories;
  final double proteinG;
  final String meal;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'name': name,
    'calories': calories,
    'proteinG': proteinG,
    'meal': meal,
  };

  factory FoodEntry.fromJson(Map<dynamic, dynamic> j) => FoodEntry(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    name: j['name'] as String,
    calories: (j['calories'] as num).toInt(),
    proteinG: (j['proteinG'] as num?)?.toDouble() ?? 0,
    meal: j['meal'] as String? ?? 'Snack',
  );
}

class WorkoutLog {
  WorkoutLog({
    required this.id,
    required this.date,
    required this.exerciseIds,
    this.minutes = 0,
    this.formScores = const {},
  });

  final String id;
  final DateTime date;
  final List<String> exerciseIds;
  final int minutes;

  /// exercise id -> average form score 0..100 from the camera check.
  final Map<String, int> formScores;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'exerciseIds': exerciseIds,
    'minutes': minutes,
    'formScores': formScores,
  };

  factory WorkoutLog.fromJson(Map<dynamic, dynamic> j) => WorkoutLog(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    exerciseIds: ((j['exerciseIds'] as List?) ?? const []).cast<String>(),
    minutes: (j['minutes'] as num?)?.toInt() ?? 0,
    formScores: Map<String, int>.from((j['formScores'] as Map?) ?? const {}),
  );
}
