import 'dart:math' as math;

import 'food_library.dart';

enum Diet { vegetarian, eggetarian, nonVeg }

String dietLabel(Diet d) => switch (d) {
  Diet.vegetarian => 'Vegetarian',
  Diet.eggetarian => 'Vegetarian + eggs',
  Diet.nonVeg => 'Non-vegetarian',
};

/// One food in a plan, with how many of its servings.
class PlanItem {
  const PlanItem(this.food, this.servings);
  final LibraryFood food;
  final double servings;
  int get kcal => (food.kcal * servings).round();
  double get protein => food.proteinG * servings;

  String get label {
    final n = servings;
    final count = n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    if (food.servingG == 100 && food.serving == '100 g') return '${food.name}, ${(100 * n).round()} g';
    return n == 1 ? '${food.name} (${food.serving})' : '${food.name} × $count (${food.serving} each)';
  }
}

class PlannedMeal {
  const PlannedMeal(this.name, this.items);
  final String name;
  final List<PlanItem> items;
  int get kcal => items.fold(0, (s, i) => s + i.kcal);
  double get protein => items.fold(0, (s, i) => s + i.protein);
}

class DayMeals {
  const DayMeals(this.date, this.meals);
  final DateTime date;
  final List<PlannedMeal> meals;
  int get kcal => meals.fold(0, (s, m) => s + m.kcal);
  double get protein => meals.fold(0, (s, m) => s + m.protein);
}

LibraryFood _f(String name) => foodLibrary.firstWhere((f) => f.name == name);

// Everyday home-style choices. Fried snacks, sweets and restaurant versions
// are left out of plans on purpose (they're still in the food list).
const _breakfastVeg = ['Idli', 'Dosa', 'Masala dosa', 'Poha', 'Upma', 'Aloo paratha', 'Gobi paratha', 'Paneer paratha'];
const _breakfastEgg = ['Egg, poultry, omlet', 'Egg, poultry, whole, boiled'];
const _mainsVeg = [
  'Dal tadka',
  'Moong dal',
  'Chana dal',
  'Masoor dal',
  'Toor dal',
  'Chana masala',
  'Palak paneer',
  'Matar paneer',
  'Kadai paneer',
  'Soya chaap',
  'Sambar',
];
const _mainsNonVeg = ['Chicken curry', 'Chicken tikka masala', 'Tandoori chicken'];
const _bases = ['Roti', 'Rice', 'Jeera rice', 'Veg pulao'];
const _fruit = ['Banana, ripe, robusta', 'Apple, big', 'Guava, white flesh', 'Papaya, ripe', 'Orange, pulp'];

/// Every library food a plan can use, for checking the names exist.
const mealPlanFoodNames = [
  ..._breakfastVeg,
  ..._breakfastEgg,
  ..._mainsVeg,
  ..._mainsNonVeg,
  ..._bases,
  ..._fruit,
  'Chai',
  'Almond',
  'Ground nut',
];

/// A simple week of home-style Indian meals near the calorie and protein
/// targets. Same inputs give the same plan, so it doesn't change on every open.
List<DayMeals> weekPlan({required DateTime start, required int calories, required int proteinG, required Diet diet}) {
  final days = <DayMeals>[];
  for (var d = 0; d < 7; d++) {
    final date = DateTime(start.year, start.month, start.day + d);
    final rnd = math.Random(date.year * 1000 + date.month * 50 + date.day + diet.index * 7);
    T pick<T>(List<T> xs) => xs[rnd.nextInt(xs.length)];

    final breakfastChoices = [..._breakfastVeg, if (diet != Diet.vegetarian) ..._breakfastEgg];
    final mains = [..._mainsVeg, if (diet == Diet.nonVeg) ..._mainsNonVeg, if (diet == Diet.nonVeg) ..._mainsNonVeg];
    final b = _f(pick(breakfastChoices));
    final lunchMain = _f(pick(mains));
    var dinnerMain = _f(pick(mains));
    if (dinnerMain == lunchMain) dinnerMain = _f(mains[(mains.indexOf(lunchMain.name) + 3) % mains.length]);
    final lunchBase = _f(pick(_bases));
    final dinnerBase = _f('Roti');

    final breakfast = <PlanItem>[PlanItem(b, 1), PlanItem(_f('Chai'), 1)];
    final snack = <PlanItem>[
      PlanItem(_f(pick(_fruit)), 1.5),
      PlanItem(_f(rnd.nextBool() ? 'Almond' : 'Ground nut'), 0.2),
    ];
    final lunch = <PlanItem>[PlanItem(lunchMain, 1), PlanItem(lunchBase, lunchBase.name == 'Roti' ? 2 : 1)];
    final dinner = <PlanItem>[PlanItem(dinnerMain, 1), PlanItem(dinnerBase, 2)];

    // Adjust portions toward the calorie target: rotis and rice first, then the
    // mains, within sensible limits.
    int total() => [...breakfast, ...snack, ...lunch, ...dinner].fold(0, (s, i) => s + i.kcal);
    void scale(List<PlanItem> meal, int i, double step, double min, double max) {
      final it = meal[i];
      final next = (it.servings + step).clamp(min, max);
      meal[i] = PlanItem(it.food, next);
    }

    final rotiLunch = lunch[1].food.name == 'Roti';
    // Levers tried in turn: (meal, item, step, min, max).
    final levers = <(List<PlanItem>, int, double, double, double)>[
      (dinner, 1, 1, 1, 4),
      (lunch, 1, rotiLunch ? 1 : 0.5, rotiLunch ? 1 : 0.5, rotiLunch ? 4 : 2.5),
      (breakfast, 0, 0.5, 1, 2),
      (snack, 1, 0.1, 0.1, 0.4),
      (lunch, 0, 0.5, 1, 2),
      (dinner, 0, 0.5, 1, 2),
    ];
    for (var guard = 0; guard < 40; guard++) {
      final gap = calories - total();
      if (gap.abs() < 120) break;
      final (meal, i, step, min, max) = levers[guard % levers.length];
      scale(meal, i, gap > 0 ? step : -step, min, max);
    }
    // If protein is well short, make the dinner main a bigger portion.
    final protein = [...breakfast, ...snack, ...lunch, ...dinner].fold<double>(0, (s, i) => s + i.protein);
    if (protein < proteinG * 0.8 && dinner[0].servings < 1.5) dinner[0] = PlanItem(dinner[0].food, 1.5);
    days.add(
      DayMeals(date, [
        PlannedMeal('Breakfast', breakfast),
        PlannedMeal('Lunch', lunch),
        PlannedMeal('Snack', snack),
        PlannedMeal('Dinner', dinner),
      ]),
    );
  }
  return days;
}

