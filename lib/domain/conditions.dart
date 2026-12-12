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
  });

  final String id;
  final String label;
  final Set<Trait> avoid;
  final bool gentleOnly;
  final Set<BodyArea> suggestPhysio;
  final String? note;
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
  ),
  Condition(
    id: 'heart',
    label: 'Heart condition',
    avoid: {Trait.highIntensity, Trait.highImpact, Trait.breathHoldRisk},
    gentleOnly: true,
    note:
        'Get your doctor\'s OK before starting and stop if you feel chest pain or dizziness. On a beta blocker, go by '
        'how hard it feels (you can talk but not sing), not heart-rate zones.',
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
  ),
  Condition(
    id: 'osteoporosis',
    label: 'Osteoporosis or low bone density',
    avoid: {Trait.highImpact, Trait.spinalFlexion},
    note: 'Try the Bone builder program: impact and strength moves help keep bones strong.',
  ),
  Condition(
    id: 'spine_fracture',
    label: 'Spinal (vertebral) fracture',
    avoid: {Trait.highImpact, Trait.boneImpact, Trait.spinalFlexion},
    note: 'Brisk walking instead of impact moves, and no bending forward under load.',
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
  ),
  Condition(
    id: 'pregnancy',
    label: 'Pregnancy',
    avoid: {Trait.highImpact, Trait.lyingOnFront, Trait.lyingOnBack, Trait.breathHoldRisk},
    gentleOnly: true,
    note: 'Check with your midwife or doctor about exercise in pregnancy.',
  ),
  Condition(id: 'overweight_joints', label: 'Joint strain from extra weight', avoid: {Trait.highImpact}),
];

Condition? conditionById(String id) {
  for (final c in conditions) {
    if (c.id == id) return c;
  }
  return null;
}
