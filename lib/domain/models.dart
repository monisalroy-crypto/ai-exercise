/// Core data types. Plain Dart so they are easy to test and store as JSON.
library;

enum Sex { female, male, other }

enum Goal { generalFitness, loseWeight, buildStrength, mobilityAndPain, stayActiveSenior }

enum Equipment { none, dumbbells, kettlebell, waterBottles, resistanceBand, pullUpBar, stairs, jumpRope, chair, mat }

/// Whether someone with [have] can do an exercise that needs [need].
/// Kettlebells and household weights (water bottles, a backpack) stand in for
/// dumbbells. Almost every home has a chair, so we assume one.
bool equipmentSatisfies(Set<Equipment> have, Equipment need) => switch (need) {
  Equipment.none || Equipment.chair => true,
  Equipment.dumbbells =>
    have.contains(Equipment.dumbbells) || have.contains(Equipment.kettlebell) || have.contains(Equipment.waterBottles),
  _ => have.contains(need),
};

enum AgeGroup { child, teen, adult, senior }

/// How the app looks for this person. [auto] picks from their age: kids' look under 13,
/// easy-to-read look from 65, standard otherwise. Changeable in Settings (DESIGN.md section 2).
enum AppLook { auto, kids, standard, easyRead }

extension ProfileLook on Profile {
  /// The look actually shown: the person's choice, or one picked from their age.
  AppLook get effectiveLook => look != AppLook.auto
      ? look
      : age < 13
      ? AppLook.kids
      : age >= 65
      ? AppLook.easyRead
      : AppLook.standard;
}

