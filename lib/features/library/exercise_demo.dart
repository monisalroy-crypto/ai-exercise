import 'package:material_ui/material_ui.dart';

/// Free, built-in animated demos: a stick figure drawn by the app from
/// keyframes, so there are no video files, licences or downloads.
/// Side view, facing right. Coordinates run 0..1, y downwards, floor at 0.9.
typedef DemoPose = Map<String, Offset>;

const _stand = <String, Offset>{
  'head': Offset(0.50, 0.12),
  'sh': Offset(0.50, 0.25),
  'el': Offset(0.50, 0.40),
  'wr': Offset(0.50, 0.53),
  'hip': Offset(0.50, 0.52),
  'kn': Offset(0.50, 0.71),
  'an': Offset(0.50, 0.90),
};

DemoPose _with(DemoPose base, Map<String, Offset> changes) => {...base, ...changes};

final _standArmsForward = _with(_stand, const {'el': Offset(0.64, 0.27), 'wr': Offset(0.77, 0.27)});
final _standArmsCrossed = _with(_stand, const {'el': Offset(0.58, 0.35), 'wr': Offset(0.52, 0.30)});

/// Sitting on a chair (see the 'chair' prop), hands resting on the thighs.
const _seated = <String, Offset>{
  'head': Offset(0.44, 0.30),
  'sh': Offset(0.42, 0.42),
  'el': Offset(0.47, 0.55),
  'wr': Offset(0.57, 0.62),
  'hip': Offset(0.44, 0.66),
  'kn': Offset(0.62, 0.66),
  'an': Offset(0.62, 0.90),
};

/// Lying on the back, legs straight.
const _lying = <String, Offset>{
  'head': Offset(0.15, 0.85),
  'sh': Offset(0.27, 0.86),
  'el': Offset(0.37, 0.89),
  'wr': Offset(0.47, 0.89),
  'hip': Offset(0.52, 0.87),
  'kn': Offset(0.70, 0.87),
  'an': Offset(0.88, 0.88),
};

/// Lying on the back, knees bent, feet flat.
final _lyingKneesBent = _with(_lying, const {'kn': Offset(0.64, 0.72), 'an': Offset(0.74, 0.90)});

/// On hands and knees.
const _allFours = <String, Offset>{
  'head': Offset(0.75, 0.57),
  'sh': Offset(0.65, 0.62),
  'el': Offset(0.65, 0.76),
  'wr': Offset(0.65, 0.90),
  'hip': Offset(0.35, 0.62),
  'kn': Offset(0.35, 0.90),
  'an': Offset(0.15, 0.90),
};

