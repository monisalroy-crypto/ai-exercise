import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';

/// Free, built-in animated demos: a see-through, glowing body with its skeleton
/// and joints drawn on top, drawn by the app from keyframes, so there are no
/// video files, licences or downloads.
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
  'seated_db_curl': [
    _with(_seated, const {'el': Offset(0.43, 0.55), 'wr': Offset(0.47, 0.67)}),
    _with(_seated, const {'el': Offset(0.43, 0.55), 'wr': Offset(0.50, 0.43)}),
  ],
  'seated_overhead_triceps': [
    _with(_seated, const {'el': Offset(0.45, 0.27), 'wr': Offset(0.37, 0.37)}),
    _with(_seated, const {'el': Offset(0.45, 0.27), 'wr': Offset(0.46, 0.14)}),
  ],
  'seated_front_raise': [
    _with(_seated, const {'el': Offset(0.43, 0.55), 'wr': Offset(0.45, 0.67)}),
    _with(_seated, const {'el': Offset(0.53, 0.42), 'wr': Offset(0.65, 0.42)}),
  ],
  'seated_band_leg_press': [
    _with(_seated, const {
      'el': Offset(0.48, 0.53),
      'wr': Offset(0.56, 0.54),
      'kn': Offset(0.56, 0.52),
      'an': Offset(0.62, 0.66),
    }),
    _with(_seated, const {
      'el': Offset(0.50, 0.53),
      'wr': Offset(0.58, 0.56),
      'kn': Offset(0.66, 0.62),
      'an': Offset(0.85, 0.60),
    }),
  ],
  'seated_leg_raise': [
    _with(_seated, const {'el': Offset(0.43, 0.55), 'wr': Offset(0.45, 0.66)}),
    _with(_seated, const {
      'el': Offset(0.43, 0.55),
      'wr': Offset(0.45, 0.66),
      'kn': Offset(0.63, 0.63),
      'an': Offset(0.82, 0.58),
    }),
  ],
  'seated_knee_tuck': [
    _with(_seated, const {
      'head': Offset(0.41, 0.30),
      'sh': Offset(0.40, 0.42),
      'el': Offset(0.42, 0.55),
      'wr': Offset(0.45, 0.66),
    }),
    _with(_seated, const {
      'head': Offset(0.37, 0.31),
      'sh': Offset(0.37, 0.43),
      'el': Offset(0.41, 0.55),
      'wr': Offset(0.45, 0.66),
      'kn': Offset(0.55, 0.52),
      'an': Offset(0.66, 0.68),
    }),
  ],
  'seated_lean_back': [
    _with(_seated, const {'el': Offset(0.50, 0.50), 'wr': Offset(0.45, 0.46)}),
    _with(_seated, const {
      'head': Offset(0.35, 0.32),
      'sh': Offset(0.36, 0.44),
      'el': Offset(0.45, 0.51),
      'wr': Offset(0.40, 0.47),
    }),
  ],
  'seated_elbow_to_knee': [
    _with(_seated, const {'el': Offset(0.50, 0.30), 'wr': Offset(0.44, 0.29)}),
    _with(_seated, const {
      'head': Offset(0.49, 0.34),
      'sh': Offset(0.46, 0.45),
      'el': Offset(0.56, 0.50),
      'wr': Offset(0.49, 0.37),
      'kn': Offset(0.58, 0.55),
      'an': Offset(0.63, 0.80),
    }),
  ],
  'seated_uppercuts': [
    _with(_seated, const {
      'el': Offset(0.47, 0.53),
      'wr': Offset(0.52, 0.43),
      'el2': Offset(0.46, 0.53),
      'wr2': Offset(0.51, 0.43),
    }),
    _with(_seated, const {
      'el': Offset(0.50, 0.40),
      'wr': Offset(0.55, 0.27),
      'el2': Offset(0.46, 0.53),
      'wr2': Offset(0.51, 0.43),
    }),
    _with(_seated, const {
      'el': Offset(0.47, 0.53),
      'wr': Offset(0.52, 0.43),
      'el2': Offset(0.50, 0.40),
      'wr2': Offset(0.55, 0.27),
    }),
  ],
  'seated_fast_feet': [
    _with(_seated, const {
      'el': Offset(0.43, 0.55),
      'wr': Offset(0.46, 0.66),
      'kn': Offset(0.62, 0.63),
      'an': Offset(0.63, 0.86),
      'kn2': Offset(0.62, 0.66),
      'an2': Offset(0.62, 0.90),
    }),
    _with(_seated, const {
      'el': Offset(0.43, 0.55),
      'wr': Offset(0.46, 0.66),
      'kn2': Offset(0.62, 0.63),
      'an2': Offset(0.63, 0.86),
    }),
  ],
  'seated_chest_opener': [
    _with(_seated, const {'el': Offset(0.51, 0.29), 'wr': Offset(0.44, 0.27)}),
    _with(_seated, const {'head': Offset(0.43, 0.29), 'el': Offset(0.36, 0.31), 'wr': Offset(0.42, 0.26)}),
  ],
  'seated_forward_reach': [
    _with(_seated, const {'el': Offset(0.52, 0.46), 'wr': Offset(0.62, 0.48)}),
    _with(_seated, const {
      'head': Offset(0.60, 0.47),
      'sh': Offset(0.53, 0.50),
      'el': Offset(0.60, 0.65),
      'wr': Offset(0.64, 0.80),
    }),
  ],
  'seated_cat_cow': [
    _with(_seated, const {
      'head': Offset(0.42, 0.28),
      'sh': Offset(0.40, 0.41),
      'el': Offset(0.51, 0.53),
      'wr': Offset(0.60, 0.63),
    }),
    _with(_seated, const {
      'head': Offset(0.50, 0.36),
      'sh': Offset(0.46, 0.44),
      'el': Offset(0.53, 0.55),
      'wr': Offset(0.60, 0.63),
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
    _allFours,
    _with(_allFours, const {
      'el': Offset(0.79, 0.60),
      'wr': Offset(0.92, 0.58),
      'el2': Offset(0.65, 0.76),
      'wr2': Offset(0.65, 0.90),
      'kn2': Offset(0.17, 0.61),
      'an2': Offset(0.02, 0.60),
    }),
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
      'el2': const Offset(0.65, 0.40),
      'wr2': const Offset(0.65, 0.53),
    },
    {
      for (final e in _stand.entries) e.key: e.value.translate(0.15, 0),
      'el': const Offset(0.72, 0.12),
      'wr': const Offset(0.80, 0.02),
      'el2': const Offset(0.65, 0.40),
      'wr2': const Offset(0.65, 0.53),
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
    _with(_seated, const {'an': Offset(0.74, 0.86), 'kn2': Offset(0.62, 0.66), 'an2': Offset(0.62, 0.90)}),
    _with(_seated, const {'an': Offset(0.52, 0.85), 'kn2': Offset(0.62, 0.66), 'an2': Offset(0.62, 0.90)}),
  ],
  'ankle_pumps': [
    _seated,
    _with(_seated, const {'an': Offset(0.65, 0.88)}),
  ],
  'short_arc_quad': [
    _with(_lying, const {
      'kn': Offset(0.68, 0.80),
      'an': Offset(0.84, 0.89),
      'kn2': Offset(0.70, 0.87),
      'an2': Offset(0.88, 0.88),
    }),
    _with(_lying, const {
      'kn': Offset(0.68, 0.80),
      'an': Offset(0.86, 0.78),
      'kn2': Offset(0.70, 0.87),
      'an2': Offset(0.88, 0.88),
    }),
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
  // Warm-up moves and stretches added December 2026.
  'leg_swings': [
    _with(_stand, const {
      'kn': Offset(0.58, 0.70),
      'an': Offset(0.69, 0.86),
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
      'el': Offset(0.42, 0.37),
      'wr': Offset(0.40, 0.50),
    }),
    _with(_stand, const {
      'kn': Offset(0.43, 0.70),
      'an': Offset(0.34, 0.86),
      'el': Offset(0.58, 0.37),
      'wr': Offset(0.62, 0.48),
    }),
  ],
  'standing_knee_hug': [
    _stand,
    _with(_stand, const {
      'kn': Offset(0.62, 0.43),
      'an': Offset(0.58, 0.61),
      'el': Offset(0.58, 0.37),
      'wr': Offset(0.64, 0.45),
      'el2': Offset(0.58, 0.37),
      'wr2': Offset(0.64, 0.45),
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
    }),
  ],
  'thread_the_needle': [
    _allFours,
    _with(_allFours, const {
      'head': Offset(0.64, 0.83),
      'sh': Offset(0.61, 0.72),
      'el': Offset(0.53, 0.86),
      'wr': Offset(0.42, 0.89),
      'el2': Offset(0.65, 0.76),
      'wr2': Offset(0.65, 0.90),
    }),
  ],
  'lying_figure4_stretch': [
    _lyingKneesBent,
    _with(_lying, const {
      'el': Offset(0.40, 0.79),
      'wr': Offset(0.52, 0.72),
      'kn': Offset(0.62, 0.70),
      'an': Offset(0.62, 0.66),
      'kn2': Offset(0.57, 0.68),
      'an2': Offset(0.71, 0.74),
    }),
  ],
  'wall_lean_stretch': [
    const {
      'head': Offset(0.53, 0.13),
      'sh': Offset(0.50, 0.26),
      'el': Offset(0.64, 0.33),
      'wr': Offset(0.78, 0.38),
      'hip': Offset(0.44, 0.52),
      'kn': Offset(0.44, 0.71),
      'an': Offset(0.44, 0.90),
    },
    const {
      'head': Offset(0.67, 0.50),
      'sh': Offset(0.62, 0.45),
      'el': Offset(0.70, 0.42),
      'wr': Offset(0.78, 0.38),
      'hip': Offset(0.36, 0.50),
      'kn': Offset(0.41, 0.70),
      'an': Offset(0.41, 0.90),
    },
  ],
  'upper_back_stretch': [
    _with(_seated, const {'el': Offset(0.53, 0.47), 'wr': Offset(0.64, 0.44)}),
    _with(_seated, const {
      'head': Offset(0.52, 0.37),
      'sh': Offset(0.47, 0.43),
      'el': Offset(0.60, 0.47),
      'wr': Offset(0.72, 0.46),
    }),
  ],
  'wrist_extensor_stretch': [
    _with(_seated, const {
      'el': Offset(0.56, 0.42),
      'wr': Offset(0.69, 0.42),
      'el2': Offset(0.47, 0.55),
      'wr2': Offset(0.57, 0.62),
    }),
    _with(_seated, const {
      'el': Offset(0.56, 0.42),
      'wr': Offset(0.69, 0.44),
      'el2': Offset(0.53, 0.50),
      'wr2': Offset(0.66, 0.45),
    }),
  ],
  'sphinx_stretch': [
    _with(_lying, const {'el': Offset(0.30, 0.89), 'wr': Offset(0.17, 0.89)}),
    _with(_lying, const {
      'head': Offset(0.20, 0.66),
      'sh': Offset(0.28, 0.76),
      'el': Offset(0.28, 0.89),
      'wr': Offset(0.15, 0.89),
    }),
  ],
  'kneeling_hip_flexor_stretch': [
    const {
      'head': Offset(0.46, 0.31),
      'sh': Offset(0.45, 0.44),
      'el': Offset(0.52, 0.56),
      'wr': Offset(0.60, 0.67),
      'hip': Offset(0.45, 0.70),
      'kn': Offset(0.63, 0.73),
      'an': Offset(0.66, 0.90),
      'kn2': Offset(0.42, 0.89),
      'an2': Offset(0.23, 0.89),
    },
    const {
      'head': Offset(0.52, 0.32),
      'sh': Offset(0.51, 0.45),
      'el': Offset(0.57, 0.57),
      'wr': Offset(0.64, 0.68),
      'hip': Offset(0.50, 0.71),
      'kn': Offset(0.68, 0.74),
      'an': Offset(0.66, 0.90),
      'kn2': Offset(0.41, 0.89),
      'an2': Offset(0.22, 0.89),
    },
  ],
  'seated_hip_flexor_stretch': [
    _with(_seated, const {'el': Offset(0.38, 0.52), 'wr': Offset(0.34, 0.45)}),
    _with(_seated, const {
      'el': Offset(0.38, 0.52),
      'wr': Offset(0.34, 0.45),
      'hip': Offset(0.46, 0.67),
      'kn': Offset(0.40, 0.84),
      'an': Offset(0.22, 0.89),
    }),
  ],
  // ---------- Demos added 14 December 2026 ----------
  'squat_jump': [
    const {
      'head': Offset(0.68, 0.39),
      'sh': Offset(0.60, 0.49),
      'el': Offset(0.52, 0.58),
      'wr': Offset(0.46, 0.66),
      'hip': Offset(0.43, 0.70),
      'kn': Offset(0.615, 0.735),
      'an': Offset(0.52, 0.90),
    },
    const {
      'head': Offset(0.50, 0.06),
      'sh': Offset(0.50, 0.19),
      'el': Offset(0.56, 0.11),
      'wr': Offset(0.60, 0.03),
      'hip': Offset(0.50, 0.46),
      'kn': Offset(0.50, 0.65),
      'an': Offset(0.51, 0.84),
    },
  ],
  'nordic_hamstring': [
    const {
      'head': Offset(0.40, 0.22),
      'sh': Offset(0.40, 0.35),
      'el': Offset(0.47, 0.46),
      'wr': Offset(0.43, 0.40),
      'hip': Offset(0.40, 0.62),
      'kn': Offset(0.40, 0.90),
      'an': Offset(0.18, 0.90),
    },
    const {
      'head': Offset(0.86, 0.43),
      'sh': Offset(0.78, 0.52),
      'el': Offset(0.82, 0.63),
      'wr': Offset(0.86, 0.73),
      'hip': Offset(0.60, 0.70),
      'kn': Offset(0.40, 0.90),
      'an': Offset(0.18, 0.90),
    },
  ],
  'backward_walk': [
    _with(_stand, const {
      'kn2': Offset(0.45, 0.72),
      'an2': Offset(0.37, 0.89),
      'el': Offset(0.54, 0.39),
      'wr': Offset(0.58, 0.51),
      'el2': Offset(0.46, 0.39),
      'wr2': Offset(0.42, 0.51),
    }),
    _with(_stand, const {
      'kn': Offset(0.45, 0.72),
      'an': Offset(0.37, 0.89),
      'kn2': Offset(0.50, 0.71),
      'an2': Offset(0.50, 0.90),
      'el': Offset(0.46, 0.39),
      'wr': Offset(0.42, 0.51),
      'el2': Offset(0.54, 0.39),
      'wr2': Offset(0.58, 0.51),
    }),
  ],
  'wheelchair_push': [
    _with(_seated, const {'el': Offset(0.34, 0.50), 'wr': Offset(0.38, 0.63)}),
    _with(_seated, const {'el': Offset(0.50, 0.56), 'wr': Offset(0.60, 0.68)}),
  ],
  'pursed_lip_breathing': [
    _seated,
    _with(_seated, const {'head': Offset(0.44, 0.29), 'sh': Offset(0.42, 0.405), 'el': Offset(0.47, 0.545)}),
  ],
  'open_book': [
    const {
      'head': Offset(0.16, 0.82),
      'sh': Offset(0.27, 0.84),
      'el': Offset(0.35, 0.80),
      'wr': Offset(0.43, 0.77),
      'el2': Offset(0.36, 0.88),
      'wr2': Offset(0.45, 0.88),
      'hip': Offset(0.52, 0.85),
      'kn': Offset(0.62, 0.74),
      'an': Offset(0.76, 0.88),
    },
    const {
      'head': Offset(0.16, 0.81),
      'sh': Offset(0.27, 0.83),
      'el': Offset(0.27, 0.71),
      'wr': Offset(0.27, 0.59),
      'el2': Offset(0.36, 0.88),
      'wr2': Offset(0.45, 0.88),
      'hip': Offset(0.52, 0.85),
      'kn': Offset(0.62, 0.74),
      'an': Offset(0.76, 0.88),
    },
    const {
      'head': Offset(0.17, 0.80),
      'sh': Offset(0.27, 0.83),
      'el': Offset(0.19, 0.78),
      'wr': Offset(0.10, 0.76),
      'el2': Offset(0.36, 0.88),
      'wr2': Offset(0.45, 0.88),
      'hip': Offset(0.52, 0.85),
      'kn': Offset(0.62, 0.74),
      'an': Offset(0.76, 0.88),
    },
  ],
};

/// Exercises that share another exercise's movement.
const _aliases = {
  'jog_drills': 'high_knees',
  'pressure_relief': 'seated_forward_reach',
  'pelvic_floor_slow': 'pursed_lip_breathing',
  'pelvic_floor_quick': 'pursed_lip_breathing',
  'seated_tummy_brace': 'pursed_lip_breathing',
  'dual_stand_count': 'single_leg_stand',
  'dual_march_names': 'march',
  'dual_heel_toe_months': 'march',
  'bed_glute_squeeze': 'quad_set',
  'heel_thump': 'calf_raise',
  'stomp_march': 'march',
  'small_jumps': 'jumping_jacks',
  'wall_back_press': 'scap_squeeze',
  'wrist_extension_hold': 'scap_squeeze',
  'shoulder_turnout_hold': 'scap_squeeze',
  'calf_raise_hold': 'calf_raise',
  'side_lying_hip_hold': 'standing_hip_abduction',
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
  'jump_rope': 'calf_raise',
  'rope_alt_step': 'march',
  'rope_step_over': 'march',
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
  'wheelchair_push': 'chair',
  'pursed_lip_breathing': 'chair',
  'seated_band_external_rotation': 'chair',
  'seated_db_curl': 'chair',
  'seated_overhead_triceps': 'chair',
  'seated_lateral_raise': 'chair',
  'seated_front_raise': 'chair',
  'seated_band_pull_apart': 'chair',
  'seated_band_leg_press': 'chair',
  'seated_leg_raise': 'chair',
  'seated_knee_tuck': 'chair',
  'seated_lean_back': 'chair',
  'seated_elbow_to_knee': 'chair',
  'seated_bottle_twist': 'chair',
  'seated_jacks': 'chair',
  'seated_uppercuts': 'chair',
  'seated_fast_feet': 'chair',
  'seated_arm_circles': 'chair',
  'seated_chest_opener': 'chair',
  'seated_neck_side_stretch': 'chair',
  'seated_forward_reach': 'chair',
  'seated_cat_cow': 'chair',
  'upper_back_stretch': 'chair',
  'wrist_extensor_stretch': 'chair',
  'seated_hip_flexor_stretch': 'chair',
  'wall_lean_stretch': 'wall',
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

bool hasDemo(String exerciseId) =>
    _demos.containsKey(_aliases[exerciseId] ?? exerciseId) ||
    _frontDemos.containsKey(exerciseId) ||
    _frontDemos.containsKey(_aliases[exerciseId] ?? exerciseId);

/// Moves done with one arm or leg at a time: the other limb stays where it
/// was in the first frame (on the floor, on the chair, by the side).
const _oneSided = {
  'open_book',
  'seated_band_leg_press',
  'seated_leg_raise',
  'seated_elbow_to_knee',
  'seated_knee_extension',
  'heel_slide',
  'prone_quad_stretch',
  'glute_kickback',
  'sciatic_glide',
  'quad_set',
  'standing_quad_stretch',
  'leg_swings',
  'thread_the_needle',
  'seated_hip_flexor_stretch',
};

const _limbPairs = [('el2', 'el'), ('wr2', 'wr'), ('kn2', 'kn'), ('an2', 'an')];

/// Joints every resolved frame has, so the figure always has two arms and two legs.
const demoJoints = ['head', 'sh', 'el', 'wr', 'hip', 'kn', 'an', 'el2', 'wr2', 'kn2', 'an2'];

/// Frames with the far arm and leg filled in. For two-sided moves the far
/// limb moves with the near one (hidden behind it in side view); for
/// one-sided moves it stays in its starting place.
List<DemoPose> demoFramesFor(String exerciseId) {
  final id = _aliases[exerciseId] ?? exerciseId;
  final raw = _demos[id] ?? const <DemoPose>[];
  if (raw.isEmpty) return const [];
  final rest = raw.first;
  final oneSided = _oneSided.contains(id);
  return [
    for (final f in raw)
      {
        ...f,
        for (final (far, near) in _limbPairs)
          if (!f.containsKey(far)) far: (oneSided ? (rest[far] ?? rest[near]) : f[near])!,
      },
  ];
}

/// How a band is drawn for each band exercise.
enum BandStyle { anchorFront, anchorHigh, standOn, knees, hands, foot, footToHand }

const _bandStyles = {
  'band_curl': BandStyle.standOn,
  'band_triceps_extension': BandStyle.standOn,
  'band_squat': BandStyle.standOn,
  'band_deadlift': BandStyle.standOn,
  'band_side_step': BandStyle.knees,
  'band_glute_bridge': BandStyle.knees,
  'band_clamshell': BandStyle.knees,
  'band_chest_press': BandStyle.hands,
  'band_chest_fly': BandStyle.hands,
  'band_pull_apart': BandStyle.hands,
  'band_pushup': BandStyle.hands,
  'band_face_pull': BandStyle.anchorHigh,
  'band_triceps_pushdown': BandStyle.anchorHigh,
  'band_woodchop': BandStyle.anchorHigh,
  'band_eversion': BandStyle.foot,
  'seated_hamstring_curl': BandStyle.foot,
  'band_knee_extension': BandStyle.foot,
  'band_kickback': BandStyle.footToHand,
  'seated_band_leg_press': BandStyle.footToHand,
  'seated_band_pull_apart': BandStyle.hands,
  'seated_band_external_rotation': BandStyle.hands,
};

/// What equipment the demo draws for an exercise, or null for none.
String? demoEquipmentFor(String exerciseId) {
  final e = exercisesById[exerciseId];
  if (e == null) return null;
  return switch (e.equipment) {
    Equipment.dumbbells || Equipment.waterBottles => 'dumbbell',
    Equipment.kettlebell => 'kettlebell',
    Equipment.resistanceBand => 'band',
    Equipment.pullUpBar => 'bar',
    Equipment.stairs => 'step',
    Equipment.jumpRope => 'rope',
    Equipment.chair => 'chair',
    Equipment.none || Equipment.mat => null,
  };
}

BandStyle bandStyleFor(String exerciseId) => _bandStyles[exerciseId] ?? BandStyle.anchorFront;

// ---------- Front view ----------

/// Hand-made front views where the side view can't show the move.
final Map<String, List<DemoPose>> _frontDemos = {
  'seated_lateral_raise': [
    _seatedFront(),
    _seatedFront({
      'elR': Offset(0.32, 0.44),
      'wrR': Offset(0.22, 0.43),
      'elL': Offset(0.68, 0.44),
      'wrL': Offset(0.78, 0.43),
    }),
  ],
  'seated_band_pull_apart': [
    _seatedFront({
      'elR': Offset(0.43, 0.47),
      'wrR': Offset(0.47, 0.46),
      'elL': Offset(0.57, 0.47),
      'wrL': Offset(0.53, 0.46),
    }),
    _seatedFront({
      'elR': Offset(0.31, 0.44),
      'wrR': Offset(0.21, 0.44),
      'elL': Offset(0.69, 0.44),
      'wrL': Offset(0.79, 0.44),
    }),
  ],
  'seated_bottle_twist': [
    _seatedFront({
      'head': Offset(0.48, 0.30),
      'elR': Offset(0.37, 0.53),
      'wrR': Offset(0.36, 0.62),
      'elL': Offset(0.50, 0.55),
      'wrL': Offset(0.38, 0.62),
    }),
    _seatedFront({
      'head': Offset(0.52, 0.30),
      'elR': Offset(0.50, 0.55),
      'wrR': Offset(0.62, 0.62),
      'elL': Offset(0.63, 0.53),
      'wrL': Offset(0.64, 0.62),
    }),
  ],
  'seated_jacks': [
    _seatedFront({
      'knR': Offset(0.47, 0.66),
      'anR': Offset(0.47, 0.90),
      'knL': Offset(0.53, 0.66),
      'anL': Offset(0.53, 0.90),
    }),
    _seatedFront({
      'elR': Offset(0.35, 0.26),
      'wrR': Offset(0.38, 0.14),
      'elL': Offset(0.65, 0.26),
      'wrL': Offset(0.62, 0.14),
      'knR': Offset(0.42, 0.66),
      'anR': Offset(0.34, 0.90),
      'knL': Offset(0.58, 0.66),
      'anL': Offset(0.66, 0.90),
    }),
  ],
  'seated_arm_circles': [
    _seatedFront({
      'elR': Offset(0.32, 0.42),
      'wrR': Offset(0.22, 0.40),
      'elL': Offset(0.68, 0.42),
      'wrL': Offset(0.78, 0.40),
    }),
    _seatedFront({
      'elR': Offset(0.32, 0.43),
      'wrR': Offset(0.23, 0.46),
      'elL': Offset(0.68, 0.43),
      'wrL': Offset(0.77, 0.46),
    }),
  ],
  'seated_neck_side_stretch': [
    _seatedFront({'wrR': Offset(0.38, 0.66), 'elR': Offset(0.39, 0.55)}),
    _seatedFront({'head': Offset(0.45, 0.31), 'wrR': Offset(0.38, 0.66), 'elR': Offset(0.39, 0.55)}),
  ],
  'jumping_jacks': [
    _front(),
    _front(
      elR: const Offset(0.33, 0.17),
      wrR: const Offset(0.36, 0.04),
      elL: const Offset(0.67, 0.17),
      wrL: const Offset(0.64, 0.04),
      knR: const Offset(0.38, 0.71),
      anR: const Offset(0.33, 0.90),
      knL: const Offset(0.62, 0.71),
      anL: const Offset(0.67, 0.90),
    ),
  ],
  'db_lateral_raise': [
    _front(),
    _front(
      elR: const Offset(0.29, 0.25),
      wrR: const Offset(0.17, 0.26),
      elL: const Offset(0.71, 0.25),
      wrL: const Offset(0.83, 0.26),
    ),
  ],
  'standing_hip_abduction': [_front(), _front(knL: const Offset(0.62, 0.70), anL: const Offset(0.69, 0.87))],
  'band_side_step': [
    _front(
      knR: const Offset(0.43, 0.70),
      anR: const Offset(0.42, 0.90),
      knL: const Offset(0.57, 0.70),
      anL: const Offset(0.58, 0.90),
    ),
    _front(
      knR: const Offset(0.40, 0.70),
      anR: const Offset(0.36, 0.90),
      knL: const Offset(0.60, 0.70),
      anL: const Offset(0.64, 0.90),
    ),
  ],
  'sumo_squat': [
    _front(
      anR: const Offset(0.38, 0.90),
      anL: const Offset(0.62, 0.90),
      knR: const Offset(0.40, 0.71),
      knL: const Offset(0.60, 0.71),
    ),
    _front(
      head: const Offset(0.50, 0.30),
      shR: const Offset(0.415, 0.43),
      shL: const Offset(0.585, 0.43),
      elR: const Offset(0.42, 0.55),
      wrR: const Offset(0.47, 0.62),
      elL: const Offset(0.58, 0.55),
      wrL: const Offset(0.53, 0.62),
      hipR: const Offset(0.45, 0.68),
      hipL: const Offset(0.55, 0.68),
      knR: const Offset(0.33, 0.73),
      anR: const Offset(0.38, 0.90),
      knL: const Offset(0.67, 0.73),
      anL: const Offset(0.62, 0.90),
    ),
  ],
  'arm_circles': [
    _front(
      elR: const Offset(0.30, 0.25),
      wrR: const Offset(0.19, 0.23),
      elL: const Offset(0.70, 0.25),
      wrL: const Offset(0.81, 0.23),
    ),
    _front(
      elR: const Offset(0.30, 0.28),
      wrR: const Offset(0.20, 0.32),
      elL: const Offset(0.70, 0.28),
      wrL: const Offset(0.80, 0.32),
    ),
  ],
  'hip_circles': [
    _front(
      elR: const Offset(0.33, 0.39),
      wrR: const Offset(0.42, 0.50),
      elL: const Offset(0.67, 0.39),
      wrL: const Offset(0.58, 0.50),
      hipR: const Offset(0.41, 0.52),
      hipL: const Offset(0.51, 0.52),
      knR: const Offset(0.425, 0.71),
      knL: const Offset(0.535, 0.71),
    ),
    _front(
      elR: const Offset(0.33, 0.39),
      wrR: const Offset(0.46, 0.50),
      elL: const Offset(0.67, 0.39),
      wrL: const Offset(0.62, 0.50),
      hipR: const Offset(0.49, 0.52),
      hipL: const Offset(0.59, 0.52),
      knR: const Offset(0.465, 0.71),
      knL: const Offset(0.575, 0.71),
    ),
  ],
  'trunk_turns': [
    _front(
      shR: const Offset(0.44, 0.25),
      shL: const Offset(0.57, 0.25),
      elR: const Offset(0.33, 0.34),
      wrR: const Offset(0.42, 0.30),
      elL: const Offset(0.48, 0.36),
      wrL: const Offset(0.40, 0.31),
      anR: const Offset(0.41, 0.90),
      anL: const Offset(0.59, 0.90),
    ),
    _front(
      shR: const Offset(0.43, 0.25),
      shL: const Offset(0.56, 0.25),
      elR: const Offset(0.52, 0.36),
      wrR: const Offset(0.60, 0.31),
      elL: const Offset(0.67, 0.34),
      wrL: const Offset(0.58, 0.30),
      anR: const Offset(0.41, 0.90),
      anL: const Offset(0.59, 0.90),
    ),
  ],
  'standing_side_reach': [
    _front(),
    _front(
      head: const Offset(0.46, 0.14),
      shR: const Offset(0.39, 0.27),
      shL: const Offset(0.555, 0.245),
      elR: const Offset(0.37, 0.41),
      wrR: const Offset(0.37, 0.54),
      elL: const Offset(0.56, 0.11),
      wrL: const Offset(0.46, 0.02),
    ),
  ],
  'side_lunge_stretch': [
    _front(
      knR: const Offset(0.40, 0.71),
      anR: const Offset(0.33, 0.90),
      knL: const Offset(0.60, 0.71),
      anL: const Offset(0.67, 0.90),
    ),
    _front(
      head: const Offset(0.42, 0.21),
      shR: const Offset(0.34, 0.34),
      shL: const Offset(0.50, 0.34),
      elR: const Offset(0.32, 0.47),
      wrR: const Offset(0.35, 0.59),
      elL: const Offset(0.52, 0.47),
      wrL: const Offset(0.50, 0.60),
      hipR: const Offset(0.38, 0.61),
      hipL: const Offset(0.48, 0.61),
      knR: const Offset(0.30, 0.74),
      anR: const Offset(0.33, 0.90),
      knL: const Offset(0.58, 0.75),
      anL: const Offset(0.67, 0.90),
    ),
  ],
  // ---------- Front-only demos added 14 December 2026 ----------
  'lateral_hop': [
    _front(
      head: const Offset(0.40, 0.14),
      shR: const Offset(0.315, 0.27),
      shL: const Offset(0.485, 0.27),
      elR: const Offset(0.30, 0.41),
      wrR: const Offset(0.31, 0.53),
      elL: const Offset(0.50, 0.41),
      wrL: const Offset(0.49, 0.53),
      hipR: const Offset(0.35, 0.54),
      hipL: const Offset(0.45, 0.54),
      knR: const Offset(0.36, 0.72),
      anR: const Offset(0.37, 0.90),
      knL: const Offset(0.44, 0.72),
      anL: const Offset(0.43, 0.90),
    ),
    _front(
      head: const Offset(0.50, 0.06),
      shR: const Offset(0.415, 0.19),
      shL: const Offset(0.585, 0.19),
      elR: const Offset(0.38, 0.31),
      wrR: const Offset(0.36, 0.42),
      elL: const Offset(0.62, 0.31),
      wrL: const Offset(0.64, 0.42),
      hipR: const Offset(0.45, 0.46),
      hipL: const Offset(0.55, 0.46),
      knR: const Offset(0.455, 0.63),
      anR: const Offset(0.47, 0.80),
      knL: const Offset(0.545, 0.63),
      anL: const Offset(0.53, 0.80),
    ),
    _front(
      head: const Offset(0.60, 0.14),
      shR: const Offset(0.515, 0.27),
      shL: const Offset(0.685, 0.27),
      elR: const Offset(0.50, 0.41),
      wrR: const Offset(0.51, 0.53),
      elL: const Offset(0.70, 0.41),
      wrL: const Offset(0.69, 0.53),
      hipR: const Offset(0.55, 0.54),
      hipL: const Offset(0.65, 0.54),
      knR: const Offset(0.56, 0.72),
      anR: const Offset(0.57, 0.90),
      knL: const Offset(0.64, 0.72),
      anL: const Offset(0.63, 0.90),
    ),
  ],
  'side_shuffle': [
    _front(
      head: const Offset(0.48, 0.18),
      shR: const Offset(0.395, 0.31),
      shL: const Offset(0.565, 0.31),
      elR: const Offset(0.36, 0.43),
      wrR: const Offset(0.40, 0.52),
      elL: const Offset(0.60, 0.43),
      wrL: const Offset(0.56, 0.52),
      hipR: const Offset(0.43, 0.57),
      hipL: const Offset(0.53, 0.57),
      knR: const Offset(0.36, 0.72),
      anR: const Offset(0.33, 0.90),
      knL: const Offset(0.60, 0.72),
      anL: const Offset(0.63, 0.90),
    ),
    _front(
      head: const Offset(0.56, 0.18),
      shR: const Offset(0.475, 0.31),
      shL: const Offset(0.645, 0.31),
      elR: const Offset(0.44, 0.43),
      wrR: const Offset(0.48, 0.52),
      elL: const Offset(0.68, 0.43),
      wrL: const Offset(0.64, 0.52),
      hipR: const Offset(0.51, 0.57),
      hipL: const Offset(0.61, 0.57),
      knR: const Offset(0.50, 0.73),
      anR: const Offset(0.50, 0.90),
      knL: const Offset(0.62, 0.73),
      anL: const Offset(0.62, 0.90),
    ),
  ],
  'sideways_walk': [
    _front(
      knR: const Offset(0.42, 0.71),
      anR: const Offset(0.39, 0.90),
      knL: const Offset(0.58, 0.71),
      anL: const Offset(0.61, 0.90),
    ),
    _front(
      head: const Offset(0.54, 0.12),
      shR: const Offset(0.455, 0.25),
      shL: const Offset(0.625, 0.25),
      elR: const Offset(0.44, 0.39),
      wrR: const Offset(0.435, 0.52),
      elL: const Offset(0.64, 0.39),
      wrL: const Offset(0.645, 0.52),
      hipR: const Offset(0.49, 0.52),
      hipL: const Offset(0.59, 0.52),
      knR: const Offset(0.50, 0.71),
      anR: const Offset(0.51, 0.90),
      knL: const Offset(0.58, 0.71),
      anL: const Offset(0.57, 0.90),
    ),
  ],
  'plant_and_cut': [
    _front(
      knR: const Offset(0.44, 0.70),
      anR: const Offset(0.43, 0.90),
      knL: const Offset(0.56, 0.70),
      anL: const Offset(0.57, 0.90),
    ),
    _front(
      head: const Offset(0.44, 0.20),
      shR: const Offset(0.36, 0.33),
      shL: const Offset(0.53, 0.31),
      elR: const Offset(0.33, 0.45),
      wrR: const Offset(0.35, 0.56),
      elL: const Offset(0.58, 0.42),
      wrL: const Offset(0.62, 0.52),
      hipR: const Offset(0.43, 0.58),
      hipL: const Offset(0.53, 0.58),
      knR: const Offset(0.33, 0.72),
      anR: const Offset(0.26, 0.90),
      knL: const Offset(0.55, 0.74),
      anL: const Offset(0.56, 0.90),
    ),
  ],
  'seated_band_external_rotation': [
    _seatedFront({
      'elR': Offset(0.40, 0.55),
      'wrR': Offset(0.43, 0.58),
      'elL': Offset(0.60, 0.55),
      'wrL': Offset(0.57, 0.58),
    }),
    _seatedFront({
      'elR': Offset(0.40, 0.55),
      'wrR': Offset(0.27, 0.55),
      'elL': Offset(0.60, 0.55),
      'wrL': Offset(0.73, 0.55),
    }),
  ],
};

DemoPose _front({
  Offset head = const Offset(0.50, 0.12),
  Offset shR = const Offset(0.415, 0.25),
  Offset shL = const Offset(0.585, 0.25),
  Offset elR = const Offset(0.40, 0.39),
  Offset wrR = const Offset(0.395, 0.52),
  Offset elL = const Offset(0.60, 0.39),
  Offset wrL = const Offset(0.605, 0.52),
  Offset hipR = const Offset(0.45, 0.52),
  Offset hipL = const Offset(0.55, 0.52),
  Offset knR = const Offset(0.445, 0.71),
  Offset anR = const Offset(0.44, 0.90),
  Offset knL = const Offset(0.555, 0.71),
  Offset anL = const Offset(0.56, 0.90),
}) => {
  'head': head,
  'shR': shR,
  'shL': shL,
  'elR': elR,
  'wrR': wrR,
  'elL': elL,
  'wrL': wrL,
  'hipR': hipR,
  'hipL': hipL,
  'knR': knR,
  'anR': anR,
  'knL': knL,
  'anL': anL,
};

/// Front view made from a side-view frame: heights stay the same, limbs sit
/// either side of the body. Works for standing and seated moves.
DemoPose _frontFromSide(DemoPose s) {
  double y(String k) => s[k]!.dy;
  return _front(
    head: Offset(0.50, y('head')),
    shR: Offset(0.415, y('sh')),
    shL: Offset(0.585, y('sh')),
    elR: Offset(0.40, y('el')),
    wrR: Offset(0.395, y('wr')),
    elL: Offset(0.60, y('el2')),
    wrL: Offset(0.605, y('wr2')),
    hipR: Offset(0.45, y('hip')),
    hipL: Offset(0.55, y('hip')),
    knR: Offset(0.445, y('kn')),
    anR: Offset(0.44, y('an')),
    knL: Offset(0.555, y('kn2')),
    anL: Offset(0.56, y('an2')),
  );
}

/// Seated on a chair, seen from the front, with some joints moved.
DemoPose _seatedFront([Map<String, Offset> changes = const {}]) => {
  ..._frontFromSide({
    ..._seated,
    'el2': _seated['el']!,
    'wr2': _seated['wr']!,
    'kn2': _seated['kn']!,
    'an2': _seated['an']!,
  }),
  ...changes,
};

bool _upright(List<DemoPose> frames) => frames.every((f) => f['head']!.dy < f['hip']!.dy - 0.12);

/// Front-view frames, or empty when the move can only be shown from the side
/// (lying down, on hands and knees).
List<DemoPose> frontFramesFor(String exerciseId) {
  final own = _frontDemos[exerciseId] ?? _frontDemos[_aliases[exerciseId] ?? exerciseId];
  if (own != null) return own;
  final side = demoFramesFor(exerciseId);
  if (side.isEmpty || !_upright(side)) return const [];
  return [for (final f in side) _frontFromSide(f)];
}

bool hasFrontView(String exerciseId) => frontFramesFor(exerciseId).isNotEmpty;

class ExerciseDemo extends StatefulWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.height = 220, this.initialFront = false});
  final String exerciseId;
  final double height;

  /// Start on the front view when there is one.
  final bool initialFront;

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> with SingleTickerProviderStateMixin {
  late final String _id = _aliases[widget.exerciseId] ?? widget.exerciseId;
  late final List<DemoPose> _sideFrames = demoFramesFor(widget.exerciseId);
  late final List<DemoPose> _frontFrames = frontFramesFor(widget.exerciseId);
  late final String? _equipment = demoEquipmentFor(widget.exerciseId);
  late final BandStyle _band = bandStyleFor(widget.exerciseId);
  late bool _front = _sideFrames.isEmpty || (widget.initialFront && _frontFrames.isNotEmpty);
  List<DemoPose> get _frames => _front ? _frontFrames : _sideFrames;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1300 * (_sideFrames.isEmpty ? _frontFrames : _sideFrames).length.clamp(1, 99)),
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
    final frames = _frames;
    final n = frames.length;
    if (n == 1) return frames.first;
    // Go through frames and back to the start, easing at each frame.
    final pos = t * n;
    final i = pos.floor() % n;
    final local = Curves.easeInOut.transform(pos - pos.floor());
    final a = frames[i];
    final b = frames[(i + 1) % n];
    return {
      for (final k in {...a.keys, ...b.keys}) k: Offset.lerp(a[k] ?? b[k], b[k] ?? a[k], local)!,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_frames.isEmpty) return const SizedBox.shrink();
    const colors = _DemoColors(
      bodyFill: DemoPalette.fillTop,
      farFill: DemoPalette.fillBottom,
      outline: DemoPalette.edge,
      floor: DemoPalette.floor,
      kit: DemoPalette.kit,
      band: DemoPalette.band,
    );
    final prop = _props[_id] ?? (_equipment == 'chair' ? 'chair' : (_equipment == 'bar' ? 'bar' : null));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label:
              'Animated demonstration, ${_front ? 'front' : 'side'} view. Tap to pause or play. '
              'The steps are written below.',
          image: true,
          child: GestureDetector(
            onTap: () => setState(() {
              _playing = !_playing;
              _playing ? _c.repeat() : _c.stop();
            }),
            child: Container(
              height: widget.height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const RadialGradient(
                  radius: 0.9,
                  colors: [DemoPalette.backgroundCentre, DemoPalette.backgroundEdge],
                ),
              ),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _front
                      ? _FrontPainter(_poseAt(_c.value), prop: prop, equipment: _equipment, band: _band, colors: colors)
                      : _FigurePainter(
                          _poseAt(_c.value),
                          prop: prop,
                          equipment: _equipment,
                          band: _band,
                          colors: colors,
                        ),
                ),
              ),
            ),
          ),
        ),
        if (_frontFrames.isNotEmpty && _sideFrames.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Side')),
                ButtonSegment(value: true, label: Text('Front')),
              ],
              selected: {_front},
              onSelectionChanged: (v) => setState(() => _front = v.first),
            ),
          ),
      ],
    );
  }
}