/// Main ingredients to buy for each planned food (no amounts: home recipes vary).
const _ingredients = <String, List<String>>{
  'Idli': ['Idli rice', 'Urad dal'],
  'Dosa': ['Dosa rice', 'Urad dal'],
  'Masala dosa': ['Dosa rice', 'Urad dal', 'Potatoes', 'Onions'],
  'Poha': ['Poha (flattened rice)', 'Onions', 'Peanuts'],
  'Upma': ['Rava (semolina)', 'Onions'],
  'Aloo paratha': ['Atta (wheat flour)', 'Potatoes'],
  'Gobi paratha': ['Atta (wheat flour)', 'Cauliflower'],
  'Paneer paratha': ['Atta (wheat flour)', 'Paneer'],
  'Egg, poultry, omlet': ['Eggs', 'Onions'],
  'Egg, poultry, whole, boiled': ['Eggs'],
  'Dal tadka': ['Toor dal', 'Tomatoes', 'Onions'],
  'Moong dal': ['Moong dal'],
  'Chana dal': ['Chana dal'],
  'Masoor dal': ['Masoor dal'],
  'Toor dal': ['Toor dal'],
  'Chana masala': ['Chickpeas (kabuli chana)', 'Tomatoes', 'Onions'],
  'Palak paneer': ['Spinach (palak)', 'Paneer'],
  'Matar paneer': ['Green peas', 'Paneer', 'Tomatoes'],
  'Kadai paneer': ['Paneer', 'Capsicum', 'Tomatoes'],
  'Soya chaap': ['Soya chaap'],
  'Sambar': ['Toor dal', 'Mixed vegetables', 'Tamarind'],
  'Chicken curry': ['Chicken', 'Onions', 'Tomatoes'],
  'Chicken tikka masala': ['Chicken', 'Curd', 'Tomatoes'],
  'Tandoori chicken': ['Chicken', 'Curd'],
  'Roti': ['Atta (wheat flour)'],
  'Rice': ['Rice'],
  'Jeera rice': ['Rice', 'Cumin (jeera)'],
  'Veg pulao': ['Rice', 'Mixed vegetables'],
  'Chai': ['Tea leaves', 'Milk'],
  'Banana, ripe, robusta': ['Bananas'],
  'Apple, big': ['Apples'],
  'Guava, white flesh': ['Guavas'],
  'Papaya, ripe': ['Papaya'],
  'Orange, pulp': ['Oranges'],
  'Almond': ['Almonds'],
  'Ground nut': ['Peanuts'],
};

/// Shopping list for a plan: ingredient -> the planned foods that need it.
Map<String, Set<String>> groceryList(List<DayMeals> plan) {
  final out = <String, Set<String>>{};
  for (final d in plan) {
    for (final m in d.meals) {
      for (final it in m.items) {
        for (final ing in _ingredients[it.food.name] ?? [it.food.name]) {
          out.putIfAbsent(ing, () => {}).add(it.food.name);
        }
      }
    }
  }
  return Map.fromEntries(out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}