final Map<String, List<DemoPose>> _demos = {
  'wall_sit': [
    _with(_stand, const {
      'head': Offset(0.36, 0.12),
      'sh': Offset(0.36, 0.25),
      'el': Offset(0.38, 0.40),
      'wr': Offset(0.40, 0.52),
      'hip': Offset(0.36, 0.52),
      'kn': Offset(0.40, 0.71),
      'an': Offset(0.42, 0.90),
    }),
    const {
      'head': Offset(0.36, 0.30),
      'sh': Offset(0.36, 0.43),
      'el': Offset(0.42, 0.56),
      'wr': Offset(0.52, 0.62),
      'hip': Offset(0.36, 0.70),
      'kn': Offset(0.56, 0.70),
      'an': Offset(0.56, 0.90),
    },
  ],
  'db_shoulder_press': [
    _with(_stand, const {'el': Offset(0.56, 0.33), 'wr': Offset(0.55, 0.20)}),
    _with(_stand, const {'el': Offset(0.575, 0.15), 'wr': Offset(0.565, 0.02)}),
  ],
  'db_rdl': [
    _with(_stand, const {'kn': Offset(0.52, 0.71)}),
    const {
      'head': Offset(0.76, 0.40),
      'sh': Offset(0.66, 0.44),
      'el': Offset(0.67, 0.58),
      'wr': Offset(0.68, 0.70),
      'hip': Offset(0.42, 0.54),
      'kn': Offset(0.50, 0.72),
      'an': Offset(0.50, 0.90),
    },
  ],
  'band_row': [
    _with(_stand, const {'el': Offset(0.63, 0.30), 'wr': Offset(0.76, 0.31)}),
    _with(_stand, const {'el': Offset(0.38, 0.35), 'wr': Offset(0.50, 0.32)}),
  ],
  'db_row': [
    const {
      'head': Offset(0.74, 0.37),
      'sh': Offset(0.64, 0.42),
      'el': Offset(0.64, 0.56),
      'wr': Offset(0.64, 0.70),
      'hip': Offset(0.40, 0.52),
      'kn': Offset(0.46, 0.71),
      'an': Offset(0.44, 0.90),
    },
    const {
      'head': Offset(0.74, 0.37),
      'sh': Offset(0.64, 0.42),
      'el': Offset(0.52, 0.34),
      'wr': Offset(0.56, 0.48),
      'hip': Offset(0.40, 0.52),
      'kn': Offset(0.46, 0.71),
      'an': Offset(0.44, 0.90),
    },
  ],
  'jumping_jacks': [
    _with(_stand, const {'el2': Offset(0.50, 0.40), 'wr2': Offset(0.50, 0.53)}),
    {
      for (final e in _with(_stand, const {
        'el': Offset(0.58, 0.16),
        'wr': Offset(0.61, 0.06),
        'el2': Offset(0.42, 0.16),
        'wr2': Offset(0.39, 0.06),
      }).entries)
        e.key: e.value.translate(0, -0.02),
    },
  ],
  'hamstring_stretch': [
    _with(_seated, const {
      'kn': Offset(0.61, 0.70),
      'an': Offset(0.76, 0.88),
      'kn2': Offset(0.62, 0.66),
      'an2': Offset(0.62, 0.90),
      'el': Offset(0.48, 0.55),
      'wr': Offset(0.57, 0.64),
    }),
    _with(_seated, const {
      'head': Offset(0.65, 0.39),
      'sh': Offset(0.56, 0.47),
      'el': Offset(0.62, 0.59),
      'wr': Offset(0.69, 0.70),
      'kn': Offset(0.61, 0.70),
      'an': Offset(0.76, 0.88),
      'kn2': Offset(0.62, 0.66),
      'an2': Offset(0.62, 0.90),
    }),
  ],
  'calf_stretch': [
    const {
      'head': Offset(0.58, 0.14),
      'sh': Offset(0.56, 0.27),
      'el': Offset(0.67, 0.27),
      'wr': Offset(0.80, 0.26),
      'hip': Offset(0.50, 0.53),
      'kn': Offset(0.60, 0.70),
      'an': Offset(0.58, 0.90),
      'kn2': Offset(0.40, 0.71),
      'an2': Offset(0.30, 0.90),
    },
    const {
      'head': Offset(0.63, 0.16),
      'sh': Offset(0.60, 0.29),
      'el': Offset(0.70, 0.31),
      'wr': Offset(0.80, 0.27),
      'hip': Offset(0.52, 0.54),
      'kn': Offset(0.64, 0.69),
      'an': Offset(0.58, 0.90),
      'kn2': Offset(0.41, 0.72),
      'an2': Offset(0.30, 0.90),
    },
  ],
  // ---------- Seated ----------
  'seated_march': [
    _with(_seated, const {
      'kn': Offset(0.61, 0.57),
      'an': Offset(0.63, 0.81),
      'kn2': Offset(0.62, 0.66),
      'an2': Offset(0.62, 0.90),
    }),
    _with(_seated, const {'kn2': Offset(0.61, 0.57), 'an2': Offset(0.63, 0.81)}),
  ],
  'seated_knee_extension': [
    _seated,
    _with(_seated, const {'an': Offset(0.86, 0.64)}),
  ],
  'seated_heel_toe_raise': [
    _seated,
    _with(_seated, const {'kn': Offset(0.62, 0.62), 'an': Offset(0.62, 0.86)}),
  ],
  'seated_arm_press': [
    _with(_seated, const {'el': Offset(0.50, 0.46), 'wr': Offset(0.50, 0.34)}),
    _with(_seated, const {'el': Offset(0.43, 0.29), 'wr': Offset(0.44, 0.16)}),
  ],
  'seated_row_squeeze': [
    _with(_seated, const {'el': Offset(0.55, 0.43), 'wr': Offset(0.68, 0.43)}),
    _with(_seated, const {'el': Offset(0.32, 0.48), 'wr': Offset(0.44, 0.45)}),
  ],
  'seated_punches': [
    _with(_seated, const {
      'el': Offset(0.56, 0.42),
      'wr': Offset(0.69, 0.41),
      'el2': Offset(0.40, 0.52),
      'wr2': Offset(0.50, 0.44),
    }),
    _with(_seated, const {
      'el': Offset(0.40, 0.52),
      'wr': Offset(0.50, 0.44),
      'el2': Offset(0.56, 0.42),
      'wr2': Offset(0.69, 0.41),
    }),
  ],
  // ---------- Physio ----------
  'quad_set': [
    _with(_lying, const {'kn': Offset(0.70, 0.85)}),
    _lying,
  ],
  'straight_leg_raise': [
    _with(_lying, const {'kn2': Offset(0.64, 0.72), 'an2': Offset(0.74, 0.90)}),
    _with(_lying, const {
      'kn': Offset(0.675, 0.78),
      'an': Offset(0.83, 0.69),
      'kn2': Offset(0.64, 0.72),
      'an2': Offset(0.74, 0.90),
    }),
  ],
  'heel_slide': [
    _lying,
    _with(_lying, const {'kn': Offset(0.60, 0.71), 'an': Offset(0.68, 0.88)}),
  ],
  'pelvic_tilt': [
    _lyingKneesBent,
    _with(_lyingKneesBent, const {'hip': Offset(0.52, 0.85)}),
  ],
  'knee_to_chest': [
    _with(_lying, const {'kn2': Offset(0.70, 0.87), 'an2': Offset(0.88, 0.88)}),
    _with(_lying, const {
      'kn': Offset(0.45, 0.70),
      'an': Offset(0.60, 0.74),
      'el': Offset(0.36, 0.77),
      'wr': Offset(0.46, 0.70),
      'kn2': Offset(0.70, 0.87),
      'an2': Offset(0.88, 0.88),
    }),
  ],
  'cat_cow': [
    _with(_allFours, const {'head': Offset(0.78, 0.52), 'hip': Offset(0.35, 0.64)}),
    _with(_allFours, const {'head': Offset(0.71, 0.66), 'sh': Offset(0.65, 0.60), 'hip': Offset(0.35, 0.60)}),
  ],
  'childs_pose': [
    _allFours,
    const {
      'head': Offset(0.50, 0.87),
      'sh': Offset(0.40, 0.85),
      'el': Offset(0.60, 0.89),
      'wr': Offset(0.75, 0.90),
      'hip': Offset(0.13, 0.78),
      'kn': Offset(0.35, 0.90),
      'an': Offset(0.15, 0.90),
    },
  ],
  'scap_squeeze': [
    _with(_stand, const {'el': Offset(0.52, 0.40), 'wr': Offset(0.63, 0.37)}),
    _with(_stand, const {'el': Offset(0.40, 0.40), 'wr': Offset(0.51, 0.37)}),
  ],
  'chin_tuck': [
    _seated,
    _with(_seated, const {'head': Offset(0.405, 0.30)}),
  ],
  'squat': [
    _standArmsForward,
    const {
      'head': Offset(0.68, 0.39),
      'sh': Offset(0.60, 0.49),
      'el': Offset(0.74, 0.49),
      'wr': Offset(0.87, 0.49),
      'hip': Offset(0.43, 0.70),
      'kn': Offset(0.615, 0.735),
      'an': Offset(0.52, 0.90),
    },
  ],
  'sit_to_stand': [
    const {
      'head': Offset(0.56, 0.30),
      'sh': Offset(0.51, 0.42),
      'el': Offset(0.59, 0.50),
      'wr': Offset(0.54, 0.45),
      'hip': Offset(0.42, 0.66),
      'kn': Offset(0.60, 0.66),
      'an': Offset(0.60, 0.90),
    },
    const {
      'head': Offset(0.70, 0.33),
      'sh': Offset(0.62, 0.43),
      'el': Offset(0.70, 0.51),
      'wr': Offset(0.65, 0.46),
      'hip': Offset(0.46, 0.64),
      'kn': Offset(0.62, 0.70),
      'an': Offset(0.60, 0.90),
    },
    _with(_standArmsCrossed, const {
      'head': Offset(0.58, 0.12),
      'sh': Offset(0.58, 0.25),
      'el': Offset(0.66, 0.35),
      'wr': Offset(0.60, 0.30),
      'hip': Offset(0.58, 0.52),
      'kn': Offset(0.59, 0.71),
      'an': Offset(0.60, 0.90),
    }),
  ],
  'pushup': [
    const {
      'head': Offset(0.88, 0.64),
      'sh': Offset(0.78, 0.68),
      'el': Offset(0.78, 0.79),
      'wr': Offset(0.78, 0.90),
      'hip': Offset(0.52, 0.763),
      'kn': Offset(0.33, 0.82),
      'an': Offset(0.15, 0.88),
    },
    const {
      'head': Offset(0.89, 0.81),
      'sh': Offset(0.78, 0.83),
      'el': Offset(0.70, 0.79),
      'wr': Offset(0.80, 0.90),
      'hip': Offset(0.52, 0.85),
      'kn': Offset(0.33, 0.865),
      'an': Offset(0.15, 0.88),
    },
  ],
  'knee_pushup': [
    const {
      'head': Offset(0.85, 0.64),
      'sh': Offset(0.75, 0.68),
      'el': Offset(0.75, 0.79),
      'wr': Offset(0.75, 0.90),
      'hip': Offset(0.55, 0.79),
      'kn': Offset(0.35, 0.90),
      'an': Offset(0.20, 0.80),
    },
    const {
      'head': Offset(0.86, 0.81),
      'sh': Offset(0.76, 0.83),
      'el': Offset(0.68, 0.79),
      'wr': Offset(0.77, 0.90),
      'hip': Offset(0.55, 0.865),
      'kn': Offset(0.35, 0.90),
      'an': Offset(0.20, 0.80),
    },
  ],
  'wall_pushup': [
    const {
      'head': Offset(0.67, 0.21),
      'sh': Offset(0.62, 0.32),
      'el': Offset(0.71, 0.31),
      'wr': Offset(0.81, 0.30),
      'hip': Offset(0.47, 0.58),
      'kn': Offset(0.41, 0.74),
      'an': Offset(0.35, 0.90),
    },
    const {
      'head': Offset(0.75, 0.21),
      'sh': Offset(0.70, 0.32),
      'el': Offset(0.70, 0.42),
      'wr': Offset(0.81, 0.30),
      'hip': Offset(0.52, 0.58),
      'kn': Offset(0.44, 0.74),
      'an': Offset(0.35, 0.90),
    },
  ],
  'plank': [
    const {
      'head': Offset(0.81, 0.73),
      'sh': Offset(0.72, 0.76),
      'el': Offset(0.72, 0.90),
      'wr': Offset(0.86, 0.90),
      'hip': Offset(0.49, 0.81),
      'kn': Offset(0.32, 0.845),
      'an': Offset(0.15, 0.88),
    },
    const {
      'head': Offset(0.81, 0.73),
      'sh': Offset(0.72, 0.76),
      'el': Offset(0.72, 0.90),
      'wr': Offset(0.86, 0.90),
      'hip': Offset(0.49, 0.80),
      'kn': Offset(0.32, 0.84),
      'an': Offset(0.15, 0.88),
    },
  ],
  'glute_bridge': [
    const {
      'head': Offset(0.13, 0.86),
      'sh': Offset(0.25, 0.86),
      'el': Offset(0.35, 0.89),
      'wr': Offset(0.45, 0.89),
      'hip': Offset(0.50, 0.87),
      'kn': Offset(0.64, 0.72),
      'an': Offset(0.74, 0.90),
    },
    const {
      'head': Offset(0.13, 0.86),
      'sh': Offset(0.25, 0.86),
      'el': Offset(0.35, 0.89),
      'wr': Offset(0.45, 0.89),
      'hip': Offset(0.48, 0.73),
      'kn': Offset(0.66, 0.67),
      'an': Offset(0.74, 0.90),
    },
  ],
  'lunge': [
    _with(_stand, const {'kn2': Offset(0.50, 0.71), 'an2': Offset(0.50, 0.90)}),
    const {
      'head': Offset(0.45, 0.32),
      'sh': Offset(0.45, 0.45),
      'el': Offset(0.45, 0.60),
      'wr': Offset(0.47, 0.72),
      'hip': Offset(0.45, 0.72),
      'kn': Offset(0.62, 0.72),
      'an': Offset(0.62, 0.90),
      'kn2': Offset(0.43, 0.89),
      'an2': Offset(0.25, 0.88),
    },
  ],
  'shoulder_raise': [_stand, _standArmsForward],
  'calf_raise': [
    _stand,
    {for (final e in _stand.entries) e.key: e.value.translate(0, -0.04)},
  ],
  'march': [
    _with(_stand, const {
      'kn': Offset(0.63, 0.60),
      'an': Offset(0.61, 0.78),
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
      'el': Offset(0.43, 0.38),
      'wr': Offset(0.47, 0.50),
    }),
    _with(_stand, const {
      'kn2': Offset(0.63, 0.60),
      'an2': Offset(0.61, 0.78),
      'el': Offset(0.57, 0.38),
      'wr': Offset(0.65, 0.33),
    }),
  ],
  'high_knees': [
    _with(_stand, const {
      'kn': Offset(0.69, 0.52),
      'an': Offset(0.67, 0.71),
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.88),
      'el': Offset(0.42, 0.36),
      'wr': Offset(0.46, 0.48),
    }),
    _with(_stand, const {
      'kn2': Offset(0.69, 0.52),
      'an2': Offset(0.67, 0.71),
      'an': Offset(0.50, 0.88),
      'el': Offset(0.58, 0.36),
      'wr': Offset(0.67, 0.30),
    }),
  ],
  'single_leg_stand': [
    _with(_stand, const {'kn2': Offset(0.50, 0.71), 'an2': Offset(0.50, 0.90)}),
    _with(_stand, const {'kn2': Offset(0.60, 0.64), 'an2': Offset(0.56, 0.80)}),
  ],
  'bird_dog': [
    const {
      'head': Offset(0.75, 0.57),
      'sh': Offset(0.65, 0.62),
      'el': Offset(0.65, 0.76),
      'wr': Offset(0.65, 0.90),
      'hip': Offset(0.35, 0.62),
      'kn': Offset(0.35, 0.90),
      'an': Offset(0.15, 0.90),
    },
    const {
      'head': Offset(0.75, 0.57),
      'sh': Offset(0.65, 0.62),
      'el': Offset(0.79, 0.60),
      'wr': Offset(0.92, 0.58),
      'hip': Offset(0.35, 0.62),
      'kn': Offset(0.17, 0.61),
      'an': Offset(0.02, 0.60),
    },
  ],
  // ---------- Added physio and strength moves ----------
  'mini_squat': [
    _standArmsForward,
    const {
      'head': Offset(0.56, 0.18),
      'sh': Offset(0.53, 0.30),
      'el': Offset(0.66, 0.32),
      'wr': Offset(0.79, 0.32),
      'hip': Offset(0.46, 0.57),
      'kn': Offset(0.55, 0.74),
      'an': Offset(0.50, 0.90),
    },
  ],
  'brace_march': [
    _with(_lyingKneesBent, const {'kn2': Offset(0.64, 0.72), 'an2': Offset(0.74, 0.90)}),
    _with(_lyingKneesBent, const {
      'kn': Offset(0.60, 0.66),
      'an': Offset(0.74, 0.76),
      'kn2': Offset(0.64, 0.72),
      'an2': Offset(0.74, 0.90),
    }),
  ],
  'prone_press_up': [
    _with(_lying, const {'el': Offset(0.37, 0.83), 'wr': Offset(0.31, 0.89)}),
    _with(_lying, const {
      'head': Offset(0.24, 0.54),
      'sh': Offset(0.32, 0.63),
      'el': Offset(0.31, 0.76),
      'wr': Offset(0.31, 0.89),
    }),
  ],
  'prone_quad_stretch': [
    _with(_lying, const {'el': Offset(0.20, 0.89), 'wr': Offset(0.10, 0.89)}),
    _with(_lying, const {'el': Offset(0.20, 0.89), 'wr': Offset(0.10, 0.89), 'an': Offset(0.60, 0.70)}),
  ],
  'supine_hamstring_stretch': [
    _with(_lying, const {'kn2': Offset(0.70, 0.87), 'an2': Offset(0.88, 0.88)}),
    _with(_lying, const {
      'kn': Offset(0.615, 0.705),
      'an': Offset(0.71, 0.54),
      'el': Offset(0.36, 0.77),
      'wr': Offset(0.47, 0.67),
      'kn2': Offset(0.70, 0.87),
      'an2': Offset(0.88, 0.88),
    }),
  ],
  'sciatic_glide': [
    _with(_seated, const {'head': Offset(0.47, 0.31)}),
    _with(_seated, const {'head': Offset(0.42, 0.29), 'an': Offset(0.86, 0.64)}),
  ],
  'wall_finger_walk': [
    {
      for (final e in _stand.entries) e.key: e.value.translate(0.15, 0),
      'el': const Offset(0.72, 0.38),
      'wr': const Offset(0.81, 0.47),
    },
    {
      for (final e in _stand.entries) e.key: e.value.translate(0.15, 0),
      'el': const Offset(0.72, 0.12),
      'wr': const Offset(0.80, 0.02),
    },
  ],
  'db_curl': [
    _stand,
    _with(_stand, const {'el': Offset(0.51, 0.40), 'wr': Offset(0.59, 0.30)}),
  ],
  'db_overhead_triceps': [
    _with(_stand, const {'el': Offset(0.575, 0.15), 'wr': Offset(0.565, 0.02)}),
    _with(_stand, const {'el': Offset(0.575, 0.12), 'wr': Offset(0.46, 0.20)}),
  ],
  'db_floor_press': [
    _with(_lyingKneesBent, const {'el': Offset(0.38, 0.89), 'wr': Offset(0.38, 0.76)}),
    _with(_lyingKneesBent, const {'el': Offset(0.28, 0.72), 'wr': Offset(0.29, 0.59)}),
  ],
  'dead_bug': [
    _with(_lying, const {
      'el': Offset(0.28, 0.72),
      'wr': Offset(0.29, 0.59),
      'el2': Offset(0.28, 0.72),
      'wr2': Offset(0.29, 0.59),
      'kn': Offset(0.54, 0.68),
      'an': Offset(0.72, 0.68),
      'kn2': Offset(0.54, 0.68),
      'an2': Offset(0.72, 0.68),
    }),
    _with(_lying, const {
      'el': Offset(0.15, 0.82),
      'wr': Offset(0.03, 0.80),
      'el2': Offset(0.28, 0.72),
      'wr2': Offset(0.29, 0.59),
      'kn': Offset(0.70, 0.83),
      'an': Offset(0.88, 0.85),
      'kn2': Offset(0.54, 0.68),
      'an2': Offset(0.72, 0.68),
    }),
  ],
  'superman': [
    _with(_lying, const {'el': Offset(0.15, 0.89), 'wr': Offset(0.03, 0.89)}),
    _with(_lying, const {
      'head': Offset(0.16, 0.80),
      'sh': Offset(0.27, 0.83),
      'el': Offset(0.15, 0.80),
      'wr': Offset(0.04, 0.76),
      'kn': Offset(0.70, 0.86),
      'an': Offset(0.88, 0.82),
    }),
  ],
  'glute_kickback': [
    _allFours,
    _with(_allFours, const {'kn': Offset(0.17, 0.62), 'an': Offset(0.17, 0.43)}),
  ],
  'mountain_climber': [
    const {
      'head': Offset(0.88, 0.64),
      'sh': Offset(0.78, 0.68),
      'el': Offset(0.78, 0.79),
      'wr': Offset(0.78, 0.90),
      'hip': Offset(0.52, 0.763),
      'kn': Offset(0.68, 0.83),
      'an': Offset(0.52, 0.88),
      'kn2': Offset(0.33, 0.82),
      'an2': Offset(0.15, 0.88),
    },
    const {
      'head': Offset(0.88, 0.64),
      'sh': Offset(0.78, 0.68),
      'el': Offset(0.78, 0.79),
      'wr': Offset(0.78, 0.90),
      'hip': Offset(0.52, 0.763),
      'kn': Offset(0.33, 0.82),
      'an': Offset(0.15, 0.88),
      'kn2': Offset(0.68, 0.83),
      'an2': Offset(0.52, 0.88),
    },
  ],
  'pull_up': [
    const {
      'head': Offset(0.47, 0.22),
      'sh': Offset(0.50, 0.33),
      'el': Offset(0.54, 0.19),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.60),
      'kn': Offset(0.52, 0.78),
      'an': Offset(0.40, 0.86),
    },
    const {
      'head': Offset(0.46, 0.07),
      'sh': Offset(0.50, 0.18),
      'el': Offset(0.62, 0.21),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.45),
      'kn': Offset(0.52, 0.63),
      'an': Offset(0.40, 0.71),
    },
  ],
  'kb_swing': [
    const {
      'head': Offset(0.76, 0.40),
      'sh': Offset(0.66, 0.44),
      'el': Offset(0.62, 0.58),
      'wr': Offset(0.55, 0.69),
      'hip': Offset(0.42, 0.54),
      'kn': Offset(0.52, 0.72),
      'an': Offset(0.50, 0.90),
    },
    _with(_standArmsForward, const {'el': Offset(0.63, 0.32), 'wr': Offset(0.76, 0.34)}),
  ],
  'seated_hamstring_curl': [
    _with(_seated, const {'an': Offset(0.74, 0.86)}),
    _with(_seated, const {'an': Offset(0.52, 0.85)}),
  ],
  'ankle_pumps': [
    _seated,
    _with(_seated, const {'an': Offset(0.65, 0.88)}),
  ],
  'short_arc_quad': [
    _with(_lying, const {'kn': Offset(0.68, 0.80), 'an': Offset(0.84, 0.89)}),
    _with(_lying, const {'kn': Offset(0.68, 0.80), 'an': Offset(0.86, 0.78)}),
  ],
  'standing_hip_extension': [
    _with(_stand, const {
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
      'el': Offset(0.60, 0.36),
      'wr': Offset(0.72, 0.40),
    }),
    _with(_stand, const {
      'kn2': Offset(0.45, 0.70),
      'an2': Offset(0.40, 0.88),
      'el': Offset(0.60, 0.36),
      'wr': Offset(0.72, 0.40),
    }),
  ],
  'standing_back_bend': [
    _with(_stand, const {'el': Offset(0.40, 0.38), 'wr': Offset(0.46, 0.50)}),
    _with(_stand, const {
      'head': Offset(0.43, 0.13),
      'sh': Offset(0.46, 0.26),
      'el': Offset(0.38, 0.39),
      'wr': Offset(0.46, 0.50),
      'hip': Offset(0.53, 0.52),
      'kn': Offset(0.52, 0.71),
    }),
  ],
  'bear_plank': [
    _allFours,
    _with(_allFours, const {'hip': Offset(0.35, 0.58), 'kn': Offset(0.36, 0.84), 'an': Offset(0.17, 0.90)}),
  ],
  'db_reverse_fly': [
    const {
      'head': Offset(0.76, 0.40),
      'sh': Offset(0.66, 0.44),
      'el': Offset(0.67, 0.58),
      'wr': Offset(0.68, 0.70),
      'hip': Offset(0.42, 0.54),
      'kn': Offset(0.50, 0.72),
      'an': Offset(0.50, 0.90),
    },
    const {
      'head': Offset(0.76, 0.40),
      'sh': Offset(0.66, 0.44),
      'el': Offset(0.62, 0.34),
      'wr': Offset(0.60, 0.22),
      'hip': Offset(0.42, 0.54),
      'kn': Offset(0.50, 0.72),
      'an': Offset(0.50, 0.90),
    },
  ],
  'db_pullover': [
    _with(_lyingKneesBent, const {'el': Offset(0.28, 0.72), 'wr': Offset(0.29, 0.59)}),
    _with(_lyingKneesBent, const {'el': Offset(0.15, 0.80), 'wr': Offset(0.03, 0.78)}),
  ],
  'scap_pull_up': [
    const {
      'head': Offset(0.47, 0.22),
      'sh': Offset(0.50, 0.33),
      'el': Offset(0.54, 0.19),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.60),
      'kn': Offset(0.52, 0.78),
      'an': Offset(0.42, 0.87),
    },
    const {
      'head': Offset(0.47, 0.19),
      'sh': Offset(0.50, 0.30),
      'el': Offset(0.535, 0.175),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.57),
      'kn': Offset(0.52, 0.75),
      'an': Offset(0.42, 0.84),
    },
  ],
  'hanging_knee_raise': [
    const {
      'head': Offset(0.47, 0.22),
      'sh': Offset(0.50, 0.33),
      'el': Offset(0.54, 0.19),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.60),
      'kn': Offset(0.52, 0.78),
      'an': Offset(0.42, 0.87),
    },
    _with(
      const {
        'head': Offset(0.47, 0.22),
        'sh': Offset(0.50, 0.33),
        'el': Offset(0.54, 0.19),
        'wr': Offset(0.56, 0.05),
        'hip': Offset(0.50, 0.60),
        'kn': Offset(0.50, 0.79),
        'an': Offset(0.48, 0.97),
      },
      const {'kn': Offset(0.66, 0.52), 'an': Offset(0.62, 0.70)},
    ),
  ],
  'hanging_leg_raise': [
    const {
      'head': Offset(0.47, 0.22),
      'sh': Offset(0.50, 0.33),
      'el': Offset(0.54, 0.19),
      'wr': Offset(0.56, 0.05),
      'hip': Offset(0.50, 0.60),
      'kn': Offset(0.52, 0.78),
      'an': Offset(0.42, 0.87),
    },
    _with(
      const {
        'head': Offset(0.47, 0.22),
        'sh': Offset(0.50, 0.33),
        'el': Offset(0.54, 0.19),
        'wr': Offset(0.56, 0.05),
        'hip': Offset(0.50, 0.60),
        'kn': Offset(0.50, 0.79),
        'an': Offset(0.48, 0.97),
      },
      const {'kn': Offset(0.67, 0.66), 'an': Offset(0.84, 0.70)},
    ),
  ],
  'standing_quad_stretch': [
    _with(_stand, const {
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
      'el2': Offset(0.50, 0.40),
      'wr2': Offset(0.50, 0.53),
    }),
    _with(_stand, const {
      'kn2': Offset(0.49, 0.71),
      'an2': Offset(0.37, 0.57),
      'el2': Offset(0.44, 0.40),
      'wr2': Offset(0.38, 0.55),
    }),
  ],
};

