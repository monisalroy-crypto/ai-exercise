import 'conditions.dart';
import 'exercise_library.dart';
import 'rotation.dart';
import 'models.dart';
import 'programs.dart';
import 'progression.dart';
import 'readiness.dart';
import 'safety.dart';
import 'safety_screen.dart';
import 'stretching.dart';

/// Builds a weekly plan from a profile. Pure function, so it is unit tested.
class PlanBuilder {
  PlanBuilder({List<Exercise>? library}) : library = library ?? exerciseLibrary;

  final List<Exercise> library;

  static const _workoutDayPatterns = <int, List<int>>{
    1: [3],
    2: [2, 5],
    3: [1, 3, 5],
    4: [1, 2, 4, 5],
    5: [1, 2, 3, 5, 6],
    6: [1, 2, 3, 4, 5, 6],
  };

  /// [easier] lowers difficulty after recent pain. [swaps] replaces an
  /// exercise id with the person's chosen alternative.
  /// [dayMode] is a temporary 24-hour override: a flare-up day is gentle and
  /// low impact, a travel day uses no equipment.
  WeeklyPlan build(
    Profile p, {
    bool easier = false,
    Map<String, String> swaps = const {},
    DayMode dayMode = DayMode.normal,
    Progress progress = Progress.same,
    Readiness readiness = Readiness.ready,
    Program? program,
    int programWeek = 1,
    bool rotate = false,
  }) {
    if (dayMode == DayMode.travel) p = p.copyWith(equipment: const {Equipment.none});
    final flare = dayMode == DayMode.flareUp;
    final picked = p.conditionIds.map(conditionById).whereType<Condition>().toList();
    final safety = evaluateSafety(p.safetyAnswers);
    final recovery = readiness == Readiness.recovery;
    final tired = readiness == Readiness.easier;
    final gentle = p.safeMode || flare || recovery || safety.gentleOnly || picked.any((c) => c.gentleOnly);
    final fallRisk = p.age >= 65 && atFallRisk(p.fallAnswers);

    final avoid = <Trait>{for (final c in picked) ...c.avoid};
    final group = p.ageGroup;
    if (group == AgeGroup.senior) avoid.addAll({Trait.highImpact, Trait.highIntensity});
    if (group == AgeGroup.child) avoid.addAll({Trait.highIntensity, Trait.breathHoldRisk});
    if (gentle) avoid.addAll({Trait.highImpact, Trait.highIntensity, Trait.breathHoldRisk});
    if (easier || tired) avoid.addAll({Trait.highImpact, Trait.highIntensity});

    final baseLevel = switch ((gentle, group, p.goal)) {
      (true, _, _) => 1,
      (_, AgeGroup.senior, _) => 1,
      (_, _, Goal.mobilityAndPain) => 1,
      (_, AgeGroup.child, _) => 2,
      (_, _, Goal.buildStrength) => 3,
      _ => 2,
    };
    final down = easier || tired || progress == Progress.easier;
    final up = progress == Progress.harder && !gentle && !easier && !tired && dayMode == DayMode.normal;
    final maxLevel = down && baseLevel > 1
        ? baseLevel - 1
        : up && group != AgeGroup.child
        ? (baseLevel + 1).clamp(1, 3)
        : baseLevel;
    int more(int v) => up ? (v * 1.15).round().clamp(v + 1, v + 5) : v;

    bool allowed(Exercise e) =>
        !p.pausedExercises.contains(e.id) &&
        e.minAge <= p.age &&
        e.traits.intersection(avoid).isEmpty &&
        equipmentSatisfies(p.equipment, e.equipment) &&
        (!p.sitsOnly || e.seated);

    bool allowedAtLevel(Exercise e) => allowed(e) && e.level <= maxLevel;

    // Ready-made programs keep their own moves; automatic plans swap paired moves every second block.
    final rotateNow = rotate && program == null;
    var rotated = false;
    Exercise? pickBest(List<String> idsHardestFirst) {
      for (final id in idsHardestFirst) {
        final e = exercisesById[id];
        if (e != null && allowedAtLevel(e)) {
          if (rotateNow && rotationPartners[e.id] != null) {
            final other = exercisesById[rotationPartners[e.id]];
            if (other != null && allowedAtLevel(other)) {
              rotated = true;
              return other;
            }
          }
          return e;
        }
      }
      return null;
    }

    PlannedExercise dose(Exercise e) {
      if (group == AgeGroup.child) {
        return PlannedExercise(
          e,
          sets: e.sets > 2 ? 2 : e.sets,
          reps: e.reps == null ? null : (e.reps! > 10 ? 10 : e.reps),
          seconds: e.seconds == null ? null : (e.seconds! > 15 ? 15 : e.seconds),
        );
      }
      if (!up) return PlannedExercise(e);
      return PlannedExercise(
        e,
        reps: e.reps == null ? null : more(e.reps!),
        seconds: e.seconds == null ? null : more(e.seconds!),
      );
    }

    final physioAreas = <BodyArea>{...p.physioAreas, for (final c in picked) ...c.suggestPhysio};
    final physio = <PlannedExercise>[];
    // The person's own physio programme replaces the general moves.
    // Their physio chose these, so the plan's level and pain-area limits don't apply, but the safety limits in
    // suitsPrescribed do. Anything left out is named in the notes.
    final prescribedOk = suitsPrescribed(p, gentle: gentle);
    final physioLeftOut = <Exercise>[
      for (final x in p.physioProgramme)
        if (exercisesById[x.exerciseId] case final e? when !p.pausedExercises.contains(e.id) && !prescribedOk(e)) e,
    ];
    final ownProgramme = p.physioProgramme.where((x) {
      final e = exercisesById[x.exerciseId];
      return e != null && prescribedOk(e);
    });
    for (final x in ownProgramme) {
      physio.add(PlannedExercise(exercisesById[x.exerciseId]!, sets: x.sets, reps: x.reps, seconds: x.seconds));
    }
    for (final area in BodyArea.values.where((a) => p.physioProgramme.isEmpty && physioAreas.contains(a))) {
      final options = library
          .where((e) => e.category == ExerciseCategory.physio && e.areas.contains(area))
          .where(allowed)
          .take(2);
      for (final e in options) {
        if (!physio.any((x) => x.exercise.id == e.id)) physio.add(dose(e));
      }
    }

    // Rest and recovery days get whole-body stretches. Workout days get a
    // warm-up and cool-down matched to the muscles that session works.
    final mobility = library.where((e) => e.category == ExerciseCategory.mobility && allowed(e)).toList();
    final restStretches = <PlannedExercise>[
      for (final chain in restDayStretches)
        if (chain.map((id) => exercisesById[id]).nonNulls.where(allowed).firstOrNull case final e?) dose(e),
    ];
    final coolDown = restStretches.length >= 2 ? restStretches : mobility.take(3).map(dose).toList();

    final warm = pickBest(['march', 'step_touch', 'seated_march']);
    List<PlannedExercise> warmUpFor(List<PlannedExercise> session) => [
      if (warm != null) dose(warm),
      for (final e in matchedWarmUp(session.map((x) => x.exercise), allowed)) stretchDose(e, age: p.age),
    ];
    List<PlannedExercise> coolDownFor(List<PlannedExercise> session) {
      final picked = matchedCoolDown(
        session.map((x) => x.exercise),
        allowed,
        count: p.goal == Goal.mobilityAndPain ? 4 : 3,
      );
      return picked.length >= 2 ? picked.map(dose).toList() : coolDown;
    }

    final main = <PlannedExercise>[];
    void add(Exercise? e) {
      if (e != null && !main.any((x) => x.exercise.id == e.id)) main.add(dose(e));
    }

    if (p.sitsOnly) {
      add(pickBest(['seated_knee_extension']));
      add(pickBest(['seated_arm_press']));
      add(pickBest(['seated_row_squeeze']));
      add(pickBest(['seated_heel_toe_raise']));
      if (p.goal != Goal.mobilityAndPain) add(pickBest(['seated_punches']));
    } else if (p.goal == Goal.mobilityAndPain) {
      add(pickBest(['sit_to_stand']));
      add(pickBest(['glute_bridge']));
      add(pickBest(['bird_dog']));
      add(pickBest(['wall_pushup']));
    } else {
      add(pickBest(['goblet_squat', 'squat', 'sit_to_stand']));
      add(pickBest(['pushup', 'knee_pushup', 'wall_pushup']));
      add(pickBest(['glute_bridge']));
      add(pickBest(['plank', 'bird_dog']));
      add(pickBest(['db_rdl']));
      add(pickBest(['db_row', 'band_row', 'dead_hang']));
      add(pickBest(['db_shoulder_press']));
      add(pickBest(['lunge', 'step_up', 'calf_raise']));
      if (p.goal == Goal.loseWeight || p.goal == Goal.generalFitness) {
        add(pickBest(['jump_rope', 'high_knees', 'jumping_jacks', 'step_touch']));
      }
    }
    final balanceExtras = <Exercise>[];
    if (!p.sitsOnly &&
        (group == AgeGroup.senior ||
            fallRisk ||
            p.goal == Goal.stayActiveSenior ||
            picked.any((c) => c.id == 'balance'))) {
      for (final id in ['single_leg_stand', 'heel_toe_walk', 'side_leg_raise']) {
        final e = exercisesById[id]!;
        if (allowed(e)) {
          add(e);
          balanceExtras.add(e);
        }
      }
    }

    // Splits: with 4 or more workout days, each day works some muscle groups
    // and lets the others recover (about 48 hours or more before the same
    // muscles are trained hard again). With 1 to 3 days, full-body sessions
    // spaced across the week work best. Gentle, seated, pain-focused, child
    // and senior plans stay full-body and simple.
    final cardioIds = (p.goal == Goal.loseWeight || p.goal == Goal.generalFitness)
        ? ['jump_rope', 'high_knees', 'jumping_jacks', 'step_touch']
        : <String>[];
    List<PlannedExercise> session(List<List<String>> chains) {
      final out = <PlannedExercise>[];
      for (final chain in [...chains, if (cardioIds.isNotEmpty) cardioIds]) {
        final e = pickBest(chain);
        if (e != null && !out.any((x) => x.exercise.id == e.id)) out.add(dose(e));
      }
      for (final e in balanceExtras) {
        if (!out.any((x) => x.exercise.id == e.id)) out.add(dose(e));
      }
      return out;
    }

    final days = (p.daysPerWeek.clamp(1, 6));
    final canSplit =
        days >= 4 &&
        !gentle &&
        !p.sitsOnly &&
        p.goal != Goal.mobilityAndPain &&
        (group == AgeGroup.adult || group == AgeGroup.teen);
    final squat = ['goblet_squat', 'squat', 'sit_to_stand'];
    final push = ['pushup', 'knee_pushup', 'wall_pushup'];
    final row = ['db_row', 'band_row'];
    final hinge = ['db_rdl', 'kb_swing'];
    final singleLeg = ['lunge', 'reverse_lunge', 'split_squat', 'step_up'];
    final core = ['plank', 'bird_dog'];
    final splitSessions = <(String, List<PlannedExercise>)>[
      if (canSplit && days == 4) ...[
        (
          'Upper body',
          session([
            push,
            row,
            ['db_shoulder_press'],
            ['pull_up', 'dead_hang', 'band_face_pull', 'band_pull_apart'],
            ['db_curl'],
            core,
          ]),
        ),
        (
          'Lower body',
          session([
            squat,
            hinge,
            ['glute_bridge'],
            singleLeg,
            ['calf_raise'],
            ['dead_bug', 'side_plank'],
          ]),
        ),
      ] else if (canSplit) ...[
        (
          'Chest, shoulders and triceps',
          session([
            push,
            ['db_floor_press'],
            ['db_shoulder_press'],
            ['db_lateral_raise'],
            ['db_overhead_triceps', 'chair_dip'],
            ['side_plank'],
          ]),
        ),
        (
          'Legs and glutes',
          session([
            squat,
            hinge,
            singleLeg,
            ['glute_bridge'],
            ['calf_raise'],
          ]),
        ),
        (
          'Back, core and arms',
          session([
            row,
            ['pull_up', 'dead_hang'],
            ['band_face_pull', 'band_pull_apart', 'superman'],
            ['db_curl', 'db_hammer_curl'],
            core,
            ['dead_bug'],
          ]),
        ),
      ],
    ];
    // Only split if every day has enough to do with this person's equipment.
    final useSplit = splitSessions.isNotEmpty && splitSessions.every((x) => x.$2.length >= 4);

    // A ready-made program replaces the automatic sessions. Each chain still
    // goes through the same safety checks; reps rise a little every two weeks
    // unless today is meant to be easier.
    final steady = !gentle && !easier && !tired && group != AgeGroup.child && !p.sitsOnly;
    final bump = steady && program != null ? ((programWeek - 1) ~/ 2).clamp(0, 3) : 0;
    PlannedExercise progDose(Exercise e) {
      final base = dose(e);
      if (bump == 0) return base;
      return PlannedExercise(
        e,
        sets: base.sets,
        reps: (base.reps ?? e.reps) == null ? null : (base.reps ?? e.reps)! + 2 * bump,
        seconds: (base.seconds ?? e.seconds) == null ? null : (base.seconds ?? e.seconds)! + 5 * bump,
      );
    }

    final programSessions = <(String, List<PlannedExercise>)>[
      if (program != null)
        for (final ps in program.sessions)
          (
            ps.title,
            [
              for (final e in {for (final chain in ps.chains) ?pickBest(chain), ...balanceExtras}) progDose(e),
            ],
          ),
    ];
    final useProgram =
        programSessions.isNotEmpty &&
        program!.level <= maxLevel.clamp(baseLevel, 3) &&
        programSessions.every((x) => x.$2.length >= 3);
    final sessions = useProgram ? programSessions : (useSplit ? splitSessions : null);

    final workoutDays = _workoutDayPatterns[useProgram ? program.daysPerWeek : days]!;
    // Apply the person's own exercise swaps, if still safe.
    // A swap must pass the same checks as the exercise it replaces,
    // including the difficulty level for main exercises.
    List<PlannedExercise> swapped(List<PlannedExercise> list, bool Function(Exercise) ok) => [
      for (final x in list)
        if (swaps[x.exercise.id] case final id? when exercisesById[id] != null && ok(exercisesById[id]!))
          dose(exercisesById[id]!)
        else
          x,
    ];
    final mainFinal = swapped(main, allowedAtLevel);
    List<PlannedExercise> mainFor(int wd) =>
        sessions != null ? swapped(sessions[workoutDays.indexOf(wd) % sessions.length].$2, allowedAtLevel) : mainFinal;
    final plan = <PlanDay>[
      for (var wd = 1; wd <= 7; wd++)
        if (workoutDays.contains(wd))
          PlanDay(
            weekday: wd,
            type: DayType.workout,
            title: sessions != null
                ? sessions[workoutDays.indexOf(wd) % sessions.length].$1
                : gentle
                ? 'Gentle workout'
                : 'Workout',
            warmUp: warmUpFor(mainFor(wd)),
            main: sessions != null ? mainFor(wd) : main,
            physio: physio,
            coolDown: coolDownFor(mainFor(wd)),
          )
        else if (physio.isNotEmpty)
          PlanDay(
            weekday: wd,
            type: DayType.physioOnly,
            title: 'Physio and recovery',
            physio: physio,
            coolDown: coolDown,
          )
        else
          PlanDay(weekday: wd, type: DayType.rest, title: 'Rest and stretch', coolDown: coolDown),
    ];

    final physioFinal = p.physioProgramme.isEmpty ? swapped(physio, allowed) : [...physio];
    main
      ..clear()
      ..addAll(mainFinal);
    physio
      ..clear()
      ..addAll(physioFinal);

    final notes = <String>[
      if (p.safeMode)
        'Safe mode is on because you reported a warning sign. Only gentle movement until you\'ve seen a clinician.',
      if (safety.worthShowing) safety.message,
      if (flare) 'Flare-up day: everything is gentle and low impact for 24 hours. Rest is fine too.',
      if (dayMode == DayMode.travel) 'Travel day: no equipment needed for 24 hours.',
      if (recovery && !flare) 'Recovery day from your morning check: gentle moves only. Rest is fine too.',
      if (tired) 'A bit easier today because your morning check shows you\'re run down.',
      if (useProgram) 'Program: ${program.title}, week ${programWeek.clamp(1, program.weeks)} of ${program.weeks}.',
      if (program != null && !useProgram)
        'Your program "${program.title}" doesn\'t suit you today, so this is your usual plan.',
      if (useSplit && !useProgram && days == 4)
        'Upper and lower body on alternate workout days, so each part of the body gets rest in between.',
      if (useSplit && !useProgram && days > 4)
        'Each workout day trains different muscles (chest and shoulders, legs, back and arms), '
            'so each group rests at least two days before working again.',
      if (up) 'Stepping up a little: your recent sessions felt easy. Rate each session so the app can keep adjusting.',
      if (rotated) rotationNote,
      if (progress == Progress.easier && !easier) 'A bit easier this week: your last sessions felt too hard.',
      if (easier) 'Easier this week because of the pain you reported. It goes back up when the pain settles.',
      if (p.conditionIds.contains('wheelchair_user'))
        'Wheelchair plan: every exercise is done sitting. Put the brakes on for everything except pushing, and '
            'shift your weight every 15 minutes.'
      else if (p.sitsOnly)
        'Seated plan: every exercise is done sitting on a sturdy chair without wheels.',
      if (fallRisk) 'Balance training is in every session to help prevent falls. Keep a sturdy chair close by.',
      if (gentle && !safety.worthShowing && !flare && !recovery && !p.safeMode)
        'Your plan is gentle because of a condition you chose. Get medical advice before doing more.',
      for (final c in picked)
        if (c.note != null) c.note!,
      if (p.physioProgramme.isNotEmpty) ...[
        'Physio moves are from your physio\'s programme. Follow their advice on pain and progress.',
        ?leftOutNote(physioLeftOut, 'your physio'),
      ] else if (physio.isNotEmpty)
        'Physio moves are general. If you have a physiotherapist, add their programme in Physio mode.',
      if (group == AgeGroup.child) 'Keep it fun and short. An adult should supervise.',
      if (group == AgeGroup.senior) 'Keep a sturdy chair or wall close by for balance.',
      'Stop any exercise that causes sharp pain, dizziness or chest pain.',
    ];

    if (safety.clearanceNeeded && !p.doctorCleared) {
      return WeeklyPlan(
        days: [for (var wd = 1; wd <= 7; wd++) PlanDay(weekday: wd, type: DayType.rest, title: 'On hold')],
        notes: [safety.message],
        gentleOnly: true,
        blocked: true,
        maxLevel: 1,
      );
    }
    return WeeklyPlan(days: plan, notes: notes, gentleOnly: gentle, maxLevel: maxLevel);
  }
}

