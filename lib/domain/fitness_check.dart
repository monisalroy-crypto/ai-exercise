import 'models.dart';

/// A repeatable fitness check based on the six tests of the Senior Fitness Test (Rikli and Jones), which
/// is widely used for people aged 60 to 94. The app shows each person's own trend only: it does not compare
/// results with the published norm tables.
class FitnessTest {
  const FitnessTest({
    required this.id,
    required this.name,
    required this.measures,
    required this.unit,
    required this.steps,
    this.seconds,
    this.stopwatch = false,
    this.higherIsBetter = true,
    this.canBeNegative = false,
    this.safety,
    this.pocketMoveId,
  });

  final String id;
  final String name;
  final String measures;
  final String unit;
  final List<String> steps;

  /// A timed test: count during this many seconds.
  final int? seconds;

  /// Timed with a stopwatch (start and stop).
  final bool stopwatch;
  final bool higherIsBetter;

  /// Reach tests: a gap is negative, an overlap positive.
  final bool canBeNegative;
  final String? safety;

  /// Can be counted with the phone in a pocket.
  final String? pocketMoveId;

  /// Saved under this measurement name, so results go in the physio list and the doctor PDF.
  String get measurement => 'Fitness check: $name';
}

const fitnessTests = <FitnessTest>[
  FitnessTest(
    id: 'chair_stand',
    name: 'chair stand (30 s)',
    measures: 'Leg strength',
    unit: 'times',
    seconds: 30,
    pocketMoveId: 'sit_to_stand',
    steps: [
      'Use a sturdy chair without arms, pushed against a wall, seat about 43 cm (17 inches) high.',
      'Sit in the middle of the seat, feet flat, arms crossed on your chest.',
      'On "go", stand up fully and sit down again as many times as you can in 30 seconds.',
      'Count each full stand. If you are more than halfway up at the end, it counts.',
    ],
  ),
  FitnessTest(
    id: 'arm_curl',
    name: 'arm curl (30 s)',
    measures: 'Arm strength',
    unit: 'times',
    seconds: 30,
    steps: [
      'Sit on a chair, back straight. Hold a weight in your stronger hand, arm hanging down.',
      'The test uses 5 lb (about 2.3 kg) for women and 8 lb (about 3.6 kg) for men. Use the same weight every time.',
      'On "go", curl the weight up with your palm turning up, then lower it all the way.',
      'Count full curls in 30 seconds.',
    ],
  ),
  FitnessTest(
    id: 'step_2min',
    name: '2-minute step in place',
    measures: 'Stamina (heart and lungs)',
    unit: 'steps',
    seconds: 120,
    pocketMoveId: 'march',
    safety: 'Stand next to a wall or counter you can hold. Stop if you feel dizzy, sick or very out of breath.',
    steps: [
      'Mark a height on the wall halfway between your kneecap and your hip bone.',
      'On "go", march on the spot for 2 minutes, lifting each knee to the mark.',
      'Count how many times the right knee reaches the mark. Slow down or rest if you need to; the clock keeps going.',
    ],
  ),
  FitnessTest(
    id: 'sit_reach',
    name: 'chair sit and reach',
    measures: 'Leg and lower back flexibility',
    unit: 'cm',
    canBeNegative: true,
    safety: 'Move slowly and stop if it hurts. Skip this one with a recent back operation or sciatica.',
    steps: [
      'Sit on the front edge of a chair pushed against a wall. Bend one leg with the foot flat.',
      'Straighten the other leg in front, heel on the floor, toes up.',
      'With one hand on top of the other, slowly reach toward your toes and hold for 2 seconds.',
      'Measure from your fingertips to the tip of your shoe. Short of the toes is minus, past them is plus.',
      'Take the better of two tries.',
    ],
  ),
  FitnessTest(
    id: 'back_scratch',
    name: 'back scratch',
    measures: 'Shoulder flexibility',
    unit: 'cm',
    canBeNegative: true,
    safety: 'Stop if your shoulder hurts. Skip this one with a shoulder injury.',
    steps: [
      'Standing, reach one hand over the same shoulder and down your back.',
      'Reach the other hand behind your back, palm out, up toward the first hand.',
      'Ask someone to measure the gap between your middle fingers. A gap is minus, an overlap is plus.',
      'Take the better of two tries.',
    ],
  ),
  FitnessTest(
    id: 'up_and_go',
    name: '8-foot up and go',
    measures: 'Getting up and moving quickly (agility and balance)',
    unit: 'seconds',
    stopwatch: true,
    higherIsBetter: false,
    safety: 'Have someone stand nearby if you have fallen in the past year or feel unsteady. Walk, don\'t run.',
    steps: [
      'Put a chair against a wall and a marker (a cup or a shoe) 8 feet (2.44 m) in front of it.',
      'Sit with your hands on your thighs and feet flat.',
      'On "go", get up, walk as quickly as you safely can around the marker, and sit back down.',
      'Stop the clock when you are seated. Take the better of two tries.',
    ],
  ),
];

/// Weeks between checks.
const fitnessCheckEveryWeeks = 12;

/// Words for a new result against the last one.
String fitnessChange(FitnessTest t, double now, double? before) {
  if (before == null) return 'First result. Repeat the check in about 3 months to see your trend.';
  final diff = now - before;
  final small = switch (t.unit) {
    'seconds' => 0.3,
    'cm' => 2.0,
    _ => 1.0,
  };
  if (diff.abs() < small) return 'About the same as last time.';
  final better = t.higherIsBetter ? diff > 0 : diff < 0;
  return better
      ? 'Better than last time.'
      : 'Lower than last time. Tired, unwell or a different chair? Try again on a good day.';
}

/// When the next check is due, from the last one done.
DateTime? nextFitnessCheck(List<Measurement> all) {
  final names = {for (final t in fitnessTests) t.measurement};
  DateTime? last;
  for (final m in all) {
    if (names.contains(m.name) && (last == null || m.date.isAfter(last))) last = m.date;
  }
  return last?.add(const Duration(days: 7 * fitnessCheckEveryWeeks));
}

/// The latest result for a test and the one before it.
(Measurement?, Measurement?) latestTwo(List<Measurement> all, FitnessTest t) {
  final mine = all.where((m) => m.name == t.measurement).toList()..sort((a, b) => a.date.compareTo(b.date));
  return (mine.lastOrNull, mine.length > 1 ? mine[mine.length - 2] : null);
}
