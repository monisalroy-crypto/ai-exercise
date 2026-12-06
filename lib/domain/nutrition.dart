import 'models.dart';

class NutritionTargets {
  const NutritionTargets({this.calories, required this.proteinG, required this.note});

  /// Null for children and teens: we don't set calorie targets for them.
  final int? calories;
  final int proteinG;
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

NutritionTargets targetsFor(Profile p) {
  if (p.age < 18) {
    return NutritionTargets(
      proteinG: (p.weightKg * 0.95).round(),
      note: 'For under-18s we only track meals. Ask a doctor or dietitian about calorie needs.',
    );
  }
  const activity = 1.4; // lightly active
  var calories = restingCalories(p) * activity;
  var proteinPerKg = 1.2;
  switch (p.goal) {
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
  return NutritionTargets(
    calories: (calories / 10).round() * 10,
    proteinG: (p.weightKg * proteinPerKg).round(),
    note: 'Estimate only. A dietitian can give you exact targets.',
  );
}
