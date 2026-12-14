import 'gym.dart';
import 'models.dart';

/// Weeks in one training block. Exercises change between blocks, and each new block starts with a quick check.
/// Changing exercises every few weeks keeps training interesting without losing strength gains, as long as the
/// new move works the same muscles (Kassiano and others, 2022, PMID 35438660; Baz-Valle and others, 2019,
/// PMID 31881066).
const blockWeeks = 4;

/// Training block number, from 0, counted from the first logged workout.
int trainingBlock(List<WorkoutLog> logs, DateTime now) => (trainingWeek(logs, now) - 1) ~/ blockWeeks;

/// True when the plan should use the other exercise of each pair: every second block.
bool rotateExercises(List<WorkoutLog> logs, DateTime now) => trainingBlock(logs, now).isOdd;

/// True in the first week of a new block (never the very first one): a good week for a short re-check.
bool blockCheckDue(List<WorkoutLog> logs, DateTime now) =>
    logs.isNotEmpty && trainingBlock(logs, now) > 0 && (trainingWeek(logs, now) - 1) % blockWeeks == 0;

/// Pairs of moves that work the same muscles at the same difficulty with the same kind of equipment.
/// A pair is only used when the other move is also safe and possible for the person.
const rotationPartners = {
  'squat': 'sumo_squat',
  'goblet_squat': 'db_sumo_squat',
  'lunge': 'reverse_lunge',
  'db_floor_press': 'db_squeeze_press',
  'db_lateral_raise': 'db_front_raise',
  'db_curl': 'db_hammer_curl',
  'plank': 'bear_plank',
  'glute_bridge': 'band_glute_bridge',
  'calf_raise': 'db_calf_raise',
  'dead_bug': 'band_dead_bug',
  'band_pull_apart': 'band_face_pull',
};

const rotationNote = 'New block: some exercises changed to new ones that work the same muscles.';
