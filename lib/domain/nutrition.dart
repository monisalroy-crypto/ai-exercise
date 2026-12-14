import 'micros.dart';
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

/// Protein eaten at each meal of the day, in the order Breakfast, Lunch, Dinner, Snack.
Map<String, double> proteinByMeal(List<FoodEntry> dayEntries) {
  final out = <String, double>{};
  for (final m in const ['Breakfast', 'Lunch', 'Dinner', 'Snack']) {
    final g = dayEntries.where((e) => e.meal == m).fold<double>(0, (s, e) => s + e.proteinG);
    if (g > 0 || m != 'Snack') out[m] = g;
  }
  return out;
}

/// Protein to aim for at each main meal (ISSN 2017: about 20 to 40 g, every 3 to 4 hours; older adults toward
/// the top of that range).
int proteinPerMealTarget(int age) => age >= 65 ? 30 : 20;

/// Calories eaten since Monday and the week's budget (7 × the daily target), for adults with a calorie target.
(int eaten, int budget) weeklyCalories(List<FoodEntry> entries, int dailyTarget, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final eaten = entries.where((e) => !e.date.isBefore(monday)).fold<int>(0, (s, e) => s + e.calories);
  return (eaten, dailyTarget * 7);
}

/// A recipe the person saved: totals per portion.
class Recipe {
  const Recipe({required this.name, required this.portions, required this.total});
  final String name;
  final int portions;

  /// Whole-recipe totals.
  final FoodEntry total;

  FoodEntry portion({required String id, required DateTime date, required String meal}) => FoodEntry(
    id: id,
    date: date,
    name: '$name (1 of $portions)',
    calories: (total.calories / portions).round(),
    proteinG: total.proteinG / portions,
    carbsG: total.carbsG / portions,
    fatG: total.fatG / portions,
    fibreG: total.fibreG / portions,
    sugarG: total.sugarG / portions,
    meal: meal,
    micros: {for (final e in total.micros.entries) e.key: e.value / portions},
  );

  static Recipe fromEntries(String name, int portions, List<FoodEntry> parts) => Recipe(
    name: name,
    portions: portions < 1 ? 1 : portions,
    total: FoodEntry(
      id: 'recipe',
      date: DateTime(2000),
      name: name,
      calories: parts.fold(0, (s, e) => s + e.calories),
      proteinG: parts.fold(0, (s, e) => s + e.proteinG),
      carbsG: parts.fold(0, (s, e) => s + e.carbsG),
      fatG: parts.fold(0, (s, e) => s + e.fatG),
      fibreG: parts.fold(0, (s, e) => s + e.fibreG),
      sugarG: parts.fold(0, (s, e) => s + e.sugarG),
      micros: microTotals(parts.map((e) => e.micros)).totals,
    ),
  );

  Map<String, dynamic> toJson() => {'name': name, 'portions': portions, 'total': total.toJson()};

  static Recipe? fromJson(Map<dynamic, dynamic> j) {
    try {
      return Recipe(
        name: '${j['name']}',
        portions: (j['portions'] as num).toInt(),
        total: FoodEntry.fromJson(j['total'] as Map),
      );
    } catch (_) {
      return null;
    }
  }
}

/// What the weight trend says about real calorie needs.
class AdaptiveCalories {
  const AdaptiveCalories({
    required this.estimatedNeeds,
    required this.target,
    required this.kgPerWeek,
    required this.daysLogged,
    required this.reason,
  });

  /// Calories a day that would keep weight steady, from intake and the weight trend.
  final int estimatedNeeds;

  /// The new daily target (needs plus the goal's change), within safe limits.
  final int target;
  final double kgPerWeek;
  final int daysLogged;
  final String reason;
}

/// About 7,700 kcal per kg of body weight change (a common rule of thumb; real numbers vary).
const kcalPerKg = 7700;

