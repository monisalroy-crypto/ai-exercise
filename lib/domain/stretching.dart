import 'exercise_library.dart';
import 'models.dart';
import 'muscles.dart';

/// A short, ready-made stretch and mobility routine (morning, desk break,
/// bedtime, before or after a workout...).
class StretchRoutine {
  const StretchRoutine({
    required this.id,
    required this.title,
    required this.blurb,
    required this.minutes,
    required this.chains,
  });
  final String id;
  final String title;
  final String blurb;

  /// Rough length, for the label on the button.
  final int minutes;

  /// Each chain is exercise ids in order of preference; the routine uses the
  /// first one that suits the person (age, conditions, equipment, seated-only).
  /// Every chain ends with a chair option where one exists, so seated-only
  /// people get a full routine too.
  final List<List<String>> chains;
}

const stretchRoutines = <StretchRoutine>[
  StretchRoutine(
    id: 'morning',
    title: 'Morning wake-up',
    blurb: 'Gentle moves to loosen up after sleep.',
    minutes: 5,
    chains: [
      ['march', 'seated_march'],
      ['arm_circles', 'seated_arm_circles'],
      ['cat_cow', 'seated_cat_cow'],
      ['trunk_turns', 'seated_twist'],
      ['standing_side_reach', 'seated_side_stretch'],
      ['hip_flexor_stretch', 'seated_hip_flexor_stretch'],
      ['calf_stretch', 'ankle_circles'],
    ],
  ),
  StretchRoutine(
    id: 'desk',
    title: 'Desk break',
    blurb: 'All done sitting. For long spells at a desk, screen or wheel.',
    minutes: 4,
    chains: [
      ['chin_tuck'],
      ['seated_neck_side_stretch'],
      ['shoulder_shrug'],
      ['seated_chest_opener'],
      ['upper_back_stretch'],
      ['seated_twist'],
      ['wrist_flex_stretch'],
      ['wrist_extensor_stretch'],
      ['ankle_circles'],
    ],
  ),
  StretchRoutine(
    id: 'bedtime',
    title: 'Bedtime wind-down',
    blurb: 'Slow, easy stretches to help you relax before sleep.',
    minutes: 6,
    chains: [
      ['childs_pose', 'seated_forward_reach'],
      ['knee_rolls', 'seated_twist'],
      ['lying_figure4_stretch', 'figure4_stretch'],
      ['supine_hamstring_stretch', 'hamstring_stretch'],
      ['knee_to_chest', 'seated_cat_cow'],
      ['seated_neck_side_stretch'],
    ],
  ),
  StretchRoutine(
    id: 'before',
    title: 'Before a workout',
    blurb: 'Moving warm-up: gets the heart going and the joints ready.',
    minutes: 5,
    chains: [
      ['march', 'seated_march'],
      ['arm_circles', 'seated_arm_circles'],
      ['hip_circles', 'seated_cat_cow'],
      ['leg_swings', 'standing_knee_hug', 'seated_march'],
      ['trunk_turns', 'seated_twist'],
      ['step_touch', 'seated_punches'],
    ],
  ),
  StretchRoutine(
    id: 'after',
    title: 'After a workout',
    blurb: 'Whole-body cool-down stretches, held still.',
    minutes: 6,
    chains: [
      ['standing_quad_stretch', 'prone_quad_stretch', 'seated_knee_extension'],
      ['hamstring_stretch'],
      ['calf_stretch', 'ankle_circles'],
      ['hip_flexor_stretch', 'seated_hip_flexor_stretch'],
      ['figure4_stretch'],
      ['chest_stretch', 'seated_chest_opener'],
      ['cross_body_stretch'],
    ],
  ),
  StretchRoutine(
    id: 'back_hips',
    title: 'Lower back and hips',
    blurb: 'For stiff hips and a tight lower back, such as after sitting.',
    minutes: 6,
    chains: [
      ['cat_cow', 'seated_cat_cow'],
      ['knee_rolls', 'seated_twist'],
      ['lying_figure4_stretch', 'figure4_stretch'],
      ['kneeling_hip_flexor_stretch', 'hip_flexor_stretch', 'seated_hip_flexor_stretch'],
      ['butterfly_stretch', 'side_lunge_stretch', 'seated_forward_reach'],
      ['childs_pose', 'seated_forward_reach'],
    ],
  ),
  StretchRoutine(
    id: 'neck_shoulders',
    title: 'Neck and shoulders',
    blurb: 'Eases a stiff neck and tight shoulders.',
    minutes: 5,
    chains: [
      ['chin_tuck'],
      ['seated_neck_side_stretch'],
      ['shoulder_shrug'],
      ['thread_the_needle', 'upper_back_stretch'],
      ['wall_lean_stretch', 'seated_chest_opener'],
      ['cross_body_stretch'],
      ['triceps_stretch'],
    ],
  ),
  StretchRoutine(
    id: 'legs',
    title: 'Legs after walking',
    blurb: 'For legs that feel tight after a walk, run or a long day on your feet.',
    minutes: 5,
    chains: [
      ['calf_stretch', 'ankle_circles'],
      ['standing_quad_stretch', 'prone_quad_stretch'],
      ['hamstring_stretch'],
      ['hip_flexor_stretch', 'seated_hip_flexor_stretch'],
      ['side_lunge_stretch', 'butterfly_stretch'],
      ['figure4_stretch'],
    ],
  ),
  StretchRoutine(
    id: 'sport_warmup',
    title: 'Sport warm-up (fewer injuries)',
    blurb:
        'Before football, netball, basketball or any running sport, 2 or 3 times a week: running drills, strength, '
        'landing and balance. Warm-ups like this (FIFA 11+) cut injuries by about 30% in trials.',
    minutes: 20,
    chains: [
      ['jog_drills', 'march'],
      ['side_shuffle', 'step_touch'],
      ['leg_swings'],
      ['plank', 'incline_plank'],
      ['side_plank', 'bird_dog'],
      ['nordic_hamstring', 'single_leg_bridge', 'glute_bridge'],
      ['single_leg_stand'],
      ['squat', 'mini_squat'],
      ['squat_jump', 'small_jumps'],
      ['lateral_hop'],
      ['plant_and_cut', 'high_knees'],
    ],
  ),
  StretchRoutine(
    id: 'pelvic_floor',
    title: 'Pelvic floor squeezes',
    blurb:
        'Long and quick squeezes with a gentle tummy brace, about 4 minutes, sitting or lying. Doing them most days '
        'helps prevent and treat leaks (NICE). Leaking, heaviness or pain? See your GP.',
    minutes: 4,
    chains: [
      ['pelvic_floor_slow'],
      ['pelvic_floor_quick'],
      ['seated_tummy_brace'],
    ],
  ),
  StretchRoutine(
    id: 'in_bed',
    title: 'Moves in bed',
    blurb:
        'Gentle moves lying in bed, about 6 minutes, for days you are ill, recovering or can\'t get up. They keep '
        'blood moving and joints loose. After an operation, follow your own hospital\'s advice first.',
    minutes: 6,
    chains: [
      ['ankle_pumps'],
      ['quad_set'],
      ['bed_glute_squeeze'],
      ['heel_slide'],
      ['knee_rolls'],
      ['bed_arm_raise'],
    ],
  ),
];