extension ProfileSitting on Profile {
  /// Every exercise must be done sitting: chosen in setup, or the person uses a wheelchair.
  bool get sitsOnly => seatedOnly || conditionIds.contains('wheelchair_user');
}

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
    this.seatedOnly = false,
    this.noNumbers = false,
    this.pauseDeficit = false,
    this.doctorCleared = false,
    this.pin,
    this.pausedExercises = const {},
    this.parentManaged = false,
    this.look = AppLook.auto,
    this.why = '',
    this.actionPlan = const ActionPlan(),
    this.safeMode = false,
    this.fallAnswers = const {},
    this.physioProgramme = const [],
    this.rehabGoal = '',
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

  /// Only exercises done sitting in a chair (for limited standing or balance).
  final bool seatedOnly;

  /// Hide calories, weight and body measurements (e.g. eating-disorder history).
  final bool noNumbers;

  /// "Life happened": unwell, pregnant or breastfeeding, so no calorie deficit.
  final bool pauseDeficit;

  /// The person confirmed a doctor said they can exercise (after a blocking answer).
  final bool doctorCleared;

  /// Salted PIN hash ("salt:hash"), or null for no PIN.
  final String? pin;

  /// Exercises paused after sharp pain, until the person says it was reviewed.
  final Set<String> pausedExercises;

  /// Exercises prescribed by the person's own physio. When set, they replace
  /// the app's general physio moves.
  final List<Prescribed> physioProgramme;
  final String rehabGoal;
  final bool parentManaged;
  final AppLook look;

  /// The person's own reason for exercising, shown back to them.
  final String why;
  final ActionPlan actionPlan;

  /// Set after a warning sign is reported; keeps the plan gentle until the
  /// person confirms they have seen a clinician.
  final bool safeMode;

  /// Fall-risk question id -> yes (for 65+).
  final Map<String, bool> fallAnswers;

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
    bool? seatedOnly,
    bool? noNumbers,
    bool? pauseDeficit,
    bool? doctorCleared,
    String? Function()? pin,
    Set<String>? pausedExercises,
    bool? parentManaged,
    AppLook? look,
    String? why,
    ActionPlan? actionPlan,
    bool? safeMode,
    Map<String, bool>? fallAnswers,
    List<Prescribed>? physioProgramme,
    String? rehabGoal,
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
      seatedOnly: seatedOnly ?? this.seatedOnly,
      noNumbers: noNumbers ?? this.noNumbers,
      pauseDeficit: pauseDeficit ?? this.pauseDeficit,
      doctorCleared: doctorCleared ?? this.doctorCleared,
      pin: pin != null ? pin() : this.pin,
      pausedExercises: pausedExercises ?? this.pausedExercises,
      parentManaged: parentManaged ?? this.parentManaged,
      look: look ?? this.look,
      why: why ?? this.why,
      actionPlan: actionPlan ?? this.actionPlan,
      safeMode: safeMode ?? this.safeMode,
      physioProgramme: physioProgramme ?? this.physioProgramme,
      rehabGoal: rehabGoal ?? this.rehabGoal,
      fallAnswers: fallAnswers ?? this.fallAnswers,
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
    'seatedOnly': seatedOnly,
    'noNumbers': noNumbers,
    'pauseDeficit': pauseDeficit,
    'doctorCleared': doctorCleared,
    'pin': pin,
    'pausedExercises': pausedExercises.toList(),
    'parentManaged': parentManaged,
    'look': look.name,
    'why': why,
    'actionPlan': actionPlan.toJson(),
    'safeMode': safeMode,
    'fallAnswers': fallAnswers,
    'physioProgramme': physioProgramme.map((x) => x.toJson()).toList(),
    'rehabGoal': rehabGoal,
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
    equipment: ((j['equipment'] as List?) ?? const []).map((e) => Equipment.values.byName(e as String)).toSet(),
    conditionIds: ((j['conditionIds'] as List?) ?? const []).cast<String>().toSet(),
    customConditions: ((j['customConditions'] as List?) ?? const []).cast<String>(),
    physioAreas: ((j['physioAreas'] as List?) ?? const []).map((e) => BodyArea.values.byName(e as String)).toSet(),
    safetyAnswers: Map<String, bool>.from((j['safetyAnswers'] as Map?) ?? const {}),
    simpleMode: j['simpleMode'] as bool? ?? false,
    seatedOnly: j['seatedOnly'] as bool? ?? false,
    noNumbers: j['noNumbers'] as bool? ?? false,
    pauseDeficit: j['pauseDeficit'] as bool? ?? false,
    doctorCleared: j['doctorCleared'] as bool? ?? false,
    pin: j['pin'] as String?,
    pausedExercises: {...((j['pausedExercises'] as List?) ?? const []).cast<String>()},
    parentManaged: j['parentManaged'] as bool? ?? false,
    look: AppLook.values.asNameMap()[j['look']] ?? AppLook.auto,
    why: j['why'] as String? ?? '',
    actionPlan: j['actionPlan'] == null ? const ActionPlan() : ActionPlan.fromJson(j['actionPlan'] as Map),
    safeMode: j['safeMode'] as bool? ?? false,
    fallAnswers: Map<String, bool>.from((j['fallAnswers'] as Map?) ?? const {}),
    physioProgramme: [for (final x in (j['physioProgramme'] as List?) ?? const []) Prescribed.fromJson(x as Map)],
    rehabGoal: j['rehabGoal'] as String? ?? '',
  );
}

enum ExerciseCategory { strength, cardio, balance, physio, mobility }

/// Movement traits used to filter out exercises that clash with a condition.
enum Trait {
  highImpact,

  /// Jumping, stamping or heel drops that load bones (WHO bone-strengthening; osteoporosis bone builder).
  boneImpact,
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
    this.seated = false,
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

  /// Done sitting on a chair, so it suits seated-only plans.
  final bool seated;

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

/// Temporary 24-hour plan override.
enum DayMode { normal, flareUp, travel }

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
  const WeeklyPlan({
    required this.days,
    required this.notes,
    required this.gentleOnly,
    this.blocked = false,
    this.maxLevel = 3,
  });
  final List<PlanDay> days;

  /// Workouts are on hold until a doctor's OK is confirmed.
  final bool blocked;