/// Safe alternatives for an exercise: same category, allowed for this person.
List<Exercise> alternativesFor(Profile p, Exercise e, {List<Exercise>? library}) {
  final lib = library ?? exerciseLibrary;
  final plan = PlanBuilder(library: lib).build(p);
  final inPlan = {for (final d in plan.days) ...d.all.map((x) => x.exercise.id)};
  final picked = p.conditionIds.map(conditionById).whereType<Condition>();
  final avoid = <Trait>{for (final c in picked) ...c.avoid};
  return lib
      .where(
        (x) =>
            x.id != e.id &&
            x.category == e.category &&
            !inPlan.contains(x.id) &&
            x.minAge <= p.age &&
            x.traits.intersection(avoid).isEmpty &&
            x.level <= plan.maxLevel &&
            !p.pausedExercises.contains(x.id) &&
            equipmentSatisfies(p.equipment, x.equipment) &&
            (!p.sitsOnly || x.seated) &&
            (e.areas.isEmpty || x.areas.intersection(e.areas).isNotEmpty || e.category != ExerciseCategory.physio),
      )
      .toList();
}

/// Whether an exercise suits this person on a normal day: their age,
/// conditions, safety answers, equipment and seated-only setting. The same
/// checks the weekly plan uses, without the day-to-day difficulty level.
bool Function(Exercise) suitsPerson(Profile p) {
  final picked = p.conditionIds.map(conditionById).whereType<Condition>().toList();
  final safety = evaluateSafety(p.safetyAnswers);
  final gentle = p.safeMode || safety.gentleOnly || picked.any((c) => c.gentleOnly);
  final avoid = <Trait>{for (final c in picked) ...c.avoid};
  final group = p.ageGroup;
  if (group == AgeGroup.senior) avoid.addAll({Trait.highImpact, Trait.highIntensity});
  if (group == AgeGroup.child) avoid.addAll({Trait.highIntensity, Trait.breathHoldRisk});
  if (gentle) avoid.addAll({Trait.highImpact, Trait.highIntensity, Trait.breathHoldRisk});
  final blocked = safety.clearanceNeeded && !p.doctorCleared;
  return (e) =>
      !blocked &&
      (!gentle || e.level == 1) &&
      !p.pausedExercises.contains(e.id) &&
      e.minAge <= p.age &&
      e.traits.intersection(avoid).isEmpty &&
      equipmentSatisfies(p.equipment, e.equipment) &&
      (!p.sitsOnly || e.seated);
}

