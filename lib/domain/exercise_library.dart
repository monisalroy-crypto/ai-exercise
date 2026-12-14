import 'models.dart';
import 'exercises/core_moves.dart';
import 'exercises/warm_up_chair_physio_moves.dart';
import 'exercises/home_strength_stretch_moves.dart';
import 'exercises/equipment_moves.dart';
import 'exercises/special_moves.dart';

/// Built-in exercise library. Instructions are general guidance, not a
/// substitute for a physiotherapist's programme. The moves live in lib/domain/exercises/, in the same order.
const exerciseLibrary = <Exercise>[
  ...coreMoves,
  ...warmUpChairPhysioMoves,
  ...homeStrengthStretchMoves,
  ...equipmentMoves,
  ...specialMoves,
];
final Map<String, Exercise> exercisesById = {for (final e in exerciseLibrary) e.id: e};