/// Exercises that share another exercise's movement.
const _aliases = {
  'goblet_squat': 'squat',
  'step_up': 'march',
  'heel_toe_walk': 'march',
  'farmer_carry': 'march',
  'core_brace': 'pelvic_tilt',
  'heel_drop': 'calf_raise',
  'wall_slide': 'wall_finger_walk',
  'db_hammer_curl': 'db_curl',
  'reverse_lunge': 'lunge',
  'split_squat': 'lunge',
  'sumo_squat': 'squat',
  'prone_swimmers': 'superman',
  'single_leg_bridge': 'bridge_march',
  'seated_db_chest_press': 'seated_punches',
  'seated_db_row': 'seated_row_squeeze',
  'seated_db_press': 'seated_arm_press',
  'db_push_press': 'db_shoulder_press',
  'db_curl_press': 'db_curl',
  'db_sit_to_stand': 'sit_to_stand',
  'band_deadlift': 'db_rdl',
  'band_squat': 'squat',
  'band_assisted_pull_up': 'pull_up',
  'bar_supported_knee_lift': 'hanging_knee_raise',
  'bar_single_knee_lift': 'hanging_knee_raise',
  'step_tap': 'march',
  'low_step_up': 'march',
  'step_mountain_climber': 'mountain_climber',
  'decline_plank': 'plank',
  'hanging_side_knee_raise': 'hanging_knee_raise',
  'db_fly': 'db_floor_press',
  'db_squeeze_press': 'db_floor_press',
  'band_chest_press': 'seated_punches',
  'band_pushup': 'pushup',
  'db_front_raise': 'shoulder_raise',
  'band_curl': 'db_curl',
  'band_triceps_extension': 'db_overhead_triceps',
  'db_suitcase_carry': 'march',
  'db_dead_bug': 'dead_bug',
  'band_dead_bug': 'dead_bug',
  'db_hip_bridge': 'glute_bridge',
  'db_split_squat': 'lunge',
  'db_calf_raise': 'calf_raise',
  'db_sumo_squat': 'squat',
  'band_glute_bridge': 'glute_bridge',
  'band_kickback': 'glute_kickback',
  'chin_up': 'pull_up',
  'negative_pull_up': 'pull_up',
  'incline_pushup': 'knee_pushup',
  'decline_pushup': 'pushup',
  'bulgarian_split_squat': 'lunge',
  'elevated_bridge': 'glute_bridge',
  'rope_high_knee': 'high_knees',
  'standing_hip_flexion': 'single_leg_stand',
  'bridge_march': 'glute_bridge',
  'bent_knee_calf_raise': 'calf_raise',
  'band_knee_extension': 'mini_squat',
  'wall_plus': 'wall_pushup',
};

