import 'exercise_library.dart';
import 'models.dart';

enum MuscleGroup { chest, back, shoulders, arms, core, glutes, legs }

String muscleLabel(MuscleGroup m) => switch (m) {
  MuscleGroup.chest => 'Chest',
  MuscleGroup.back => 'Back',
  MuscleGroup.shoulders => 'Shoulders',
  MuscleGroup.arms => 'Arms',
  MuscleGroup.core => 'Core',
  MuscleGroup.glutes => 'Hips and glutes',
  MuscleGroup.legs => 'Legs',
};

const _c = MuscleGroup.chest,
    _b = MuscleGroup.back,
    _s = MuscleGroup.shoulders,
    _a = MuscleGroup.arms,
    _co = MuscleGroup.core,
    _g = MuscleGroup.glutes,
    _l = MuscleGroup.legs;

/// Main muscle groups each exercise works. Neck moves aren't mapped.
const musclesFor = <String, Set<MuscleGroup>>{
  'wall_pushup': {_c, _a, _s},
  'knee_pushup': {_c, _a, _s},
  'pushup': {_c, _a, _s, _co},
  'sit_to_stand': {_l, _g},
  'squat': {_l, _g},
  'wall_sit': {_l, _g},
  'lunge': {_l, _g},
  'glute_bridge': {_g, _co},
  'plank': {_co, _s},
  'bird_dog': {_co, _b, _g},
  'calf_raise': {_l},
  'heel_thump': {_l},
  'stomp_march': {_l},
  'small_jumps': {_l, _g},
  'wall_back_press': {_b},
  'wrist_extension_hold': {_a},
  'shoulder_turnout_hold': {_s},
  'calf_raise_hold': {_l},
  'side_lying_hip_hold': {_g},
  'band_row': {_b, _a},
  'db_shoulder_press': {_s, _a},
  'goblet_squat': {_l, _g},
  'db_rdl': {_g, _l, _b},
  'db_row': {_b, _a},
  'step_up': {_l, _g},
  'dead_hang': {_b, _a, _s},
  'band_pull_apart': {_b, _s},
  'jump_rope': {_l, _s, _co},
  'march': {_l},
  'step_touch': {_l},
  'jumping_jacks': {_l, _s},
  'high_knees': {_l, _co},
  'single_leg_stand': {_l, _co},
  'heel_toe_walk': {_l, _co},
  'side_leg_raise': {_g},
  'quad_set': {_l},
  'straight_leg_raise': {_l},
  'heel_slide': {_l},
  'clamshell': {_g},
  'pelvic_tilt': {_co},
  'pelvic_floor_slow': {_co},
  'pelvic_floor_quick': {_co},
  'seated_tummy_brace': {_co},
  'dual_stand_count': {_l, _g},
  'dual_march_names': {_l, _co},
  'dual_heel_toe_months': {_l},
  'bed_glute_squeeze': {_g},
  'bed_arm_raise': {_s},
  'cat_cow': {_b, _co},
  'knee_to_chest': {_b, _g},
  'pendulum': {_s},
  'scap_squeeze': {_b, _s},
  'shoulder_raise': {_s},
  'ankle_circles': {_l},
  'ankle_alphabet': {_l},
  'wrist_flex_stretch': {_a},
  'wrist_circles': {_a},
  'hamstring_stretch': {_l},
  'hip_flexor_stretch': {_g, _l},
  'chest_stretch': {_c, _s},
  'childs_pose': {_b},
  'calf_stretch': {_l},
  'seated_march': {_l, _co},
  'seated_db_curl': {_a},
  'seated_overhead_triceps': {_a},
  'seated_lateral_raise': {_s},
  'seated_front_raise': {_s},
  'seated_band_pull_apart': {_b, _s},
  'seated_band_leg_press': {_l, _g},
  'seated_leg_raise': {_l, _co},
  'seated_knee_tuck': {_co},
  'seated_lean_back': {_co},
  'seated_elbow_to_knee': {_co},
  'seated_bottle_twist': {_co},
  'seated_jacks': {_s, _l},
  'seated_uppercuts': {_a, _s},
  'seated_fast_feet': {_l},
  'seated_arm_circles': {_s},
  'seated_chest_opener': {_c, _s},
  'seated_neck_side_stretch': {_s},
  'seated_forward_reach': {_b, _l},
  'seated_cat_cow': {_b, _co},
  'seated_punches': {_a, _s},
  'seated_knee_extension': {_l},
  'seated_heel_toe_raise': {_l},
  'seated_arm_press': {_s, _a},
  'seated_row_squeeze': {_b},
  'seated_twist': {_co, _b},
  'seated_side_stretch': {_co},
  'mini_squat': {_l, _g},
  'band_side_step': {_g},
  'core_brace': {_co},
  'brace_march': {_co, _g},
  'prone_press_up': {_b},
  'prone_quad_stretch': {_l},
  'supine_hamstring_stretch': {_l},
  'it_band_stretch': {_l, _g},
  'sciatic_glide': {_l, _b},
  'heel_drop': {_l},
  'band_external_rotation': {_s},
  'band_internal_rotation': {_s},
  'band_diagonal': {_s, _b},
  'prone_t_raise': {_b, _s},
  'prone_y_raise': {_b, _s},
  'wall_slide': {_s},
  'wall_finger_walk': {_s},
  'cross_body_stretch': {_s},
  'sleeper_stretch': {_s},
  'tendon_glides': {_a},
  'thumb_touches': {_a},
  'wrist_extension_lift': {_a},
  'db_curl': {_a},
  'db_hammer_curl': {_a},
  'chair_dip': {_a, _c, _s},
  'db_overhead_triceps': {_a},
  'db_lateral_raise': {_s},
  'db_floor_press': {_c, _a, _s},
  'side_plank': {_co},
  'dead_bug': {_co},
  'superman': {_b, _g},
  'reverse_lunge': {_l, _g},
  'split_squat': {_l, _g},
  'sumo_squat': {_l, _g},
  'glute_kickback': {_g},
  'mountain_climber': {_co, _l, _s},
  'pull_up': {_b, _a},
  'kb_swing': {_g, _l, _b},
  'band_face_pull': {_b, _s},
  'farmer_carry': {_a, _co},
  'standing_quad_stretch': {_l},
  'figure4_stretch': {_g},
  'butterfly_stretch': {_g, _l},
  'triceps_stretch': {_a, _s},
  'ankle_pumps': {_l},
  'short_arc_quad': {_l},
  'band_knee_extension': {_l},
  'standing_hip_abduction': {_g},
  'standing_hip_extension': {_g},
  'seated_hamstring_curl': {_l},
  'towel_scrunch': {_l},
  'grip_squeeze': {_a},
  'wrist_curl': {_a},
  'shoulder_shrug': {_s, _b},
  'stick_shoulder_raise': {_s},
  'wall_plus': {_s, _c},
  'standing_hip_flexion': {_l, _co},
  'knee_rolls': {_co, _b},
  'arm_circles': {_s},
  'leg_swings': {_g, _l},
  'hip_circles': {_g, _co},
  'trunk_turns': {_co, _b},
  'standing_knee_hug': {_g},
  'thread_the_needle': {_b, _s},
  'open_book': {_b, _c},
  'lying_figure4_stretch': {_g},
  'wall_lean_stretch': {_b, _s},
  'upper_back_stretch': {_b},
  'wrist_extensor_stretch': {_a},
  'sphinx_stretch': {_co},
  'kneeling_hip_flexor_stretch': {_g, _l},
  'seated_hip_flexor_stretch': {_g, _l},
  'standing_side_reach': {_co},
  'side_lunge_stretch': {_l, _g},
  'standing_back_bend': {_b},
  'bear_plank': {_co, _s},
  'bridge_march': {_g, _co},
  'knee_squeeze': {_l},
  'heel_walk': {_l},
  'band_eversion': {_l},
  'bent_knee_calf_raise': {_l},
  'finger_lifts': {_a},
  'forearm_turns': {_a},
  'seated_palm_press': {_c, _a},
  'seated_knee_pushout': {_g},
  'db_fly': {_c, _s},
  'db_pullover': {_c, _b},
  'db_squeeze_press': {_c, _a},
  'band_chest_press': {_c, _a, _s},
  'band_chest_fly': {_c, _s},
  'band_pushup': {_c, _a, _s, _co},
  'db_reverse_fly': {_b, _s},
  'db_front_raise': {_s},
  'band_curl': {_a},
  'band_triceps_extension': {_a},
  'db_side_bend': {_co},
  'db_suitcase_carry': {_co, _a},
  'db_dead_bug': {_co},
  'band_pallof_press': {_co},
  'band_woodchop': {_co, _s},
  'band_dead_bug': {_co},
  'db_hip_bridge': {_g, _co},
  'db_split_squat': {_l, _g},
  'db_calf_raise': {_l},
  'db_sumo_squat': {_l, _g},
  'band_glute_bridge': {_g},
  'band_clamshell': {_g},
  'band_kickback': {_g, _l},
  'chin_up': {_a, _b},
  'scap_pull_up': {_b, _s},
  'negative_pull_up': {_b, _a, _s},
  'hanging_knee_raise': {_co},
  'hanging_leg_raise': {_co},
  'hanging_side_knee_raise': {_co},
  'incline_pushup': {_c, _a, _s},
  'decline_pushup': {_c, _s, _a, _co},
  'step_dip': {_a, _c, _s},
  'step_down': {_l, _g},
  'bulgarian_split_squat': {_l, _g},
  'elevated_bridge': {_g, _l},
  'rope_alt_step': {_l, _s},
  'rope_side_swing': {_s, _co},
  'prone_swimmers': {_b, _g},
  'single_leg_bridge': {_g, _co},
  'seated_db_chest_press': {_c, _a, _s},
  'db_renegade_row': {_b, _c, _co, _a},
  'seated_db_row': {_b, _a},
  'seated_db_press': {_s, _a},
  'db_push_press': {_s, _a, _l},
  'db_curl_press': {_a, _s},
  'db_sit_to_stand': {_g, _l},
  'band_single_arm_press': {_c, _s, _co},
  'band_deadlift': {_g, _b, _l},
  'band_triceps_pushdown': {_a},
  'band_seated_pallof': {_co},
  'band_squat': {_l, _g},
  'bar_assisted_hang': {_b, _a, _s},
  'band_assisted_pull_up': {_b, _a, _s},
  'bar_supported_knee_lift': {_co},
  'bar_single_knee_lift': {_co},
  'step_tap': {_l, _g},
  'low_step_up': {_l, _g},
  'incline_plank': {_co, _s},
  'step_mountain_climber': {_co, _l},
  'decline_plank': {_co, _s},
  'rope_step_over': {_l, _co},
  'rope_side_swing_step': {_co, _s, _l},
  'rope_high_knee': {_l, _co},
  'jog_drills': {_l},
  'side_shuffle': {_l, _g},
  'nordic_hamstring': {_l},
  'squat_jump': {_l, _g},
  'lateral_hop': {_l},
  'plant_and_cut': {_l, _g},
  'wheelchair_push': {_s, _a, _c},
  'seated_band_external_rotation': {_s, _b},
  'backward_walk': {_l, _g},
  'sideways_walk': {_l, _g},
};