class _DemoColors {
  const _DemoColors({
    required this.bodyFill,
    required this.farFill,
    required this.outline,
    required this.floor,
    required this.kit,
    required this.band,
  });
  final Color bodyFill;
  final Color farFill;
  final Color outline;
  final Color floor;
  final Color kit;
  final Color band;
}

Paint _cap(Color c, double width) => Paint()
  ..color = c
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..style = PaintingStyle.stroke;

/// Shared drawing of floor, props and equipment for both views.
abstract class _DemoPainterBase extends CustomPainter {
  _DemoPainterBase(this.pose, {this.prop, this.equipment, required this.band, required this.colors});
  final DemoPose pose;
  final String? prop;
  final String? equipment;
  final BandStyle band;
  final _DemoColors colors;

  late double side;
  late double dx;
  Offset p(Offset o) => Offset(dx + o.dx * side, o.dy * side);

  /// Raises the figure when it stands on a step.
  double get lift => equipment == 'step' ? 0.05 : 0;
  Offset? at(String k) => pose[k] == null ? null : p(pose[k]!.translate(0, -lift));

  void setUp(Size size) {
    side = size.height;
    dx = (size.width - side) / 2;
  }

  /// Faint grid behind the figure, like a motion-capture screen.
  void drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = DemoPalette.grid
      ..strokeWidth = 1;
    final step = side / 12;
    for (var x = dx % step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  /// A limb from [a] to [b]: [r1] and [r2] are the half-widths at each end and
  /// [bulge] widens the middle, like a muscle.
  Path limb(Offset a, Offset b, double r1, double r2, [double bulge = 0]) {
    final d = b - a;
    final len = d.distance;
    if (len < 0.5) return Path()..addOval(Rect.fromCircle(center: a, radius: math.max(r1, r2)));
    final n = Offset(-d.dy / len, d.dx / len);
    final ang = math.atan2(d.dy, d.dx);
    final rm = (r1 + r2) / 2 + bulge;
    final mid = (a + b) / 2;
    Offset ctl(double sgn) {
      final p0 = a + n * (sgn * r1);
      final p2 = b + n * (sgn * r2);
      final pm = mid + n * (sgn * rm);
      return pm * 2 - (p0 + p2) / 2;
    }

    final c1 = ctl(1);
    final c2 = ctl(-1);
    final end1 = b + n * r2;
    final end2 = a - n * r1;
    return Path()
      ..moveTo((a + n * r1).dx, (a + n * r1).dy)
      ..quadraticBezierTo(c1.dx, c1.dy, end1.dx, end1.dy)
      ..arcTo(Rect.fromCircle(center: b, radius: r2), ang + math.pi / 2, -math.pi, false)
      ..quadraticBezierTo(c2.dx, c2.dy, end2.dx, end2.dy)
      ..arcTo(Rect.fromCircle(center: a, radius: r1), ang - math.pi / 2, -math.pi, false)
      ..close();
  }

  /// A smooth closed shape through [pts].
  Path smoothClosed(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  /// Draws [parts] as one see-through, glowing body: a soft blue fill (overlaps
  /// don't show as darker seams), faint inner lines where parts overlap, and a
  /// bright glowing outline.
  void drawGlassBody(Canvas canvas, Size size, List<Path> parts, {bool far = false}) {
    if (parts.isEmpty) return;
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, far ? 0.2 : 0.42));
    final fill = Paint()
      ..shader = ui.Gradient.linear(Offset(dx, 0), Offset(dx + side * 0.3, side), const [
        DemoPalette.fillTop,
        DemoPalette.fillBottom,
      ]);
    for (final part in parts) {
      canvas.drawPath(part, fill);
    }
    final inner = Paint()
      ..color = DemoPalette.innerLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.004
      ..blendMode = BlendMode.srcATop;
    for (final part in parts) {
      canvas.drawPath(part, inner);
    }
    canvas.restore();
    for (final glow in [true, false]) {
      canvas.saveLayer(
        bounds,
        Paint()
          ..imageFilter = glow ? ui.ImageFilter.blur(sigmaX: side * 0.02, sigmaY: side * 0.02) : null
          ..color = Color.fromRGBO(0, 0, 0, far ? 0.45 : 1),
      );
      final edge = Paint()
        ..color = glow ? DemoPalette.glow : DemoPalette.edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * (glow ? 0.02 : 0.011);
      for (final part in parts) {
        canvas.drawPath(part, edge);
      }
      // Keep only the outer half of each line, so the outline traces the
      // whole body and not every part inside it.
      final cut = Paint()..blendMode = BlendMode.dstOut;
      for (final part in parts) {
        canvas.drawPath(part, cut);
      }
      canvas.restore();
    }
  }

