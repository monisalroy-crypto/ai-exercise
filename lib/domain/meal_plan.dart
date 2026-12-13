import 'dart:math' as math;

import 'allergens.dart';
import 'food_library.dart';

enum Diet { vegetarian, eggetarian, nonVeg }

String dietLabel(Diet d) => switch (d) {
  Diet.vegetarian => 'Vegetarian',
  Diet.eggetarian => 'Vegetarian + eggs',
  Diet.nonVeg => 'Non-vegetarian',
};

enum Cuisine { indian, american, mexican, chinese, italian, mediterranean }

String cuisineLabel(Cuisine c) => switch (c) {
  Cuisine.indian => 'Indian',
  Cuisine.american => 'American',
  Cuisine.mexican => 'Mexican',
  Cuisine.chinese => 'Chinese',
  Cuisine.italian => 'Italian',
  Cuisine.mediterranean => 'Mediterranean',
};

/// One food in a plan, with how many of its servings (100 g foods: 1 = 100 g).
class PlanItem {
  const PlanItem(this.food, this.servings);
  final LibraryFood food;
  final double servings;
  int get kcal => (food.kcal * servings).round();
  double get protein => food.proteinG * servings;

  String get label {
    final n = servings;
    if (food.serving == '100 g') return '${food.name}, ${(100 * n).round()} g';
    final count = n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
    return n == 1 ? '${food.name} (${food.serving})' : '${food.name} × $count (${food.serving} each)';
  }
}