/// Props drawn behind the figure, such as a wall or chair.
const _props = {
  'wall_pushup': 'wall',
  'wall_sit': 'wallLeft',
  'calf_stretch': 'wall',
  'wall_finger_walk': 'wall',
  'pull_up': 'bar',
  'scap_pull_up': 'bar',
  'hanging_knee_raise': 'bar',
  'hanging_leg_raise': 'bar',
  'dead_hang': 'bar',
  'wall_slide': 'wall',
  'sciatic_glide': 'chair',
  'hamstring_stretch': 'chair',
  'chin_tuck': 'chair',
  'ankle_pumps': 'chair',
  'seated_hamstring_curl': 'chair',
  'wall_plus': 'wall',
  'sit_to_stand': 'chair',
  'seated_march': 'chair',
  'seated_knee_extension': 'chair',
  'seated_heel_toe_raise': 'chair',
  'seated_arm_press': 'chair',
  'seated_row_squeeze': 'chair',
  'seated_punches': 'chair',
};

/// The prop drawn behind an exercise's demo ('chair', 'wall', ...), if any.
String? demoPropFor(String exerciseId) => _props[_aliases[exerciseId] ?? exerciseId];

bool hasDemo(String exerciseId) => _demos.containsKey(_aliases[exerciseId] ?? exerciseId);