  /// The skeleton: bones as lines and joints as dots.
  void drawSkeleton(Canvas canvas, List<(String, String)> bones, List<String> joints) {
    final bone = _cap(DemoPalette.bone.withValues(alpha: 0.92), side * 0.009);
    for (final (a, b) in bones) {
      if (at(a) != null && at(b) != null) canvas.drawLine(at(a)!, at(b)!, bone);
    }
    for (final j in joints) {
      final c = at(j);
      if (c == null) continue;
      canvas.drawCircle(c, side * 0.017, Paint()..color = DemoPalette.jointRing);
      canvas.drawCircle(c, side * 0.011, Paint()..color = DemoPalette.joint);
    }
  }

  void drawFloorAndProps(Canvas canvas, Size size, {required bool front}) {
    drawGrid(canvas, size);
    final w = side * 0.035;
    final floorPaint = Paint()
      ..color = colors.floor
      ..strokeWidth = 3;
    canvas.drawLine(Offset(0, 0.9 * side + w / 2), Offset(size.width, 0.9 * side + w / 2), floorPaint);
    final heavy = Paint()
      ..color = colors.floor
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    if (prop == 'bar') {
      canvas.drawLine(p(const Offset(0.25, 0.05)), p(const Offset(0.80, 0.05)), heavy);
    } else if (!front && prop == 'wall') {
      canvas.drawLine(p(const Offset(0.83, 0.05)), p(const Offset(0.83, 0.9)), heavy);
    } else if (!front && prop == 'wallLeft') {
      canvas.drawLine(p(const Offset(0.32, 0.05)), p(const Offset(0.32, 0.9)), heavy);
    } else if (prop == 'chair') {
      final chair = Paint()
        ..color = colors.floor
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke;
      if (front) {
        canvas.drawRect(Rect.fromPoints(p(const Offset(0.36, 0.40)), p(const Offset(0.64, 0.69))), chair);
        canvas.drawLine(p(const Offset(0.37, 0.69)), p(const Offset(0.37, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.63, 0.69)), p(const Offset(0.63, 0.9)), chair);
      } else {
        canvas.drawLine(p(const Offset(0.33, 0.69)), p(const Offset(0.55, 0.69)), chair);
        canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.35, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.53, 0.69)), p(const Offset(0.53, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.33, 0.40)), chair);
      }
    }
    if (equipment == 'step') {
      final r = RRect.fromRectAndRadius(
        Rect.fromPoints(p(const Offset(0.18, 0.85)), p(Offset(0.82, 0.9 + w / side / 2))),
        Radius.circular(side * 0.01),
      );
      canvas.drawRRect(r, Paint()..color = colors.floor);
    }
  }

  void drawDumbbell(Canvas canvas, Offset c, {bool faint = false}) {
    final color = faint ? colors.kit.withValues(alpha: 0.45) : colors.kit;
    final half = side * 0.045;
    canvas.drawLine(c.translate(-half, 0), c.translate(half, 0), _cap(color, side * 0.018));
    for (final sx in [-half, half]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(sx, 0), width: side * 0.03, height: side * 0.075),
          Radius.circular(side * 0.01),
        ),
        Paint()..color = color,
      );
    }
  }

  void drawKettlebell(Canvas canvas, Offset hand) {
    final body = hand.translate(0, side * 0.055);
    canvas.drawCircle(body, side * 0.042, Paint()..color = colors.kit);
    canvas.drawArc(
      Rect.fromCenter(center: hand.translate(0, side * 0.02), width: side * 0.05, height: side * 0.05),
      3.14,
      3.14,
      false,
      _cap(colors.kit, side * 0.012),
    );
  }

  /// Hands that hold weights or band ends: near first.
  List<Offset> hands();
  List<Offset> feet();
  List<Offset> knees();

  void drawKit(Canvas canvas) {
    final hs = hands();
    switch (equipment) {
      case 'dumbbell':
        for (final (i, h) in hs.indexed) {
          drawDumbbell(canvas, h, faint: i > 0 && this is _FigurePainter);
        }
      case 'kettlebell':
        if (hs.isNotEmpty) drawKettlebell(canvas, hs.first);
      case 'band':
        final paint = _cap(colors.band, side * 0.014);
        final f = feet();
        switch (band) {
          case BandStyle.standOn:
            for (final (i, h) in hs.indexed) {
              if (f.isNotEmpty) canvas.drawLine(f[i.clamp(0, f.length - 1)], h, paint);
            }
          case BandStyle.knees:
            final k = knees();
            if (k.length > 1) {
              canvas.drawLine(k[0], k[1], paint);
            } else if (k.isNotEmpty) {
              canvas.drawOval(Rect.fromCenter(center: k.first, width: side * 0.09, height: side * 0.05), paint);
            }
          case BandStyle.hands:
            if (hs.length > 1) canvas.drawLine(hs[0], hs[1], paint);
            if (hs.length == 1) canvas.drawLine(hs[0], at('sh')!, paint);
          case BandStyle.foot:
            if (f.isNotEmpty) canvas.drawLine(f.first, Offset(f.first.dx + side * 0.25, f.first.dy), paint);
          case BandStyle.footToHand:
            if (f.isNotEmpty && hs.isNotEmpty) canvas.drawLine(f.first, hs.first, paint);
          case BandStyle.anchorHigh || BandStyle.anchorFront when this is _FrontPainter:
            // The band runs toward or away from the viewer: show the handles.
            for (final h in hs) {
              canvas.drawCircle(h, side * 0.022, paint);
            }
          case BandStyle.anchorHigh:
            for (final h in hs) {
              canvas.drawLine(h, p(const Offset(0.92, 0.08)), paint);
            }
          case BandStyle.anchorFront:
            for (final h in hs) {
              canvas.drawLine(h, Offset(dx + 0.97 * side, h.dy), paint);
            }
        }
      case 'rope':
        if (hs.isEmpty) return;
        final a = hs.first;
        final b = hs.length > 1 ? hs[1] : hs.first;
        final floorY = p(const Offset(0, 0.93)).dy;
        final midX = (a.dx + b.dx) / 2;
        // A loop from one hand, down under the feet and back up to the other.
        final spread = this is _FrontPainter ? side * 0.12 : side * 0.22;
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(a.dx - spread, a.dy + side * 0.2, midX - spread, floorY, midX, floorY)
          ..cubicTo(midX + spread, floorY, b.dx + spread, b.dy + side * 0.2, b.dx, b.dy);
        canvas.drawPath(path, _cap(colors.kit, side * 0.01));
    }
  }
}

