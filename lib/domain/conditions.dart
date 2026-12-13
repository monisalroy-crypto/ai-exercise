import 'models.dart';

/// A health condition or injury the person can pick. Each one lists movement
/// traits to avoid and whether the plan should stay gentle.
class Condition {
  const Condition({
    required this.id,
    required this.label,
    this.avoid = const {},
    this.gentleOnly = false,
    this.suggestPhysio = const {},
    this.note,
    this.strict = false,
  });

  final String id;
  final String label;
  final Set<Trait> avoid;
  final bool gentleOnly;
  final Set<BodyArea> suggestPhysio;
  final String? note;

  /// Its movement limits also apply to plans from a coach or physio. Pain in one area is left to the
  /// professional, who may prescribe moves for it on purpose; heart, blood pressure, bone, pregnancy, breathing
  /// and balance limits are not.
  final bool strict;
}

const conditions = <Condition>[
  Condition(
    id: 'knee_pain',
    label: 'Knee pain or injury',
    avoid: {Trait.highImpact, Trait.deepKneeBend},
    suggestPhysio: {BodyArea.knee},
  ),
  Condition(
    id: 'low_back_pain',
    label: 'Lower back pain',
    avoid: {Trait.spinalFlexion, Trait.highImpact},
    suggestPhysio: {BodyArea.lowerBack},
  ),
  Condition(
    id: 'shoulder_pain',
    label: 'Shoulder pain or injury',
    avoid: {Trait.overhead},
    suggestPhysio: {BodyArea.shoulder},
  ),
  Condition(id: 'neck_pain', label: 'Neck pain', avoid: {Trait.overhead}, suggestPhysio: {BodyArea.neck}),
  Condition(
    id: 'hip_pain',
    label: 'Hip pain or replacement',
    avoid: {Trait.highImpact, Trait.deepKneeBend},
    suggestPhysio: {BodyArea.hip},
    note: 'After a hip replacement, follow your surgeon\'s movement limits.',
  ),
  Condition(
    id: 'ankle_injury',
    label: 'Ankle sprain or weakness',
    avoid: {Trait.highImpact},
    suggestPhysio: {BodyArea.ankle},
  ),
  Condition(id: 'wrist_pain', label: 'Wrist pain', avoid: {Trait.wristLoad}, suggestPhysio: {BodyArea.wrist}),
  Condition(
    id: 'high_bp',
    label: 'High blood pressure',
    avoid: {Trait.highIntensity, Trait.breathHoldRisk},
    note:
        'Breathe steadily; never hold your breath while straining. On a beta blocker, your heart rate stays lower: '
        'go by how hard it feels (you can talk but not sing), not heart-rate zones.',
    strict: true,
  ),
  Condition(
    id: 'heart',
    label: 'Heart condition',
    avoid: {Trait.highIntensity, Trait.highImpact, Trait.breathHoldRisk},
    gentleOnly: true,
    note:
        'Get your doctor\'s OK before starting and stop if you feel chest pain or dizziness. On a beta blocker, go by '
        'how hard it feels (you can talk but not sing), not heart-rate zones.',
    strict: true,
  ),
  Condition(
    id: 'diabetes',
    label: 'Diabetes',
    note: 'Keep a snack nearby and check blood sugar as your care team advises.',
  ),
  Condition(
    id: 'asthma',
    label: 'Asthma',
    avoid: {Trait.highIntensity},
    note: 'Keep your inhaler with you and warm up gradually.',
    strict: true,
  ),
  Condition(
    id: 'osteoporosis',
    label: 'Osteoporosis or low bone density',
    avoid: {Trait.highImpact, Trait.spinalFlexion},
    note: 'Try the Bone builder program: impact and strength moves help keep bones strong.',
    strict: true,
  ),
  Condition(
    id: 'spine_fracture',
    label: 'Spinal (vertebral) fracture',
    avoid: {Trait.highImpact, Trait.boneImpact, Trait.spinalFlexion},
    note: 'Brisk walking instead of impact moves, and no bending forward under load.',
    strict: true,
  ),
  Condition(
    id: 'arthritis',
    label: 'Arthritis',
    avoid: {Trait.highImpact},
    note: 'Gentle movement helps; ease off on flare-up days.',
  ),
  Condition(
    id: 'balance',
    label: 'Balance problems or falls',
    avoid: {Trait.highImpact},
    note: 'Do balance moves next to a wall or sturdy chair.',
    strict: true,
  ),
  Condition(
    id: 'pregnancy',
    label: 'Pregnancy',
    avoid: {Trait.highImpact, Trait.lyingOnFront, Trait.lyingOnBack, Trait.breathHoldRisk},
    gentleOnly: true,
    note: 'Check with your midwife or doctor about exercise in pregnancy.',
    strict: true,
  ),
  Condition(id: 'overweight_joints', label: 'Joint strain from extra weight', avoid: {Trait.highImpact}),
  Condition(
    id: 'recent_surgery',
    label: 'Operation or broken bone in the last 6 months',
    avoid: {Trait.highImpact, Trait.highIntensity, Trait.breathHoldRisk},
    gentleOnly: true,
    strict: true,
    note:
        'After an operation or a broken bone, follow the limits your surgeon or physio gave you; they come first. '
        'Stop and get help for a wound that is red, hot, swollen or leaking, a fever, or a painful swollen calf.',
  ),
  Condition(
    id: 'postpartum',
    label: 'Had a baby in the last 6 months',
    avoid: {Trait.highImpact, Trait.spinalFlexion},
    strict: true,
    note:
        'Wait for your postnatal check before exercising, and start with pelvic floor and deep tummy exercises. '
        'Check for a tummy gap: lie on your back, knees bent, lift your head and feel above and below your belly '
        'button. A gap wider than 2 fingers, or a dome along the middle, means no crunches, twists or full planks '
        'for now: ask a women\'s health physio.',
  ),
  Condition(
    id: 'blood_thinner',
    label: 'Take a blood thinner (for example warfarin or apixaban)',
    avoid: {Trait.highImpact},
    strict: true,
    note:
        'Blood thinners make bleeding after a knock more likely. Do balance moves next to a wall or sturdy chair. '
        'After any fall or knock to the head, get checked the same day, even if you feel fine.',
  ),
  Condition(
    id: 'low_sugar_medicine',
    label: 'Use insulin or tablets that can cause low blood sugar',
    strict: true,
    note:
        'Check your blood sugar before and after exercise and keep fast sugar with you. Lows can come many '
        'hours later, even overnight after an evening workout: check before bed. Ask your diabetes team how to '
        'adjust your dose or food for exercise. Never use the app\'s food estimates to work out an insulin dose.',
  ),
  Condition(
    id: 'wheelchair_user',
    label: 'Use a wheelchair',
    note:
        'Every exercise is done sitting. Strengthen the back of your shoulders and stretch your chest to protect '
        'your shoulders from pushing. Shift your weight every 15 minutes. Try the Wheelchair fitness program.',
  ),
  Condition(
    id: 'lung_condition',
    label: 'Lung condition (for example COPD)',
    avoid: {Trait.highIntensity, Trait.breathHoldRisk},
    strict: true,
    note:
        'Getting out of breath when you exercise is normal and safe; rest before you get very short of breath and '
        'use pursed-lip breathing. Keep your inhaler with you. Ask your doctor about pulmonary rehabilitation '
        '(free on the NHS in the UK). Try the Easier breathing program.',
  ),
];

Condition? conditionById(String id) {
  for (final c in conditions) {
    if (c.id == id) return c;
  }
  return null;
}