class ExerciseDemo extends StatefulWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.height = 220});
  final String exerciseId;
  final double height;

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> with SingleTickerProviderStateMixin {
  late final String _id = _aliases[widget.exerciseId] ?? widget.exerciseId;
  late final List<DemoPose> _frames = _demos[_id] ?? const [];
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1300 * _frames.length),
  );
  bool _playing = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (_frames.length > 1 && !reduce && _playing) {
      _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  DemoPose _poseAt(double t) {
    final n = _frames.length;
    if (n == 1) return _frames.first;
    // Go through frames and back to the start, easing at each frame.
    final pos = t * n;
    final i = pos.floor() % n;
    final local = Curves.easeInOut.transform(pos - pos.floor());
    final a = _frames[i];
    final b = _frames[(i + 1) % n];
    return {
      for (final k in {...a.keys, ...b.keys}) k: Offset.lerp(a[k] ?? b[k], b[k] ?? a[k], local)!,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_frames.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Animated demonstration',
      child: GestureDetector(
        onTap: () => setState(() {
          _playing = !_playing;
          _playing ? _c.repeat() : _c.stop();
        }),
        child: Container(
          height: widget.height,
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)),
          child: Semantics(
            label: 'Animated demonstration. Tap to pause or play. The steps are written below.',
            image: true,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                size: Size.infinite,
                painter: _FigurePainter(
                  _poseAt(_c.value),
                  prop: _props[_id],
                  bodyFill: scheme.primaryContainer,
                  farFill: Color.alphaBlend(
                    scheme.primaryContainer.withValues(alpha: 0.45),
                    scheme.surfaceContainerHighest,
                  ),
                  outlineColor: scheme.primary,
                  floor: scheme.outlineVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(
    this.pose, {
    this.prop,
    required this.bodyFill,
    required this.farFill,
    required this.outlineColor,
    required this.floor,
  });
  final DemoPose pose;
  final String? prop;
  final Color bodyFill;
  final Color farFill;
  final Color outlineColor;
  final Color floor;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.height;
    final dx = (size.width - side) / 2;
    Offset p(Offset o) => Offset(dx + o.dx * side, o.dy * side);
    final w = side * 0.035;

    final floorPaint = Paint()
      ..color = floor
      ..strokeWidth = 3;
    canvas.drawLine(Offset(0, 0.9 * side + w / 2), Offset(size.width, 0.9 * side + w / 2), floorPaint);
    if (prop == 'wall') {
      canvas.drawLine(p(const Offset(0.83, 0.05)), p(const Offset(0.83, 0.9)), floorPaint..strokeWidth = 6);
    } else if (prop == 'bar') {
      canvas.drawLine(p(const Offset(0.30, 0.05)), p(const Offset(0.80, 0.05)), floorPaint..strokeWidth = 6);
    } else if (prop == 'wallLeft') {
      canvas.drawLine(p(const Offset(0.32, 0.05)), p(const Offset(0.32, 0.9)), floorPaint..strokeWidth = 6);
    } else if (prop == 'chair') {
      final chair = Paint()
        ..color = floor
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p(const Offset(0.33, 0.69)), p(const Offset(0.55, 0.69)), chair);
      canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.35, 0.9)), chair);
      canvas.drawLine(p(const Offset(0.53, 0.69)), p(const Offset(0.53, 0.9)), chair);
      canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.33, 0.40)), chair);
    }

    // Smooth outline figure: each body part is a rounded capsule. Parts in the
    // same layer are drawn outline-first, then filled, so they merge into one
    // smooth shape with no lines where they join.
    final edge = side * 0.012;
    Paint cap(Color c, double width) => Paint()
      ..color = c
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // (from, to, width as a share of the box)
    final parts = <String, List<(String, String, double)>>{
      'far': [('hip', 'kn2', 0.07), ('kn2', 'an2', 0.055), ('sh', 'el2', 0.05), ('el2', 'wr2', 0.042)],
      'body': [('sh', 'hip', 0.11), ('hip', 'kn', 0.075), ('kn', 'an', 0.058)],
      'arm': [('sh', 'el', 0.052), ('el', 'wr', 0.044)],
    };

    Offset? toe(String ankle) {
      final a = pose[ankle];
      if (a == null) return null;
      // Toes stay on the floor unless the whole foot is lifted.
      return Offset(a.dx + 0.07, a.dy > 0.84 ? 0.9 : a.dy + 0.01);
    }

    void layer(String name, Color fill, {String? ankle, bool head = false}) {
      final segs = [
        for (final (a, b, wd) in parts[name]!)
          if (pose[a] != null && pose[b] != null) (p(pose[a]!), p(pose[b]!), wd * side),
        if (ankle != null && toe(ankle) != null) (p(pose[ankle]!), p(toe(ankle)!), 0.04 * side),
      ];
      final h = head ? pose['head'] : null;
      final neck = h != null && pose['sh'] != null ? (p(h), p(pose['sh']!), 0.045 * side) : null;
      final all = [...segs, ?neck];
      for (final pass in [true, false]) {
        final color = pass ? outlineColor : fill;
        final extra = pass ? edge * 2 : 0.0;
        for (final (a, b, wd) in all) {
          canvas.drawLine(a, b, cap(color, wd + extra));
        }
        if (h != null) canvas.drawCircle(p(h), side * 0.058 + extra / 2, Paint()..color = color);
      }
    }

    layer('far', farFill, ankle: 'an2');
    layer('body', bodyFill, ankle: 'an', head: true);
    layer('arm', bodyFill);
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.pose != pose || old.bodyFill != bodyFill;
}