/// Checks for moves a coach or physio prescribed. The professional chooses the difficulty and may work on a
/// painful area on purpose, so the plan's level and pain-area limits don't apply. These always do: the exercise's
/// minimum age, equipment, seated-only, pain pauses, children's limits, gentle-only days, and the movement limits
/// of heart, blood pressure, bone, pregnancy, breathing and balance conditions.
bool Function(Exercise) suitsPrescribed(Profile p, {bool gentle = false}) {
  final picked = p.conditionIds.map(conditionById).whereType<Condition>().toList();
  final safety = evaluateSafety(p.safetyAnswers);
  final avoid = <Trait>{for (final c in picked.where((c) => c.strict)) ...c.avoid};
  if (p.ageGroup == AgeGroup.child) avoid.addAll({Trait.highIntensity, Trait.breathHoldRisk});
  if (gentle || p.safeMode || safety.gentleOnly || picked.any((c) => c.gentleOnly)) {
    avoid.addAll({Trait.highImpact, Trait.highIntensity, Trait.breathHoldRisk});
  }
  return (e) =>
      !p.pausedExercises.contains(e.id) &&
      e.minAge <= p.age &&
      e.traits.intersection(avoid).isEmpty &&
      equipmentSatisfies(p.equipment, e.equipment) &&
      (!p.sitsOnly || e.seated);
}