class PlannedMeal {
  const PlannedMeal(this.name, this.items, {this.cuisine});
  final String name;
  final List<PlanItem> items;
  final Cuisine? cuisine;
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

/// 0 = vegetarian, 1 = has egg, 2 = has meat or fish.
class _T {
  const _T(this.cuisine, this.level, this.items);
  final Cuisine cuisine;
  final int level;
  final List<(String, double)> items;
}

const _v = 0, _e = 1, _m = 2;

const _usdaChicken = 'Chicken, breast, meat only, cooked, roasted';
const _salmon = 'Fish, salmon, Atlantic, farmed, cooked';
const _brownRice = 'Rice, brown, long-grain, cooked';
const _whiteRice = 'Rice, white, long-grain, cooked';
const _greek = 'Yogurt, Greek, plain, whole milk';
const _wwBread = 'Bread, whole-wheat';
const _romaine = 'Lettuce, cos or romaine, raw';
const _blackBeans = 'Beans, black, mature seeds, cooked, boiled';
const _couscous = 'Couscous, cooked';
const _hummus = 'Hummus, home prepared';

const _breakfasts = <_T>[
  _T(Cuisine.indian, _v, [('Idli', 1.5), ('Sambar', 0.5), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Dosa', 2), ('Sambar', 0.5), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Masala dosa', 1), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Poha', 1), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Upma', 1), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Aloo paratha', 1), ('Chai', 1)]),
  _T(Cuisine.indian, _v, [('Paneer paratha', 1), ('Chai', 1)]),
  _T(Cuisine.indian, _e, [('Egg, poultry, omlet', 1), ('Roti', 2), ('Chai', 1)]),
  _T(Cuisine.american, _v, [
    ('Cereals, oats, regular and quick, cooked with water, without salt', 2.5),
    ('Bananas, raw', 1),
    ('Milk, whole, Cow', 1.5),
  ]),
  _T(Cuisine.american, _v, [(_greek, 2), ('Blueberries, raw', 1), ('Cereals ready-to-eat, granola, homemade', 0.3)]),
  _T(Cuisine.american, _e, [('Egg, whole, cooked, scrambled', 1.2), (_wwBread, 0.6), ('Oranges, raw', 1.3)]),
  _T(Cuisine.american, _v, [('Pancakes, plain', 1.5), (_greek, 1), ('Blueberries, raw', 0.8)]),
  _T(Cuisine.mediterranean, _e, [
    ('Egg, whole, cooked, hard-boiled', 1),
    (_wwBread, 0.6),
    ('Cheese, feta', 0.3),
    ('Oranges, raw', 1.3),
  ]),
];

const _mains = <_T>[
  // Indian
  _T(Cuisine.indian, _v, [('Dal tadka', 1), ('Roti', 2), ('Rice', 0.5)]),
  _T(Cuisine.indian, _v, [('Rajma chawal', 1)]),
  _T(Cuisine.indian, _v, [('Chana masala', 1), ('Roti', 2)]),
  _T(Cuisine.indian, _v, [('Palak paneer', 1), ('Roti', 2)]),
  _T(Cuisine.indian, _v, [('Matar paneer', 1), ('Jeera rice', 1)]),
  _T(Cuisine.indian, _v, [('Moong dal', 1), ('Rice', 1), ('Roti', 1)]),
  _T(Cuisine.indian, _v, [('Sambar', 1), ('Rice', 1.5)]),
  _T(Cuisine.indian, _v, [('Kadai paneer', 1), ('Roti', 2)]),
  _T(Cuisine.indian, _v, [('Soya chaap', 1), ('Roti', 2)]),
  _T(Cuisine.indian, _m, [('Chicken curry', 1), ('Roti', 2)]),
  _T(Cuisine.indian, _m, [('Chicken tikka masala', 1), ('Rice', 1)]),
  _T(Cuisine.indian, _m, [('Tandoori chicken', 1), ('Dal tadka', 1), ('Roti', 1)]),
  // American
  _T(Cuisine.american, _m, [
    (_usdaChicken, 1.5),
    ('Potatoes, baked, flesh and skin, without salt', 2),
    ('Broccoli, cooked, boiled, drained, without salt', 1.5),
  ]),
  _T(Cuisine.american, _m, [(_salmon, 1.5), (_brownRice, 1.5), ('Vegetables, mixed, frozen, cooked, boiled', 1.5)]),
  _T(Cuisine.american, _m, [('Restaurant, family style, chili with meat and beans', 3), (_wwBread, 0.6)]),
  _T(Cuisine.american, _m, [('Fish, tuna, light, canned in water, drained solids', 1), (_wwBread, 0.8), (_romaine, 1)]),
  _T(Cuisine.american, _v, [
    (_blackBeans, 1.5),
    (_brownRice, 1.5),
    ('Sweet potato, cooked, baked in skin, flesh, without salt', 1.5),
  ]),
  // Mexican
  _T(Cuisine.mexican, _m, [
    ('Restaurant, Mexican, soft taco with ground beef, cheese and lettuce', 2),
    ('Restaurant, Mexican, refried beans', 1),
    ('Restaurant, Mexican, spanish rice', 1),
  ]),
  _T(Cuisine.mexican, _v, [('Restaurant, Mexican, cheese enchilada', 2), (_blackBeans, 1)]),
  _T(Cuisine.mexican, _v, [('Restaurant, Latino, Arroz con frijoles negros (rice and black beans)', 3), (_romaine, 1)]),
  _T(Cuisine.mexican, _v, [('Restaurant, Mexican, cheese quesadilla', 1.5), ('Restaurant, Mexican, refried beans', 1)]),
  // Chinese
  _T(Cuisine.chinese, _m, [('Restaurant, Chinese, chicken and vegetables', 3), (_whiteRice, 1.5)]),
  _T(Cuisine.chinese, _m, [('Restaurant, Chinese, kung pao chicken', 2.5), (_brownRice, 1.5)]),
  _T(Cuisine.chinese, _m, [('Restaurant, Chinese, beef and vegetables', 3), (_whiteRice, 1.5)]),
  _T(Cuisine.chinese, _m, [('Restaurant, Chinese, shrimp and vegetables', 3), (_whiteRice, 1.5)]),
  _T(Cuisine.chinese, _v, [
    ('Restaurant, Chinese, vegetable lo mein, without meat', 2.5),
    ('Tofu, firm, prepared with calcium sulfate and magnesium chloride (nigari)', 1),
  ]),
  _T(Cuisine.chinese, _e, [
    ('Restaurant, Chinese, fried rice, without meat', 2.5),
    ('Egg, whole, cooked, scrambled', 0.5),
  ]),
  // Italian
  _T(Cuisine.italian, _m, [('Restaurant, Italian, spaghetti with meat sauce', 3.5)]),
  _T(Cuisine.italian, _v, [('Restaurant, Italian, spaghetti with pomodoro sauce (no meat)', 3.5), (_romaine, 1)]),
  _T(Cuisine.italian, _m, [('Restaurant, Italian, lasagna with meat', 3)]),
  _T(Cuisine.italian, _v, [('Restaurant, Italian, cheese ravioli with marinara sauce', 3)]),
  _T(Cuisine.italian, _m, [
    ('Restaurant, Italian, chicken parmesan without pasta', 1.5),
    ('Pasta, cooked, without added salt', 1.5),
  ]),
  // Mediterranean
  _T(Cuisine.mediterranean, _v, [('Falafel, home-prepared', 1), (_hummus, 0.7), ('Bread, pita, whole-wheat', 0.6)]),
  _T(Cuisine.mediterranean, _v, [
    ('Lentils, mature seeds, cooked, boiled, without salt', 2),
    (_couscous, 1.5),
    ('Cheese, feta', 0.3),
  ]),
  _T(Cuisine.mediterranean, _m, [(_salmon, 1.5), (_couscous, 1.5), (_romaine, 1)]),
  _T(Cuisine.mediterranean, _m, [(_usdaChicken, 1.5), ('Quinoa, cooked', 1.5), (_hummus, 0.5)]),
];

const _snacks = <_T>[
  _T(Cuisine.indian, _v, [('Banana, ripe, robusta', 1.5), ('Almond', 0.2)]),
  _T(Cuisine.indian, _v, [('Guava, white flesh', 1.5), ('Ground nut', 0.2)]),
  _T(Cuisine.indian, _v, [('Papaya, ripe', 2), ('Almond', 0.2)]),
  _T(Cuisine.american, _v, [('Apples, raw, with skin', 1.5), ('Peanut Butter, smooth', 0.2)]),
  _T(Cuisine.american, _v, [(_greek, 1.5), ('Blueberries, raw', 0.7)]),
  _T(Cuisine.mediterranean, _v, [(_hummus, 0.6), ('Bread, pita, whole-wheat', 0.3)]),
];

/// Every food a plan can use, for checking the names exist.
List<String> get mealPlanFoodNames => [
  for (final t in [..._breakfasts, ..._mains, ..._snacks])
    for (final (n, _) in t.items) n,
];

/// Food counted in whole pieces (roti, idli...), so portions stay whole.
bool _countable(LibraryFood f) =>
    RegExp(r'^\d+ (medium|plain|masala|aloo|paneer|gobi|mooli|mix)|roti|idli|dosa|paratha|naan|piece|leg')
        .hasMatch(f.serving.toLowerCase());

double _round(LibraryFood f, double s) {
  if (f.serving == '100 g') return math.max(0.25, (s * 4).round() / 4);
  if (_countable(f)) return math.max(1, s.roundToDouble());
  return math.max(0.5, (s * 2).round() / 2);
}

/// A week of meals near the calorie target, mixing the chosen cuisines.
/// Same inputs give the same plan, so it doesn't change every time it opens.
List<DayMeals> weekPlan({
  required DateTime start,
  required int calories,
  required int proteinG,
  required Diet diet,
  Set<Cuisine> cuisines = const {...Cuisine.values},
  Set<Allergen> avoid = const {},
}) {
  final maxLevel = switch (diet) {
    Diet.vegetarian => _v,
    Diet.eggetarian => _e,
    Diet.nonVeg => _m,
  };
  final chosen = cuisines.isEmpty ? Cuisine.values.toSet() : cuisines;
  // Leaves out meals whose foods or main ingredients point to an allergen the person avoids.
  bool safe(_T t) =>
      avoid.isEmpty ||
      t.items.every(
        (i) => clashes(i.$1, avoid).isEmpty && (_ingredients[i.$1] ?? const []).every((x) => clashes(x, avoid).isEmpty),
      );
  bool ok(_T t) => t.level <= maxLevel && chosen.contains(t.cuisine) && safe(t);
  bool okOrAny(_T t, List<_T> pool) => ok(t) || (!pool.any(ok) && t.level <= maxLevel && safe(t));
  final breakfasts = _breakfasts.where((t) => okOrAny(t, _breakfasts)).toList();
  final mains = _mains.where((t) => okOrAny(t, _mains)).toList();
  final snacks = _snacks.where((t) => okOrAny(t, _snacks)).toList();
  final seed =
      start.year * 400 +
      start.month * 31 +
      start.day +
      diet.index * 7919 +
      chosen.fold(0, (s, c) => s + (1 << c.index)) * 131;
  final rnd = math.Random(seed);
  final mainOrder = [...mains]..shuffle(rnd);
  if (breakfasts.isEmpty || mainOrder.isEmpty || snacks.isEmpty) return const [];

  final days = <DayMeals>[];
  for (var d = 0; d < 7; d++) {
    final date = DateTime(start.year, start.month, start.day + d);
    final b = breakfasts[rnd.nextInt(breakfasts.length)];
    final l = mainOrder[(2 * d) % mainOrder.length];
    final dn = mainOrder[(2 * d + 1) % mainOrder.length];
    final s = snacks[rnd.nextInt(snacks.length)];
    List<PlanItem> items(_T t, double k) => [
      for (final (name, servings) in t.items)
        if (foodNamed(name) case final f?) PlanItem(f, _round(f, servings * k)),
    ];
    int kcal(_T t) => items(t, 1).fold(0, (a, i) => a + i.kcal);
    final snackKcal = kcal(s);
    final base = kcal(b) + kcal(l) + kcal(dn);
    final k = base == 0 ? 1.0 : ((calories - snackKcal) / base).clamp(0.6, 1.8);
    days.add(
      DayMeals(date, [
        PlannedMeal('Breakfast', items(b, k), cuisine: b.cuisine),
        PlannedMeal('Lunch', items(l, k), cuisine: l.cuisine),
        PlannedMeal('Snack', items(s, 1), cuisine: s.cuisine),
        PlannedMeal('Dinner', items(dn, k), cuisine: dn.cuisine),
      ]),
    );
  }
  return days;
}

/// Main ingredients to buy for each planned food (no amounts: recipes vary).
const _ingredients = <String, List<String>>{
  'Idli': ['Idli rice', 'Urad dal'],
  'Dosa': ['Dosa rice', 'Urad dal'],
  'Masala dosa': ['Dosa rice', 'Urad dal', 'Potatoes', 'Onions'],
  'Poha': ['Poha (flattened rice)', 'Onions', 'Peanuts'],
  'Upma': ['Rava (semolina)', 'Onions'],
  'Aloo paratha': ['Atta (wheat flour)', 'Potatoes'],
  'Paneer paratha': ['Atta (wheat flour)', 'Paneer'],
  'Egg, poultry, omlet': ['Eggs', 'Onions'],
  'Dal tadka': ['Toor dal', 'Tomatoes', 'Onions'],
  'Rajma chawal': ['Rajma (kidney beans)', 'Rice', 'Tomatoes', 'Onions'],
  'Moong dal': ['Moong dal'],
  'Chana masala': ['Chickpeas', 'Tomatoes', 'Onions'],
  'Palak paneer': ['Spinach', 'Paneer'],
  'Matar paneer': ['Green peas', 'Paneer', 'Tomatoes'],
  'Kadai paneer': ['Paneer', 'Capsicum', 'Tomatoes'],
  'Soya chaap': ['Soya chaap'],
  'Sambar': ['Toor dal', 'Mixed vegetables', 'Tamarind'],
  'Chicken curry': ['Chicken', 'Onions', 'Tomatoes'],
  'Chicken tikka masala': ['Chicken', 'Curd (yogurt)', 'Tomatoes'],
  'Tandoori chicken': ['Chicken', 'Curd (yogurt)'],
  'Roti': ['Atta (wheat flour)'],
  'Rice': ['Rice'],
  'Jeera rice': ['Rice', 'Cumin (jeera)'],
  'Chai': ['Tea leaves', 'Milk'],
  'Banana, ripe, robusta': ['Bananas'],
  'Guava, white flesh': ['Guavas'],
  'Papaya, ripe': ['Papaya'],
  'Almond': ['Almonds'],
  'Ground nut': ['Peanuts'],
  'Milk, whole, Cow': ['Milk'],
  'Cereals, oats, regular and quick, cooked with water, without salt': ['Rolled oats'],
  'Bananas, raw': ['Bananas'],
  _greek: ['Greek yogurt'],
  'Blueberries, raw': ['Blueberries'],
  'Cereals ready-to-eat, granola, homemade': ['Granola'],
  'Egg, whole, cooked, scrambled': ['Eggs'],
  'Egg, whole, cooked, hard-boiled': ['Eggs'],
  _wwBread: ['Whole-wheat bread'],
  'Oranges, raw': ['Oranges'],
  'Pancakes, plain': ['Pancake mix or flour, eggs, milk'],
  'Cheese, feta': ['Feta cheese'],
  _usdaChicken: ['Chicken breast'],
  'Potatoes, baked, flesh and skin, without salt': ['Potatoes'],
  'Broccoli, cooked, boiled, drained, without salt': ['Broccoli'],
  _salmon: ['Salmon'],
  _brownRice: ['Brown rice'],
  _whiteRice: ['Rice'],
  'Vegetables, mixed, frozen, cooked, boiled': ['Frozen mixed vegetables'],
  'Restaurant, family style, chili with meat and beans': ['Minced beef', 'Kidney beans', 'Canned tomatoes'],
  'Fish, tuna, light, canned in water, drained solids': ['Canned tuna'],
  _romaine: ['Lettuce'],
  _blackBeans: ['Black beans'],
  'Sweet potato, cooked, baked in skin, flesh, without salt': ['Sweet potatoes'],
  'Restaurant, Mexican, soft taco with ground beef, cheese and lettuce': [
    'Tortillas',
    'Minced beef',
    'Cheese',
    'Lettuce',
  ],
  'Restaurant, Mexican, refried beans': ['Pinto beans'],
  'Restaurant, Mexican, spanish rice': ['Rice', 'Tomatoes'],
  'Restaurant, Mexican, cheese enchilada': ['Corn tortillas', 'Cheese', 'Enchilada sauce'],
  'Restaurant, Latino, Arroz con frijoles negros (rice and black beans)': ['Rice', 'Black beans'],
  'Restaurant, Mexican, cheese quesadilla': ['Flour tortillas', 'Cheese'],
  'Restaurant, Chinese, chicken and vegetables': ['Chicken', 'Stir-fry vegetables', 'Soy sauce'],
  'Restaurant, Chinese, kung pao chicken': ['Chicken', 'Peanuts', 'Peppers', 'Soy sauce'],
  'Restaurant, Chinese, beef and vegetables': ['Beef strips', 'Stir-fry vegetables', 'Soy sauce'],
  'Restaurant, Chinese, shrimp and vegetables': ['Shrimp', 'Stir-fry vegetables', 'Soy sauce'],
  'Restaurant, Chinese, vegetable lo mein, without meat': ['Egg noodles', 'Stir-fry vegetables', 'Soy sauce'],
  'Tofu, firm, prepared with calcium sulfate and magnesium chloride (nigari)': ['Firm tofu'],
  'Restaurant, Chinese, fried rice, without meat': ['Rice', 'Frozen peas and carrots', 'Soy sauce'],
  'Restaurant, Italian, spaghetti with meat sauce': ['Spaghetti', 'Minced beef', 'Tomato sauce'],
  'Restaurant, Italian, spaghetti with pomodoro sauce (no meat)': ['Spaghetti', 'Tomato sauce'],
  'Restaurant, Italian, lasagna with meat': ['Lasagna sheets', 'Minced beef', 'Tomato sauce', 'Cheese'],
  'Restaurant, Italian, cheese ravioli with marinara sauce': ['Cheese ravioli', 'Tomato sauce'],
  'Restaurant, Italian, chicken parmesan without pasta': [
    'Chicken breast',
    'Breadcrumbs',
    'Mozzarella',
    'Tomato sauce',
  ],
  'Pasta, cooked, without added salt': ['Pasta'],
  'Falafel, home-prepared': ['Chickpeas', 'Herbs'],
  _hummus: ['Hummus (or chickpeas and tahini)'],
  'Bread, pita, whole-wheat': ['Whole-wheat pita'],
  'Lentils, mature seeds, cooked, boiled, without salt': ['Lentils'],
  _couscous: ['Couscous'],
  'Quinoa, cooked': ['Quinoa'],
  'Apples, raw, with skin': ['Apples'],
  'Peanut Butter, smooth': ['Peanut butter'],
};

/// Shopping list for a plan: ingredient -> the planned foods that need it.
Map<String, Set<String>> groceryList(List<DayMeals> plan) {
  final out = <String, Set<String>>{};
  for (final d in plan) {
    for (final m in d.meals) {
      for (final it in m.items) {
        for (final ing in _ingredients[it.food.name] ?? [it.food.name.split(',').first]) {
          out.putIfAbsent(ing, () => {}).add(it.food.name);
        }
      }
    }
  }
  return Map.fromEntries(out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}