class _FigurePainter extends _DemoPainterBase {
  _FigurePainter(super.pose, {super.prop, super.equipment, required super.band, required super.colors});

  @override
  List<Offset> hands() => [
    ?at('wr'),
    if (at('wr2') != null && (pose['wr2']! - pose['wr']!).distance > 0.02) at('wr2')!,
  ];
  @override
  List<Offset> feet() => [?at('an')];
  @override
  List<Offset> knees() => [?at('kn')];

  /// Side view torso: chest at the front, seat at the back, narrower waist.
  Path _torso(Offset sh, Offset hip) {
    final d = hip - sh;
    final len = d.distance;
    if (len < 0.5) return limb(sh, hip, side * 0.06, side * 0.055);
    final u = d / len;
    final n = Offset(u.dy, -u.dx); // points to the front of the body
    Offset at(double t, double w) => sh + u * (len * t) + n * (w * side);
    const outline = [
      (-0.12, 0.03), (-0.05, 0.058), (0.15, 0.068), (0.35, 0.06), (0.6, 0.05), (0.85, 0.056), (1.02, 0.05), // front
      (1.12, 0.0), (1.05, -0.05), (0.92, -0.066), (0.7, -0.05), (0.45, -0.044), (0.15, -0.05), (-0.05, -0.045), // back
      (-0.12, -0.02),
    ];
    return smoothClosed([for (final (t, w) in outline) at(t, w)]);
  }