  /// Hardest exercise level allowed right now (1 gentle to 3 hard).
  final int maxLevel;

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
    this.carbsG = 0,
    this.fatG = 0,
    this.fibreG = 0,
    this.sugarG = 0,
    this.meal = 'Snack',
    this.micros = const {},
  });

  /// Salt, saturated fat, vitamins and minerals for this portion, by key in micros.dart. Empty when not known.
  final Map<String, double> micros;

  final String id;
  final DateTime date;
  final String name;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fibreG;
  final double sugarG;
  final String meal;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'name': name,
    'calories': calories,
    'proteinG': proteinG,
    'carbsG': carbsG,
    'fatG': fatG,
    'fibreG': fibreG,
    'sugarG': sugarG,
    'meal': meal,
    if (micros.isNotEmpty) 'micros': micros,
  };

  factory FoodEntry.fromJson(Map<dynamic, dynamic> j) {
    double g(String k) => (j[k] as num?)?.toDouble() ?? 0;
    return FoodEntry(
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      name: j['name'] as String,
      calories: (j['calories'] as num).toInt(),
      proteinG: g('proteinG'),
      carbsG: g('carbsG'),
      fatG: g('fatG'),
      fibreG: g('fibreG'),
      sugarG: g('sugarG'),
      meal: j['meal'] as String? ?? 'Snack',
      micros: {
        for (final e in ((j['micros'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
      },
    );
  }
}

class WorkoutLog {
  WorkoutLog({
    required this.id,
    required this.date,
    required this.exerciseIds,
    this.minutes = 0,
    this.formScores = const {},
    this.effort = const {},
    this.lighter = false,
    this.rpe,
    this.amounts = const {},
    this.loadsKg = const {},
    this.setReps = const {},
    this.setRir = const {},
    this.extraSets = const {},
    this.sideReps = const {},
    this.heartAvg,
    this.heartMax,
  });

  /// Average and highest heart rate (beats a minute) measured by the watch during the session, if any.
  final int? heartAvg;
  final int? heartMax;

  /// exercise id -> {'left': reps per set, 'right': reps per set}, when each side was logged apart.
  final Map<String, Map<String, List<int>>> sideReps;

  /// exercise id -> "how many more could you have done?" per working set (-1 = not answered).
  final Map<String, List<int>> setRir;

  /// exercise id -> warm-up and drop sets, as {kind, reps, kg}. Kept apart so they never count as bests.
  final Map<String, List<Map<String, dynamic>>> extraSets;

  /// exercise id -> reps actually done in each set (rep-based exercises).
  final Map<String, List<int>> setReps;

  final String id;
  final DateTime date;
  final List<String> exerciseIds;

  /// exercise id -> weight used in each set, in kg (dumbbells, kettlebell).
  final Map<String, List<double>> loadsKg;

  /// exercise id -> 'easy' | 'right' | 'hard' from "could you do 2 more?".
  final Map<String, String> effort;
  final bool lighter;

  /// "How hard was that?" after the session: 1 very easy to 5 too hard.
  final int? rpe;

  /// exercise id -> reps per set (or seconds held) done in this session.
  final Map<String, int> amounts;
  final int minutes;

  /// exercise id -> average form score 0..100 from the camera check.
  final Map<String, int> formScores;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'exerciseIds': exerciseIds,
    'minutes': minutes,
    'formScores': formScores,
    'effort': effort,
    'lighter': lighter,
    'rpe': rpe,
    'amounts': amounts,
    'loadsKg': loadsKg,
    'setReps': setReps,
    if (setRir.isNotEmpty) 'setRir': setRir,
    if (extraSets.isNotEmpty) 'extraSets': extraSets,
    if (sideReps.isNotEmpty) 'sideReps': sideReps,
    if (heartAvg != null) 'heartAvg': heartAvg,
    if (heartMax != null) 'heartMax': heartMax,
  };

  factory WorkoutLog.fromJson(Map<dynamic, dynamic> j) => WorkoutLog(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    exerciseIds: ((j['exerciseIds'] as List?) ?? const []).cast<String>(),
    minutes: (j['minutes'] as num?)?.toInt() ?? 0,
    formScores: Map<String, int>.from((j['formScores'] as Map?) ?? const {}),
    effort: Map<String, String>.from((j['effort'] as Map?) ?? const {}),
    lighter: j['lighter'] as bool? ?? false,
    rpe: (j['rpe'] as num?)?.toInt(),
    amounts: {for (final e in ((j['amounts'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
    loadsKg: {
      for (final e in ((j['loadsKg'] as Map?) ?? const {}).entries)
        e.key as String: [for (final v in e.value as List) (v as num).toDouble()],
    },
    setReps: {
      for (final e in ((j['setReps'] as Map?) ?? const {}).entries)
        e.key as String: [for (final v in e.value as List) (v as num).toInt()],
    },
    setRir: {
      for (final e in ((j['setRir'] as Map?) ?? const {}).entries)
        e.key as String: [for (final v in e.value as List) (v as num).toInt()],
    },
    extraSets: {
      for (final e in ((j['extraSets'] as Map?) ?? const {}).entries)
        e.key as String: [for (final v in (e.value as List).whereType<Map>()) Map<String, dynamic>.from(v)],
    },
    sideReps: {
      for (final e in ((j['sideReps'] as Map?) ?? const {}).entries)
        if (e.value is Map)
          e.key as String: {
            for (final s in (e.value as Map).entries)
              if (s.value is List) '${s.key}': [for (final v in s.value as List) (v as num).toInt()],
          },
    },
    heartAvg: (j['heartAvg'] as num?)?.toInt(),
    heartMax: (j['heartMax'] as num?)?.toInt(),
  );

  /// Heaviest weight used for an exercise in this session, in kg.
  double? heaviestKg(String exerciseId) {
    final l = loadsKg[exerciseId];
    return l == null || l.isEmpty ? null : l.reduce((a, b) => a > b ? a : b);
  }
}

/// If-then action plan: when, where, after what, and a backup for bad days.
class ActionPlan {
  const ActionPlan({this.when = '', this.where = '', this.anchor = '', this.backup = ''});
  final String when;
  final String where;
  final String anchor;
  final String backup;

  bool get isEmpty => when.isEmpty && where.isEmpty && anchor.isEmpty && backup.isEmpty;

  String get sentence {
    final parts = <String>[
      if (when.isNotEmpty) when,
      if (where.isNotEmpty) 'in the $where',
      if (anchor.isNotEmpty) 'after $anchor',
    ];
    final main = parts.isEmpty ? '' : 'I\'ll exercise ${parts.join(', ')}.';
    final b = backup.isEmpty ? '' : ' If that doesn\'t work, $backup.';
    return (main + b).trim();
  }

  Map<String, dynamic> toJson() => {'when': when, 'where': where, 'anchor': anchor, 'backup': backup};
  factory ActionPlan.fromJson(Map<dynamic, dynamic> j) => ActionPlan(
    when: j['when'] as String? ?? '',
    where: j['where'] as String? ?? '',
    anchor: j['anchor'] as String? ?? '',
    backup: j['backup'] as String? ?? '',
  );
}

/// Pain reported after a session, using the traffic-light rule.
enum PainKind { none, ache, sharp }

class PainCheck {
  PainCheck({required this.date, required this.level, this.kind = PainKind.ache, this.worseNextMorning = false});
  final DateTime date;

  /// 0..10.
  final int level;
  final PainKind kind;
  final bool worseNextMorning;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'level': level,
    'kind': kind.name,
    'worseNextMorning': worseNextMorning,
  };
  factory PainCheck.fromJson(Map<dynamic, dynamic> j) => PainCheck(
    date: DateTime.parse(j['date'] as String),
    level: (j['level'] as num).toInt(),
    kind: PainKind.values.byName(j['kind'] as String? ?? 'ache'),
    worseNextMorning: j['worseNextMorning'] as bool? ?? false,
  );
}

/// Activity done outside the app, such as a walk or gardening.
class OtherActivity {
  OtherActivity({required this.id, required this.date, required this.name, required this.minutes, this.meters});
  final String id;
  final DateTime date;
  final String name;
  final int minutes;

  /// Distance from GPS for walks, runs and rides, when the person turned tracking on.
  final double? meters;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'name': name,
    'minutes': minutes,
    'meters': ?meters,
  };
  factory OtherActivity.fromJson(Map<dynamic, dynamic> j) => OtherActivity(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    name: j['name'] as String,
    minutes: (j['minutes'] as num).toInt(),
    meters: (j['meters'] as num?)?.toDouble(),
  );
}

/// Something the person can do in daily life that got easier ("real-life win").
class RealWin {
  RealWin({required this.id, required this.date, required this.text});
  final String id;
  final DateTime date;
  final String text;

  Map<String, dynamic> toJson() => {'id': id, 'date': date.toIso8601String(), 'text': text};
  factory RealWin.fromJson(Map<dynamic, dynamic> j) =>
      RealWin(id: j['id'] as String, date: DateTime.parse(j['date'] as String), text: j['text'] as String);
}

/// Suggestions for the real-life wins picker.
const realWinIdeas = [
  'Climbed the stairs without stopping',
  'Carried the shopping easily',
  'Got up from the floor without help',
  'Played with the kids longer',
  'Walked further than before',
  'Slept better',
  'Less stiff in the morning',
  'Tied my shoes without pain',
];

/// One exercise from the person's physio programme, with the physio's dose.
class Prescribed {
  const Prescribed({required this.exerciseId, required this.sets, this.reps, this.seconds, this.note = ''});
  final String exerciseId;
  final int sets;
  final int? reps;
  final int? seconds;
  final String note;

  Map<String, dynamic> toJson() => {
    'exerciseId': exerciseId,
    'sets': sets,
    'reps': reps,
    'seconds': seconds,
    'note': note,
  };
  factory Prescribed.fromJson(Map<dynamic, dynamic> j) => Prescribed(
    exerciseId: j['exerciseId'] as String,
    sets: (j['sets'] as num).toInt(),
    reps: (j['reps'] as num?)?.toInt(),
    seconds: (j['seconds'] as num?)?.toInt(),
    note: j['note'] as String? ?? '',
  );
}

/// A movement measurement the person or their physio records, such as knee bend in degrees.
class Measurement {
  Measurement({required this.id, required this.date, required this.name, required this.value, required this.unit});
  final String id;
  final DateTime date;
  final String name;
  final double value;
  final String unit;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'name': name,
    'value': value,
    'unit': unit,
  };
  factory Measurement.fromJson(Map<dynamic, dynamic> j) => Measurement(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    name: j['name'] as String,
    value: (j['value'] as num).toDouble(),
    unit: j['unit'] as String,
  );
}

/// Common measurements a physio might ask for.
const measurementIdeas = [
  ('Knee bend', 'degrees'),
  ('Knee straightening', 'degrees'),
  ('Shoulder lift', 'degrees'),
  ('Toe touch reach', 'cm'),
  ('Single-leg stand', 'seconds'),
  ('Walk without pain', 'minutes'),
  ('Grip strength', 'kg'),
  ('5 chair rises', 'seconds'),
  // OARSI-recommended tests for knee and hip (Dobson et al. 2013).
  ('30-second chair stand', 'times'),
  ('40 m fast walk', 'seconds'),
  ('Stair climb, about 10 steps', 'seconds'),
  ('Blood pressure, top number', 'mmHg'),
  ('Blood pressure, bottom number', 'mmHg'),
];

/// Prefix for Patient-Specific Functional Scale ratings: "Activity: climb stairs", 0 (can't) to 10 (as before).
const activityScorePrefix = 'Activity: ';

/// A "talk to your doctor" note for a reading, or null. Wellness guidance, not a diagnosis.
/// Grip and chair-rise cut-offs: European sarcopenia group (EWGSOP2, 2019).
/// Blood pressure: 2025 AHA/ACC guideline home target below 130/80; 180/120 or more is an emergency level.
String? measurementNote(String name, double v, {required Sex sex}) {
  switch (name) {
    case 'Grip strength':
      final low = sex == Sex.male ? 27 : 16;
      return v < low ? 'Below $low kg: weaker grip can mean lower muscle strength. Talk to your doctor.' : null;
    case '5 chair rises':
      return v > 15 ? 'Over 15 seconds: legs may be getting weaker. Talk to your doctor or physio.' : null;
    case 'Blood pressure, top number':
      if (v >= 180) return _bpUrgent;
      return v >= 130 ? 'At or above 130: if your readings often look like this, talk to your doctor.' : null;
    case 'Blood pressure, bottom number':
      if (v >= 120) return _bpUrgent;
      return v >= 80 ? 'At or above 80: if your readings often look like this, talk to your doctor.' : null;
  }
  return null;
}

const _bpUrgent =
    'Very high. Rest 5 minutes and measure again. If it is still this high, call your doctor today. With chest '
    'pain, shortness of breath, weakness, trouble speaking or seeing, call the emergency number now.';

/// A body weight reading.
class WeightEntry {
  WeightEntry({required this.id, required this.date, required this.kg});
  final String id;
  final DateTime date;
  final double kg;

  Map<String, dynamic> toJson() => {'id': id, 'date': date.toIso8601String(), 'kg': kg};

  factory WeightEntry.fromJson(Map<dynamic, dynamic> j) =>
      WeightEntry(id: j['id'] as String, date: DateTime.parse(j['date'] as String), kg: (j['kg'] as num).toDouble());
}