StretchRoutine? stretchRoutineById(String id) => stretchRoutines.where((r) => r.id == id).firstOrNull;

/// Dose for a stretch or mobility move done as part of a routine, warm-up or
/// cool-down: one round, holds of about 30 seconds (15 for children).
PlannedExercise stretchDose(Exercise e, {required int age}) {
  final kid = age < 13;
  return PlannedExercise(
    e,
    sets: 1,
    reps: e.reps == null ? null : (kid && e.reps! > 8 ? 8 : e.reps),
    seconds: e.seconds == null
        ? null
        : kid
        ? (e.seconds! > 15 ? 15 : e.seconds)
        : (e.seconds! < 30 && e.category == ExerciseCategory.mobility ? 30 : e.seconds),
  );
}

/// The routine's moves for this person, skipping anything that doesn't suit
/// them. [suits] is usually `suitsPerson(profile)`.
List<PlannedExercise> routineFor(StretchRoutine r, bool Function(Exercise) suits, {required int age}) {
  final out = <PlannedExercise>[];
  for (final chain in r.chains) {
    for (final id in chain) {
      final e = exercisesById[id];
      if (e != null && suits(e) && !out.any((x) => x.exercise.id == id)) {
        out.add(stretchDose(e, age: age));
        break;
      }
    }
  }
  return out;
}

