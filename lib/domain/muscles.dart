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
  'band_row': {_b, _a},
  'db_shoulder_press': {_s, _a},
  'goblet_squat': {_l, _g},
  'db_rdl': {_g, _l, _b},
  'db_row': {_b, _a},
  'step_up': {_l, _g},
  'dead_hang': {_b, _a, _s},
  'band_pull_apart': {_b, _s},
  'jump_rope': {_l, _s},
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
  'seated_punches': {_a, _s},
  'seated_knee_extension': {_l},
  'seated_heel_toe_raise': {_l},
  'seated_arm_press': {_s, _a},
  'seated_row_squeeze': {_b},
  'seated_twist': {_co, _b},
  'seated_side_stretch': {_co},
};

/// Exercises deliberately left out of the map.
const unmappedExercises = {'chin_tuck', 'neck_rotation'};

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
