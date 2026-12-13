import 'models.dart';

// Standard rehab questionnaires that are free to use.
//
// Back: Roland-Morris Disability Questionnaire (RMDQ, Roland and Morris 1983). The original and its translations are
// in the public domain; no permission or fee is needed (Shirley Ryan AbilityLab Rehabilitation Measures Database;
// Australian Commission on Safety and Quality in Health Care, 2024). Wording checked against the PhenX Toolkit copy.
//
// Knee and hip: KOOS, HOOS and their short forms need permission from Mapi Research Trust (fees for non-academic
// use), and the Oxford knee and hip scores need a licence, so they are not included. Instead the app uses the
// Single Assessment Numeric Evaluation ("rate it as a percentage of normal"), the Patient-Specific Functional Scale
// it already has, and the OARSI-recommended physical tests (30-second chair stand, 40 m fast walk, stair climb).

const rmdqName = 'Back questionnaire (Roland-Morris)';

const rmdqIntro =
    'When your back hurts, you may find it hard to do some of the things you normally do. Tick each sentence that '
    'describes you today. Leave it blank if it doesn\'t. Only tick it if you are sure it describes you today.';

const rmdqItems = [
  'I stay at home most of the time because of my back.',
  'I change position frequently to try and get my back comfortable.',
  'I walk more slowly than usual because of my back.',
  'Because of my back, I am not doing any of the jobs that I usually do around the house.',
  'Because of my back, I use a handrail to get upstairs.',
  'Because of my back, I lie down to rest more often.',
  'Because of my back, I have to hold on to something to get out of an easy chair.',
  'Because of my back, I try to get other people to do things for me.',
  'I get dressed more slowly than usual because of my back.',
  'I only stand for short periods of time because of my back.',
  'Because of my back, I try not to bend or kneel down.',
  'I find it difficult to get out of a chair because of my back.',
  'My back is painful almost all the time.',
  'I find it difficult to turn over in bed because of my back.',
  'My appetite is not very good because of my back pain.',
  'I have trouble putting on my socks (or stockings) because of the pain in my back.',
  'I only walk short distances because of my back.',
  'I sleep less well because of my back.',
  'Because of my back pain, I get dressed with help from someone else.',
  'I sit down for most of the day because of my back.',
  'I avoid heavy jobs around the house because of my back.',
  'Because of my back pain, I am more irritable and bad tempered with people than usual.',
  'Because of my back, I go upstairs more slowly than usual.',
  'I stay in bed most of the time because of my back.',
];

/// Lower is better (0 = no problems from the back, 24 = the most).
int rmdqScore(Iterable<bool> ticked) => ticked.where((t) => t).length;

/// A change people notice: 30% of the first score or at least 3 points (Jordan et al. 2006; reviews give 2 to 5).
bool rmdqMeaningful(double before, double now) {
  final drop = before - now;
  return drop >= 3 || (before > 0 && drop / before >= 0.3 && drop >= 1);
}

String rmdqChange(double before, double now) {
  if (now == before) return 'Same as last time.';
  if (now > before) {
    return now - before >= 3
        ? 'Up ${(now - before).round()} points since last time: your back is getting in the way more. If it keeps '
              'rising, talk to your physio or doctor.'
        : 'Up a little since last time.';
  }
  return rmdqMeaningful(before, now)
      ? 'Down ${(before - now).round()} points: that\'s a change people usually notice. Well done.'
      : 'Down a little since last time.';
}

/// Single Assessment Numeric Evaluation: "How would you rate your [joint] today, as a percentage of normal?"
String saneName(BodyArea area, Side side) => '${_joint(area)} rating${side == Side.both ? '' : ' (${side.name})'}';

String saneQuestion(BodyArea area) =>
    'How would you rate your ${_joint(area).toLowerCase()} today, as a percentage of normal? '
    '(0% = can\'t use it at all, 100% = completely normal)';

String _joint(BodyArea a) => switch (a) {
  BodyArea.knee => 'Knee',
  BodyArea.hip => 'Hip',
  BodyArea.lowerBack => 'Back',
  BodyArea.shoulder => 'Shoulder',
  BodyArea.neck => 'Neck',
  BodyArea.ankle => 'Ankle',
  BodyArea.wrist => 'Wrist',
};

// ---------------------------------------------------------------------------------------------------------------
// Left and right.

enum Side { both, left, right }

/// Measurements that are worth doing on each side.
const sidedMeasurements = {'Knee bend', 'Knee straightening', 'Shoulder lift', 'Single-leg stand', 'Grip strength'};

String withSide(String name, Side side) => side == Side.both ? name : '$name (${side.name})';

/// Splits "Knee bend (left)" into ("Knee bend", Side.left).
(String, Side) splitSide(String name) {
  for (final s in [Side.left, Side.right]) {
    final tag = ' (${s.name})';
    if (name.endsWith(tag)) return (name.substring(0, name.length - tag.length), s);
  }
  return (name, Side.both);
}

/// "Left 95, right 120: left is 21% lower" from the latest left and right values, or null without both.
/// [higherIsBetter] is false for timed tests where lower is better.
String? sideGap(String base, double left, double right, String unit, {bool higherIsBetter = true}) {
  final hi = left > right ? left : right;
  if (hi <= 0) return null;
  final gap = ((left - right).abs() / hi * 100).round();
  String n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  final text = 'Left ${n(left)}, right ${n(right)} $unit';
  if (gap < 10) return '$text: about the same.';
  final weaker = (left < right) == higherIsBetter ? 'left' : 'right';
  return '$text: the $weaker side is $gap% behind. Your physio may want to know.';
}

/// Exercises worked one side at a time, where logging each side separately helps rehab.
bool oneSideAtATime(Exercise e) {
  final n = e.name.toLowerCase();
  const words = [
    'single-leg',
    'single leg',
    'one-leg',
    'one leg',
    'one-arm',
    'one arm',
    'single-arm',
    'single arm',
    'side-lying',
    'clamshell',
    'split squat',
    'step-up',
    'step up',
    'lunge',
    'side plank',
    'calf raise on one',
    'heel slide',
    'straight leg raise',
    'leg raise',
    'knee extension',
    'hamstring curl',
    'wrist',
    'ankle',
  ];
  return words.any(n.contains) || (e.category == ExerciseCategory.physio && e.areas.isNotEmpty && e.reps != null);
}