  @override
  void paint(Canvas canvas, Size size) {
    setUp(size);
    drawFloorAndProps(canvas, size, front: false);

    // See-through body built from shaped parts (tapered limbs with a muscle
    // bulge, a torso with chest and seat), then the skeleton on top.
    Offset? toe(String ankle) {
      final a = pose[ankle];
      if (a == null) return null;
      // Toes stay on the floor unless the whole foot is lifted.
      return p(Offset(a.dx + 0.075, a.dy > 0.84 ? 0.9 : a.dy + 0.01).translate(0, -lift));
    }

    double r(double v) => v * side;
    // The far arm and leg sit a little up and back, so both can be seen.
    final farShift = Offset(-0.018 * side, -0.012 * side);
    Offset? far(String k) => at(k) == null ? null : at(k)! + farShift;

    final sh = at('sh'), hip = at('hip'), head = at('head');
    final farParts = <Path>[
      if (hip != null && far('kn2') != null) limb(hip, far('kn2')!, r(0.058), r(0.04), r(0.008)),
      if (far('kn2') != null && far('an2') != null) limb(far('kn2')!, far('an2')!, r(0.038), r(0.024), r(0.01)),
      if (far('an2') != null && toe('an2') != null) limb(far('an2')!, toe('an2')! + farShift, r(0.022), r(0.014)),
      if (sh != null && far('el2') != null) limb(sh, far('el2')!, r(0.034), r(0.026), r(0.006)),
      if (far('el2') != null && far('wr2') != null) limb(far('el2')!, far('wr2')!, r(0.026), r(0.018), r(0.004)),
    ];
    final bodyParts = <Path>[
      if (sh != null && hip != null) _torso(sh, hip),
      if (sh != null && head != null) limb(sh, Offset.lerp(sh, head, 0.55)!, r(0.026), r(0.022)),
      if (sh != null && head != null) Path()..addOval(Rect.fromCenter(center: head, width: r(0.1), height: r(0.116))),
      if (hip != null && at('kn') != null) limb(hip, at('kn')!, r(0.06), r(0.042), r(0.009)),
      if (at('kn') != null && at('an') != null) limb(at('kn')!, at('an')!, r(0.04), r(0.025), r(0.011)),
      if (at('an') != null && toe('an') != null) limb(at('an')!, toe('an')!, r(0.024), r(0.015)),
    ];
    final el = at('el'), wr = at('wr');
    final armParts = <Path>[
      if (sh != null && el != null) limb(sh, el, r(0.036), r(0.027), r(0.007)),
      if (el != null && wr != null) limb(el, wr, r(0.027), r(0.019), r(0.005)),
      if (el != null && wr != null && (wr - el).distance > 0)
        limb(wr, wr + (wr - el) / (wr - el).distance * r(0.035), r(0.02), r(0.016)),
    ];

    drawGlassBody(canvas, size, farParts, far: true);
    drawGlassBody(canvas, size, bodyParts);
    drawGlassBody(canvas, size, armParts);

    // Far side skeleton, faint and shifted like the far limbs.
    canvas.save();
    canvas.translate(farShift.dx, farShift.dy);
    final farBone = _cap(DemoPalette.bone.withValues(alpha: 0.4), side * 0.007);
    for (final (x, y) in [('hip', 'kn2'), ('kn2', 'an2'), ('sh', 'el2'), ('el2', 'wr2')]) {
      if (at(x) != null && at(y) != null) {
        canvas.drawLine(at(x)! - (x == 'hip' || x == 'sh' ? farShift : Offset.zero), at(y)!, farBone);
      }
    }
    for (final j in ['el2', 'wr2', 'kn2', 'an2']) {
      if (at(j) != null) {
        canvas.drawCircle(at(j)!, side * 0.009, Paint()..color = DemoPalette.joint.withValues(alpha: 0.5));
      }
    }
    canvas.restore();
    drawSkeleton(
      canvas,
      const [('head', 'sh'), ('sh', 'hip'), ('hip', 'kn'), ('kn', 'an'), ('sh', 'el'), ('el', 'wr')],
      const ['sh', 'el', 'wr', 'hip', 'kn', 'an'],
    );
    drawKit(canvas);
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.pose != pose || old.colors.bodyFill != colors.bodyFill;
}

/// Front view: both sides of the body drawn the same.
class _FrontPainter extends _DemoPainterBase {
  _FrontPainter(super.pose, {super.prop, super.equipment, required super.band, required super.colors});

