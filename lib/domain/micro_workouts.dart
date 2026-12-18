import 'exercise_library.dart';
import 'models.dart';

/// A 60 to 120 second routine that starts with one tap, from Today, the home-screen widget, the Quick Settings tile,
/// a scroll-break nudge or a "swap moment" reminder. Each move is timed (no rep counting), so nothing needs tapping
/// once it has started.
class MicroWorkout {
  const MicroWorkout({
    required this.id,
    required this.title,
    required this.blurb,
    required this.chains,
    required this.secondsEach,
    this.noGetUp = false,
  });

  final String id;
  final String title;
  final String blurb;

  /// Each chain is exercise ids in order of preference; the routine uses the first one that suits the person
  /// (age, conditions, equipment, seated-only). Chains end with a chair option where one exists.
  final List<List<String>> chains;

  /// How long each move lasts.
  final int secondsEach;

  /// Done sitting or lying, so it fits on the sofa or in bed.
  final bool noGetUp;
}

const microWorkouts = <MicroWorkout>[
  MicroWorkout(
    id: 'one_min',
    title: '1-minute wake-up',
    blurb: 'Three easy moves to get the blood going.',
    secondsEach: 20,
    chains: [
      ['march', 'seated_march'],
      ['sit_to_stand', 'squat', 'seated_knee_extension'],
      ['arm_circles', 'seated_arm_circles'],
    ],
  ),
  MicroWorkout(
    id: 'two_min',
    title: '2-minute body boost',
    blurb: 'Six moves, 20 seconds each: legs, arms, back and heart.',
    secondsEach: 20,
    chains: [
      ['march', 'seated_march'],
      ['sit_to_stand', 'squat', 'seated_knee_extension'],
      ['wall_pushup', 'seated_chest_opener'],
      ['calf_raise', 'ankle_pumps'],
      ['trunk_turns', 'seated_twist'],
      ['arm_circles', 'seated_arm_circles'],
    ],
  ),
  MicroWorkout(
    id: 'seated',
    title: '2-minute sofa moves',
    blurb: 'All done sitting down. No need to get up.',
    secondsEach: 20,
    noGetUp: true,
    chains: [
      ['seated_march'],
      ['seated_arm_circles'],
      ['seated_twist'],
      ['seated_knee_extension', 'ankle_pumps'],
      ['seated_chest_opener'],
      ['seated_side_stretch', 'shoulder_shrug'],
    ],
  ),
  MicroWorkout(
    id: 'neck',
    title: '1-minute phone-neck fix',
    blurb: 'Undo the head-down phone posture. Sitting is fine.',
    secondsEach: 15,
    noGetUp: true,
    chains: [
      ['chin_tuck'],
      ['seated_neck_side_stretch'],
      ['shoulder_shrug'],
      ['seated_chest_opener'],
    ],
  ),
  MicroWorkout(
    id: 'bed',
    title: '90-second in-bed stretch',
    blurb: 'Lying down, slow and gentle. Good before sleep.',
    secondsEach: 20,
    noGetUp: true,
    chains: [
      ['knee_rolls', 'seated_twist'],
      ['knee_to_chest', 'seated_cat_cow'],
      ['ankle_pumps', 'ankle_circles'],
      ['supine_hamstring_stretch', 'seated_knee_extension'],
    ],
  ),
];

MicroWorkout? microWorkoutById(String id) => microWorkouts.where((m) => m.id == id).firstOrNull;

/// One timed move in a micro workout.
typedef MicroMove = ({Exercise exercise, int seconds});

/// The routine's moves for this person, skipping anything that doesn't suit them. [suits] is usually
/// `suitsPerson(profile)`. Children under 13 get the same moves; they are all gentle and timed.
List<MicroMove> microMovesFor(MicroWorkout w, bool Function(Exercise) suits) {
  final out = <MicroMove>[];
  for (final chain in w.chains) {
    for (final id in chain) {
      final e = exercisesById[id];
      if (e != null && suits(e) && !out.any((m) => m.exercise.id == id)) {
        out.add((exercise: e, seconds: w.secondsEach));
        break;
      }
    }
  }
  return out;
}

/// Whether enough of the routine suits the person to be worth offering (at least 3 moves).
bool microFits(MicroWorkout w, bool Function(Exercise) suits) => microMovesFor(w, suits).length >= 3;

/// Total length in seconds for this person, for the label on the button.
int microSeconds(MicroWorkout w, bool Function(Exercise) suits) =>
    microMovesFor(w, suits).fold(0, (a, m) => a + m.seconds);

/// "1 min", "90 sec", "2 min".
String microLengthLabel(int seconds) => seconds % 60 == 0 ? '${seconds ~/ 60} min' : '$seconds sec';
