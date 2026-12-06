import '../../domain/conditions.dart';
import '../../domain/models.dart';
import '../onboarding/labels.dart';

/// Plain-language reasons this exercise suits this person. Only states facts
/// the app actually used when choosing it (goal, areas, equipment, conditions).
List<String> whyThis(Profile p, Exercise e) {
  final reasons = <String>[];
  final areas = e.areas.intersection(p.physioAreas);
  if (areas.isNotEmpty) {
    reasons.add('Physio for your ${areas.map((a) => areaLabel(a).toLowerCase()).join(' and ')}.');
  }
  final goalReason = switch ((p.goal, e.category)) {
    (Goal.buildStrength, ExerciseCategory.strength) => 'Builds strength, your main goal.',
    (Goal.loseWeight, ExerciseCategory.cardio) => 'Raises your heart rate, which helps with weight loss.',
    (Goal.loseWeight, ExerciseCategory.strength) => 'Muscle helps you keep weight off.',
    (Goal.mobilityAndPain, ExerciseCategory.mobility || ExerciseCategory.physio) =>
      'Helps you move more easily, your main goal.',
    (Goal.stayActiveSenior, ExerciseCategory.balance) => 'Balance training helps prevent falls.',
    (Goal.stayActiveSenior, ExerciseCategory.strength) => 'Leg and arm strength keeps everyday tasks easy.',
    (_, ExerciseCategory.strength) => 'Health guidelines recommend strength work on 2 or more days a week.',
    (_, ExerciseCategory.cardio) => 'Counts toward your weekly active minutes.',
    (_, ExerciseCategory.balance) => 'Keeps you steady on your feet.',
    (_, ExerciseCategory.mobility) => 'Keeps joints moving and helps recovery.',
    (_, ExerciseCategory.physio) => 'Gentle physio movement.',
  };
  reasons.add(goalReason);
  if (e.equipment != Equipment.none && e.equipment != Equipment.chair) {
    reasons.add('Uses equipment you have: ${equipmentLabel(e.equipment).toLowerCase()}.');
  }
  final conds = p.conditionIds.map(conditionById).whereType<Condition>().where((c) => c.avoid.isNotEmpty);
  if (conds.isNotEmpty) {
    reasons.add(
      'Checked against ${conds.map((c) => c.label.toLowerCase()).join(', ')}: '
      'it avoids the movements to skip.',
    );
  }
  if (p.seatedOnly && e.seated) reasons.add('Done sitting down, as you asked.');
  if (p.safeMode || e.level == 1 && p.age >= 65) reasons.add('Gentle level.');
  return reasons;
}