/// A plain note naming prescribed moves the safety checks left out, or null if none were.
String? leftOutNote(Iterable<Exercise> left, String who) {
  final names = {for (final e in left) e.name}.toList();
  if (names.isEmpty) return null;
  return 'Left out of the plan from $who for safety, because of your health answers, age, equipment or '
      'settings: ${names.join(', ')}. Ask $who for a different move.';
}

/// Whether a ready-made program suits this person on a normal day.
bool programFits(Profile p, Program program) =>
    PlanBuilder().build(p, program: program).notes.any((n) => n.startsWith('Program: '));

/// The week's workout days as a calendar file (.ics) the person can add to Google Calendar or any calendar
/// app. One weekly repeating event per workout day, for 8 weeks, at [hour]:[minute].
String planToIcs(WeeklyPlan plan, {required DateTime from, int hour = 18, int minute = 0, int minutes = 30}) {
  String two(int v) => v.toString().padLeft(2, '0');
  String local(DateTime d) => '${d.year}${two(d.month)}${two(d.day)}T${two(d.hour)}${two(d.minute)}00';
  const days = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
  final stamp = DateTime.now().toUtc();
  final b = StringBuffer('BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//AI Exercise//Plan//EN\r\nCALSCALE:GREGORIAN\r\n');
  for (final d in plan.days.where((d) => d.all.isNotEmpty)) {
    final first = from.add(Duration(days: (d.weekday - from.weekday) % 7));
    final start = DateTime(first.year, first.month, first.day, hour, minute);
    final end = start.add(Duration(minutes: minutes));
    b
      ..write('BEGIN:VEVENT\r\n')
      ..write('UID:ai-exercise-${d.weekday}-${local(start)}@ai-exercise\r\n')
      ..write('DTSTAMP:${local(stamp)}Z\r\n')
      ..write('DTSTART:${local(start)}\r\n')
      ..write('DTEND:${local(end)}\r\n')
      ..write('RRULE:FREQ=WEEKLY;COUNT=8;BYDAY=${days[d.weekday - 1]}\r\n')
      ..write('SUMMARY:Workout: ${d.title.replaceAll(RegExp(r'[,;\\]'), ' ')}\r\n')
      ..write('DESCRIPTION:Open AI Exercise to start.\r\n')
      ..write('END:VEVENT\r\n');
  }
  b.write('END:VCALENDAR\r\n');
  return b.toString();
}