  @override
  List<Offset> hands() => [?at('wrR'), ?at('wrL')];
  @override
  List<Offset> feet() => [?at('anR'), ?at('anL')];
  @override
  List<Offset> knees() => [?at('knR'), ?at('knL')];

  @override
  void paint(Canvas canvas, Size size) {
    setUp(size);
    drawFloorAndProps(canvas, size, front: true);
    double r(double v) => v * side;
    Path? part(String a, String b, double r1, double r2, [double bulge = 0]) =>
        at(a) != null && at(b) != null ? limb(at(a)!, at(b)!, r(r1), r(r2), r(bulge)) : null;

    final head = at('head');
    final shR = at('shR'), shL = at('shL'), hipR = at('hipR'), hipL = at('hipL');
    final neckBase = shR != null && shL != null ? Offset.lerp(shR, shL, 0.5) : null;
    Path? torso;
    if (shR != null && shL != null && hipR != null && hipL != null) {
      final cx = (shR.dx + shL.dx + hipR.dx + hipL.dx) / 4;
      Offset out(Offset o, double by) => o.translate((o.dx >= cx ? 1 : -1) * by * side, 0);
      final waistR = Offset.lerp(shR, hipR, 0.62)!, waistL = Offset.lerp(shL, hipL, 0.62)!;
      torso = smoothClosed([
        out(shR, 0.03).translate(0, -0.01 * side),
        out(Offset.lerp(shR, hipR, 0.25)!, 0.02),
        out(waistR, 0.002),
        out(hipR, 0.03),
        out(hipR, 0.012).translate(0, 0.035 * side),
        Offset.lerp(hipR, hipL, 0.5)!.translate(0, 0.045 * side),
        out(hipL, 0.012).translate(0, 0.035 * side),
        out(hipL, 0.03),
        out(waistL, 0.002),
        out(Offset.lerp(shL, hipL, 0.25)!, 0.02),
        out(shL, 0.03).translate(0, -0.01 * side),
        neckBase!.translate(0, -0.012 * side),
      ]);
    }
    Path? foot(String k, double dir) {
      final a = at(k);
      return a == null ? null : limb(a, a.translate(dir * side * 0.035, side * 0.008), r(0.022), r(0.016));
    }

    final bodyParts = <Path>[
      ?torso,
      if (head != null && neckBase != null) limb(neckBase, Offset.lerp(neckBase, head, 0.55)!, r(0.026), r(0.022)),
      if (head != null) Path()..addOval(Rect.fromCenter(center: head, width: r(0.1), height: r(0.116))),
      ?part('hipR', 'knR', 0.055, 0.04, 0.008),
      ?part('knR', 'anR', 0.038, 0.024, 0.01),
      ?part('hipL', 'knL', 0.055, 0.04, 0.008),
      ?part('knL', 'anL', 0.038, 0.024, 0.01),
      ?foot('anR', -1),
      ?foot('anL', 1),
    ];
    final armParts = <Path>[
      ?part('shR', 'elR', 0.034, 0.026, 0.006),
      ?part('elR', 'wrR', 0.026, 0.018, 0.004),
      ?part('shL', 'elL', 0.034, 0.026, 0.006),
      ?part('elL', 'wrL', 0.026, 0.018, 0.004),
      for (final w in ['wrR', 'wrL'])
        if (at(w) != null) Path()..addOval(Rect.fromCircle(center: at(w)!, radius: r(0.02))),
    ];
    drawGlassBody(canvas, size, bodyParts);
    drawGlassBody(canvas, size, armParts);
    if (head != null && neckBase != null && hipR != null && hipL != null) {
      final hipMid = Offset.lerp(hipR, hipL, 0.5)!;
      final bone = _cap(DemoPalette.bone.withValues(alpha: 0.92), side * 0.009);
      canvas.drawLine(head, neckBase, bone);
      canvas.drawLine(neckBase, hipMid, bone);
    }
    drawSkeleton(
      canvas,
      const [
        ('shR', 'shL'), ('hipR', 'hipL'), ('shR', 'elR'), ('elR', 'wrR'), ('shL', 'elL'), ('elL', 'wrL'), //
        ('hipR', 'knR'), ('knR', 'anR'), ('hipL', 'knL'), ('knL', 'anL'),
      ],
      const ['shR', 'shL', 'elR', 'elL', 'wrR', 'wrL', 'hipR', 'hipL', 'knR', 'knL', 'anR', 'anL'],
    );
    drawKit(canvas);
  }

  @override
  bool shouldRepaint(_FrontPainter old) => old.pose != pose || old.colors.bodyFill != colors.bodyFill;
}