/// Whether a routine has enough moves for this person to be worth offering.
bool routineFits(StretchRoutine r, bool Function(Exercise) suits) =>
    routineFor(r, suits, age: 30).length >= (r.chains.length / 2).ceil().clamp(3, 99);

/// Moving warm-up moves that prepare the muscles a session works, best first.
const _warmUpFor = <MuscleGroup, List<String>>{
  MuscleGroup.legs: ['leg_swings', 'standing_knee_hug', 'ankle_circles'],
  MuscleGroup.glutes: ['hip_circles', 'standing_knee_hug', 'leg_swings'],
  MuscleGroup.core: ['trunk_turns', 'seated_twist'],
  MuscleGroup.back: ['trunk_turns', 'seated_cat_cow', 'seated_twist'],
  MuscleGroup.chest: ['arm_circles', 'seated_arm_circles'],
  MuscleGroup.shoulders: ['arm_circles', 'seated_arm_circles', 'shoulder_shrug'],
  MuscleGroup.arms: ['arm_circles', 'seated_arm_circles', 'wrist_circles'],
};

/// Held stretches for the muscles a session works, best first. Each list
/// ends with a chair option.
const _coolDownFor = <MuscleGroup, List<String>>{
  MuscleGroup.legs: ['standing_quad_stretch', 'hamstring_stretch', 'calf_stretch'],
  MuscleGroup.glutes: ['figure4_stretch', 'hip_flexor_stretch', 'seated_hip_flexor_stretch'],
  MuscleGroup.core: ['knee_rolls', 'seated_side_stretch', 'seated_twist'],
  MuscleGroup.back: ['wall_lean_stretch', 'childs_pose', 'upper_back_stretch'],
  MuscleGroup.chest: ['chest_stretch', 'seated_chest_opener'],
  MuscleGroup.shoulders: ['cross_body_stretch', 'seated_chest_opener'],
  MuscleGroup.arms: ['triceps_stretch', 'wrist_flex_stretch'],
};

/// Muscle groups a list of exercises works, most-worked first.
List<MuscleGroup> musclesWorked(Iterable<Exercise> exercises) {
  final count = <MuscleGroup, int>{};
  for (final e in exercises) {
    for (final m in musclesFor[e.id] ?? const <MuscleGroup>{}) {
      count[m] = (count[m] ?? 0) + 1;
    }
  }
  final order = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
  return order;
}

/// A warm-up matched to the session: a gentle pulse-raiser ([pulse]) then up
/// to [moves] moving drills for the muscles the session works.
List<Exercise> matchedWarmUp(Iterable<Exercise> main, bool Function(Exercise) ok, {int moves = 2}) {
  final out = <Exercise>[];
  for (final m in musclesWorked(main)) {
    if (out.length >= moves) break;
    for (final id in _warmUpFor[m]!) {
      final e = exercisesById[id];
      if (e != null && ok(e) && !out.contains(e)) {
        out.add(e);
        break;
      }
    }
  }
  return out;
}

/// Cool-down stretches matched to the session: one stretch for each of the
/// most-worked muscle groups, up to [count].
List<Exercise> matchedCoolDown(Iterable<Exercise> main, bool Function(Exercise) ok, {int count = 3}) {
  final out = <Exercise>[];
  for (final m in musclesWorked(main)) {
    if (out.length >= count) break;
    for (final id in _coolDownFor[m]!) {
      final e = exercisesById[id];
      if (e != null && ok(e) && !out.contains(e)) {
        out.add(e);
        break;
      }
    }
  }
  return out;
}

/// Whole-body stretches for a rest or recovery day.
const restDayStretches = [
  ['cat_cow', 'seated_cat_cow'],
  ['hamstring_stretch'],
  ['hip_flexor_stretch', 'seated_hip_flexor_stretch'],
  ['chest_stretch', 'seated_chest_opener'],
  ['knee_rolls', 'seated_twist'],
];