/// Learns calorie needs from the last 28 days: average calories on fully logged days (1,000 kcal or more, at least
/// 14 such days) and the weight trend (at least 3 weigh-ins spread over 14 days or more). Needs = intake minus
/// the energy of the weight change. The target then adds the goal's change, stays within 500 kcal of the formula
/// estimate and never goes under the calorie floor. Adults only; null when there isn't enough data.
AdaptiveCalories? adaptiveCalories(Profile p, List<FoodEntry> food, List<WeightEntry> weights, {DateTime? now}) {
  if (p.age < 18 || p.noNumbers) return null;
  final formula = targetsFor(p).calories;
  if (formula == null) return null;
  final today = now ?? DateTime.now();
  final since = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 28));
  final byDay = <DateTime, int>{};
  for (final e in food) {
    if (e.date.isBefore(since) || e.date.isAfter(today)) continue;
    final d = DateTime(e.date.year, e.date.month, e.date.day);
    byDay[d] = (byDay[d] ?? 0) + e.calories;
  }
  final full = byDay.values.where((k) => k >= 1000).toList();
  if (full.length < 14) return null;
  final ws = weights.where((w) => !w.date.isBefore(since) && !w.date.isAfter(today)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  if (ws.length < 3 || ws.last.date.difference(ws.first.date).inDays < 14) return null;
  // Least-squares slope in kg per day.
  final t0 = ws.first.date;
  final xs = [for (final w in ws) w.date.difference(t0).inHours / 24];
  final ys = [for (final w in ws) w.kg];
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var num = 0.0, den = 0.0;
  for (var i = 0; i < xs.length; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    den += (xs[i] - mx) * (xs[i] - mx);
  }
  if (den == 0) return null;
  final slope = num / den;
  final intake = full.reduce((a, b) => a + b) / full.length;
  final needs = intake - slope * kcalPerKg;
  final noDeficit = p.pauseDeficit || p.conditionIds.contains('pregnancy');
  final change = switch (p.goal) {
    Goal.loseWeight when noDeficit => 0,
    Goal.loseWeight => -400,
    Goal.buildStrength => 250,
    _ => 0,
  };
  final floor = p.sex == Sex.male ? 1500 : 1200;
  var target = (needs + change).clamp(formula - 500.0, formula + 500.0);
  if (target < floor) target = floor.toDouble();
  final kgWeek = slope * 7;
  // Losing more than 1% of body weight a week: don't cut further.
  final fast = kgWeek < -0.01 * p.weightKg;
  if (fast && target < formula) target = formula.toDouble();
  final rounded = (target / 10).round() * 10;
  final trend = kgWeek.abs() < 0.1
      ? 'your weight has stayed about the same'
      : 'your weight has gone ${kgWeek > 0 ? 'up' : 'down'} about ${kgWeek.abs().toStringAsFixed(1)} kg a week';
  return AdaptiveCalories(
    estimatedNeeds: (needs / 10).round() * 10,
    target: rounded,
    kgPerWeek: kgWeek,
    daysLogged: full.length,
    reason:
        'Over ${full.length} fully logged days you ate about ${(intake / 10).round() * 10} kcal a day and $trend, '
        'so your body seems to use about ${(needs / 10).round() * 10} kcal a day.'
        '${fast ? ' You\'re losing weight quickly, so the target won\'t go lower. Talk to your doctor if this wasn\'t planned.' : ''}',
  );
}

/// Targets with the learned calorie number swapped in (carbs, fat and fibre follow it).
NutritionTargets withCalories(NutritionTargets t, AdaptiveCalories a) => NutritionTargets(
  calories: a.target,
  proteinG: t.proteinG,
  carbsG: (a.target * 0.5 / 4).round(),
  fatG: (a.target * 0.3 / 9).round(),
  fibreG: (a.target / 1000 * 14).round(),
  note: 'Learned from your food log and weight trend. ${a.reason}',
);

/// Protein to aim for at a main meal from body weight: about 0.4 g per kg (Schoenfeld and Aragon 2018, J Int Soc
/// Sports Nutr), at least the age-based amount and at most 40 g. Studies don't support a bigger daily amount on
/// training days, so training days get a timing tip instead of a bigger number.
int proteinPerMealFor(Profile p) {
  final byWeight = (p.weightKg * 0.4).round();
  final floor = proteinPerMealTarget(p.age);
  return byWeight.clamp(floor, 40);
}

/// Extra cooking fat added to a home-cooked dish.
enum CookingFat { oil, ghee, butter }

String cookingFatLabel(CookingFat f) => switch (f) {
  CookingFat.oil => 'Oil',
  CookingFat.ghee => 'Ghee',
  CookingFat.butter => 'Butter',
};

/// Grams in a level teaspoon of oil (USDA: 1 tbsp oil = 13.6 g); used for ghee and butter too, as an estimate.
const cookingFatGramsPerTsp = 4.5;

/// Calories, fat and saturated fat for [tsp] teaspoons, from USDA SR28 values per 100 g: vegetable oil 884 kcal and
/// 100 g fat (saturated fat depends on the oil, so not counted); ghee (butter oil) 876 kcal, 99.5 g fat, 61.9 g
/// saturated; butter 717 kcal, 81.1 g fat, 51.4 g saturated.
({int kcal, double fatG, double? satFatG}) cookingFatFor(CookingFat f, double tsp) {
  final g = tsp * cookingFatGramsPerTsp;
  final (kcal, fat, sat) = switch (f) {
    CookingFat.oil => (884.0, 100.0, null),
    CookingFat.ghee => (876.0, 99.5, 61.9),
    CookingFat.butter => (717.0, 81.1, 51.4),
  };
  double r(double v) => (v * 10).round() / 10;
  return (kcal: (kcal * g / 100).round(), fatG: r(fat * g / 100), satFatG: sat == null ? null : r(sat * g / 100));
}