/// Exercises deliberately left out of the map.
const unmappedExercises = {'chin_tuck', 'neck_rotation', 'neck_isometric', 'pressure_relief', 'pursed_lip_breathing'};

/// Sets per muscle group from workouts between [from] and [to].
Map<MuscleGroup, int> muscleSets(List<WorkoutLog> logs, DateTime from, DateTime to) {
  final out = {for (final m in MuscleGroup.values) m: 0};
  for (final l in logs) {
    if (l.date.isBefore(from) || !l.date.isBefore(to)) continue;
    for (final id in l.exerciseIds) {
      final sets = exercisesById[id]?.sets ?? 1;
      for (final m in musclesFor[id] ?? const <MuscleGroup>{}) {
        out[m] = out[m]! + sets;
      }
    }
  }
  return out;
}

/// Muscle groups still recovering: 2 or more strength sets in the past 48 hours. Stretches and gentle moves don't
/// count. A rough guide, not a rule: sore or not, light movement is fine.
Set<MuscleGroup> recoveringMuscles(List<WorkoutLog> logs, DateTime now) {
  final from = now.subtract(const Duration(hours: 48));
  final sets = {for (final m in MuscleGroup.values) m: 0};
  for (final l in logs) {
    if (l.date.isBefore(from) || l.date.isAfter(now)) continue;
    for (final id in l.exerciseIds) {
      final e = exercisesById[id];
      if (e == null || e.category != ExerciseCategory.strength) continue;
      final n = l.setReps[id]?.length ?? e.sets;
      for (final m in musclesFor[id] ?? const <MuscleGroup>{}) {
        sets[m] = sets[m]! + n;
      }
    }
  }
  return {
    for (final e in sets.entries)
      if (e.value >= 2) e.key,
  };
}

