import 'models.dart';

class NutritionTargets {
  const NutritionTargets({
    this.calories,
    required this.proteinG,
    this.carbsG,
    this.fatG,
    this.fibreG,
    required this.note,
  });

  /// Null for children and teens: we don't set calorie targets for them.
  final int? calories;
  final int proteinG;

  /// From the US Dietary Guidelines ranges: carbs 45-65% of calories (we use
  /// 50%), fat 20-35% (we use 30%), fibre 14 g per 1,000 kcal. Null when
  /// there is no calorie target.
  final int? carbsG;
  final int? fatG;
  final int? fibreG;
  final String note;
}

/// Resting energy from the Mifflin-St Jeor equation.
double restingCalories(Profile p) {
  final base = 10 * p.weightKg + 6.25 * p.heightCm - 5 * p.age;
  return switch (p.sex) {
    Sex.male => base + 5,
    Sex.female => base - 161,
    Sex.other => base - 78,
  };
}

/// Standard activity factors by planned exercise days: 1.375 for light
/// (1-2 days), 1.55 for moderate (3-5 days), 1.725 for very active (6+ days).
/// A rough estimate; real needs vary by job and daily movement.
double activityFactor(int daysPerWeek) => daysPerWeek <= 2
    ? 1.375
    : daysPerWeek <= 5
    ? 1.55
    : 1.725;

NutritionTargets targetsFor(Profile p) {
  if (p.age < 18) {
    return NutritionTargets(
      proteinG: (p.weightKg * 0.95).round(),
      note: 'For under-18s we only track meals. Ask a doctor or dietitian about calorie needs.',
    );
  }
  final activity = activityFactor(p.daysPerWeek);
  var calories = restingCalories(p) * activity;
  var proteinPerKg = 1.2;
  final noDeficit = p.pauseDeficit || p.conditionIds.contains('pregnancy');
  switch (p.goal) {
    case Goal.loseWeight when noDeficit:
      proteinPerKg = 1.2;
    case Goal.loseWeight:
      calories -= 400;
      proteinPerKg = 1.6;
    case Goal.buildStrength:
      calories += 250;
      proteinPerKg = 1.6;
    case Goal.stayActiveSenior:
      proteinPerKg = 1.2;
    case Goal.generalFitness:
    case Goal.mobilityAndPain:
      break;
  }
  final floor = p.sex == Sex.male ? 1500.0 : 1200.0;
  if (calories < floor) calories = floor;
  final kcal = (calories / 10).round() * 10;
  return NutritionTargets(
    calories: kcal,
    proteinG: (p.weightKg * proteinPerKg).round(),
    carbsG: (kcal * 0.5 / 4).round(),
    fatG: (kcal * 0.3 / 9).round(),
    fibreG: (kcal / 1000 * 14).round(),
    note: noDeficit
        ? 'Weight loss is paused, so this is a maintenance estimate. Your midwife, doctor or dietitian can advise you.'
        : 'Estimate only. A dietitian can give you exact targets.',
  );
}