/// Training load for one session: minutes times effort (0 to 10; 5 if not given). The "session effort" method.
int sessionLoad(WorkoutLog l) => l.minutes * (l.rpe ?? 5);

/// This week's load against the weekly average of the past 4 weeks (1.0 = the same). Null until there are 4 weeks
/// of history with at least 4 sessions, so new users aren't judged.
double? loadRatio(List<WorkoutLog> logs, DateTime now) {
  if (logs.isEmpty) return null;
  final first = logs.map((l) => l.date).reduce((a, b) => a.isBefore(b) ? a : b);
  if (now.difference(first).inDays < 28) return null;
  final week = now.subtract(const Duration(days: 7));
  final month = now.subtract(const Duration(days: 28));
  final inMonth = logs.where((l) => !l.date.isBefore(month) && !l.date.isAfter(now)).toList();
  if (inMonth.length < 4) return null;
  final avg = inMonth.fold<int>(0, (a, l) => a + sessionLoad(l)) / 4;
  if (avg == 0) return null;
  final thisWeek = inMonth.where((l) => !l.date.isBefore(week)).fold<int>(0, (a, l) => a + sessionLoad(l));
  return thisWeek / avg;
}

/// Plain words for [loadRatio], or null when there's nothing worth saying.
String? loadMessage(double? ratio) {
  if (ratio == null) return null;
  if (ratio > 1.5) {
    return 'This week is a lot harder than your usual. Sudden jumps can raise the risk of injury, so keep the next few '
        'sessions easier.';
  }
  if (ratio < 0.5) return 'A lighter week than your usual. Fine for a rest week; ease back in rather than catching up.';
  return null;
}
