import 'package:flutter/services.dart' show rootBundle;

import 'indian_foods.g.dart';
import 'micros.dart';

enum FoodSource { katori, ifct, usda, openFoodFacts, usdaOnline, gemini }

String sourceLabel(FoodSource s) => switch (s) {
  FoodSource.katori => 'Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0), recipe estimate',
  FoodSource.ifct => 'Indian Food Composition Tables 2017, ICMR-NIN',
  FoodSource.usda =>
    'USDA FoodData Central (SR Legacy). Food nutrition data from TempoLife (tempolife.app), CC-BY-4.0. '
        'Vitamins and minerals: USDA National Nutrient Database, Release 28 (public domain)',
  FoodSource.openFoodFacts => 'Open Food Facts (ODbL), from the product label. Check it against the pack',
  FoodSource.usdaOnline => 'USDA FoodData Central (public domain), looked up online',
  FoodSource.gemini => 'Google Gemini\'s guess from your photo. Portions are hard to judge from a picture, so check it',
};

/// A food from the built-in library, with values for one serving.
class LibraryFood {
  const LibraryFood(
    this.name,
    this.altName,
    this.serving,
    this.servingG,
    this.kcal,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.fibreG,
    this.sugarG,
    this.source, {
    this.micros = const {},
    this.labelAllergens = const [],
  });
  final String name;

  /// Hindi name, when the source gives one.
  final String altName;
  final String serving;
  final double servingG;
  final int kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double? fibreG;
  final double? sugarG;
  final FoodSource source;

  /// Salt, saturated fat, vitamins and minerals for one serving, by key in micros.dart (empty when unknown).
  /// Built-in Indian foods keep theirs per 100 g in indian_micros.g.dart; use microsPerServing().
  final Map<String, double> micros;

  /// Allergen tags from a product label (Open Food Facts), such as "en:milk". Empty for other sources.
  final List<String> labelAllergens;
}

List<LibraryFood> _world = const [];

/// Indian dishes and foods first, then about 6,000 foods from around the world.
List<LibraryFood> get foodLibrary => [...indianFoods, ..._world];

bool get worldFoodsLoaded => _world.isNotEmpty;

Map<String, LibraryFood>? _index;

/// Looks a food up by its exact name (the first one wins when names repeat).
LibraryFood? foodNamed(String name) {
  final idx = _index ??= {for (final f in foodLibrary.reversed) f.name: f};
  return idx[name];
}

/// Loads the world food list (USDA values per 100 g) from the app's assets.
Future<void> loadWorldFoods() async {
  if (_world.isNotEmpty) return;
  try {
    _world = parseWorldFoods(await rootBundle.loadString('assets/food/world_foods.tsv'));
    _index = null;
  } catch (_) {
    // Search still works with the Indian list if this fails.
  }
}

List<LibraryFood> parseWorldFoods(String tsv) {
  double? d(String s) => s.isEmpty ? null : double.tryParse(s);
  final out = <LibraryFood>[];
  for (final line in tsv.split('\n')) {
    final c = line.split('\t');
    if (c.length < 7 || c[0].isEmpty) continue;
    final kcal = double.tryParse(c[1]);
    if (kcal == null) continue;
    out.add(
      LibraryFood(
        c[0],
        '',
        '100 g',
        100,
        kcal.round(),
        d(c[2]) ?? 0,
        d(c[3]) ?? 0,
        d(c[4]) ?? 0,
        d(c[5]),
        d(c[6]),
        FoodSource.usda,
        micros: {for (var i = 0; i < microKeys.length && 7 + i < c.length; i++) microKeys[i]: ?d(c[7 + i].trim())},
      ),
    );
  }
  return out;
}

/// Case-insensitive search on the name and Hindi name. Every typed word must
/// match. Names that start with the query come first, then shorter names.
/// An empty query lists home-cooked Indian dishes first.
List<LibraryFood> searchFoods(String query, {int limit = 150}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return [
      ...indianFoods.where((f) => f.source == FoodSource.katori && !f.name.contains('(')),
      ...indianFoods.where((f) => f.source == FoodSource.ifct),
    ];
  }
  final words = q.split(RegExp(r'\s+'));
  final hits = <(int, LibraryFood)>[];
  for (final f in foodLibrary) {
    final name = f.name.toLowerCase();
    final hay = '$name ${f.altName.toLowerCase()}';
    if (!words.every(hay.contains)) continue;
    final alt = f.altName.toLowerCase();
    final rank = name.startsWith(q) || alt.startsWith(q)
        ? 0
        : RegExp('(^|[ ,(])${RegExp.escape(words.first)}').hasMatch(name)
        ? 1
        : 2;
    // Dishes people log most often (the Indian list) win ties over raw ingredients.
    hits.add((rank * 2 + (f.source == FoodSource.usda ? 1 : 0), f));
  }
  hits.sort((a, b) {
    final r = a.$1.compareTo(b.$1);
    return r != 0 ? r : a.$2.name.length.compareTo(b.$2.name.length);
  });
  return [for (final h in hits.take(limit)) h.$2];
}

/// The search to run for a dish name guessed from a photo. Uses the whole name if the food list has it. Otherwise
/// falls back to a common dish word in the name ("Sailor sandwich" -> "sandwich"), then a main ingredient
/// ("Muamba chicken" -> "chicken"). Empty if neither is found, so the person searches themselves rather than being
/// shown an unrelated food.
String bestQueryFor(String dish) {
  final full = dish.trim();
  if (full.isEmpty) return '';
  if (searchFoods(full, limit: 1).isNotEmpty) return full;
  final words = full.toLowerCase().split(RegExp(r"[\s,()'-]+")).reversed.toList();
  for (final tier in [_dishWords, _ingredientWords]) {
    for (final w in words) {
      if (tier.contains(w) && searchFoods(w, limit: 1).isNotEmpty) return w;
    }
  }
  return '';
}

const _dishWords = {
  'soup',
  'stew',
  'curry',
  'pie',
  'cake',
  'cookie',
  'cookies',
  'bread',
  'rice',
  'noodles',
  'noodle',
  'pasta',
  'spaghetti',
  'macaroni',
  'lasagna',
  'risotto',
  'salad',
  'sandwich',
  'burger',
  'hamburger',
  'pizza',
  'taco',
  'tacos',
  'burrito',
  'dumpling',
  'dumplings',
  'pancake',
  'pancakes',
  'waffle',
  'waffles',
  'omelette',
  'omelet',
  'fries',
  'chips',
  'pudding',
  'custard',
  'tart',
  'porridge',
  'oatmeal',
  'grits',
  'cutlet',
  'kebab',
  'wrap',
  'bun',
  'biscuit',
  'biscuits',
  'muffin',
  'donut',
  'doughnut',
  'tortilla',
  'quesadilla',
  'enchilada',
  'enchiladas',
  'ramen',
  'samosa',
  'paratha',
  'roti',
  'naan',
  'idli',
  'dosa',
  'chapati',
  'halwa',
  'kheer',
  'ladoo',
  'biryani',
  'pulao',
  'dal',
  'chili',
  'casserole',
  'meatballs',
  'meatball',
  'steak',
  'sausage',
  'sausages',
  'fritter',
  'fritters',
  'crepe',
  'crepes',
  'brownie',
  'cheesecake',
  'ice cream',
  'yogurt',
  'smoothie',
  'toast',
  'bagel',
  'croissant',
  'pretzel',
  'nachos',
  'hotdog',
  'roll',
  'rolls',
};
const _ingredientWords = {
  'chicken',
  'beef',
  'pork',
  'lamb',
  'mutton',
  'goat',
  'duck',
  'turkey',
  'fish',
  'shrimp',
  'prawn',
  'prawns',
  'salmon',
  'tuna',
  'cod',
  'crab',
  'lobster',
  'squid',
  'octopus',
  'clams',
  'mussels',
  'oysters',
  'tofu',
  'egg',
  'eggs',
  'beans',
  'bean',
  'lentil',
  'lentils',
  'chickpea',
  'chickpeas',
  'potato',
  'potatoes',
  'eggplant',
  'cabbage',
  'mushroom',
  'mushrooms',
  'spinach',
  'cheese',
  'paneer',
  'ham',
  'bacon',
  'corn',
  'banana',
  'mango',
  'apple',
  'coconut',
  'peanut',
  'chocolate',
  'pumpkin',
  'carrot',
  'tomato',
  'okra',
  'cauliflower',
  'peas',
  'avocado',
  'strawberry',
  'lemon',
};

/// Reads an Open Food Facts product response into a food, per serving when the
/// pack gives a serving size, otherwise per 100 g. Null if it lacks calories.
LibraryFood? foodFromOpenFoodFacts(Map<String, dynamic> json) {
  if (json['status'] != 1 || json['product'] is! Map) return null;
  final p = json['product'] as Map;
  final n = (p['nutriments'] as Map?) ?? const {};
  double? v(String k) => switch (n[k]) {
    final num x => x.toDouble(),
    final String x => double.tryParse(x),
    _ => null,
  };
  var kcal100 = v('energy-kcal_100g');
  final kj = v('energy-kj_100g') ?? v('energy_100g');
  if (kcal100 == null && kj != null) kcal100 = kj / 4.184;
  if (kcal100 == null) return null;
  final name = [
    (p['product_name'] as String?)?.trim(),
    (p['brands'] as String?)?.split(',').first.trim(),
  ].where((x) => x != null && x.isNotEmpty).join(' · ');
  final servingG = switch (p['serving_quantity']) {
    final num x when x > 0 && x < 2000 => x.toDouble(),
    final String x => double.tryParse(x),
    _ => null,
  };
  final g = servingG ?? 100;
  final f = g / 100;
  double r(double? x) => ((x ?? 0) * f * 10).round() / 10;
  return LibraryFood(
    name.isEmpty ? 'Packaged food' : name,
    '',
    servingG == null ? '100 g' : (p['serving_size'] as String?) ?? '${g.round()} g',
    g,
    (kcal100 * f).round(),
    r(v('proteins_100g')),
    r(v('carbohydrates_100g')),
    r(v('fat_100g')),
    v('fiber_100g') == null ? null : r(v('fiber_100g')),
    v('sugars_100g') == null ? null : r(v('sugars_100g')),
    FoodSource.openFoodFacts,
    micros: {
      // Open Food Facts stores these in grams per 100 g.
      for (final (key, off, scale) in const [
        ('sodium', 'sodium_100g', 1000.0),
        ('satFat', 'saturated-fat_100g', 1.0),
        ('potassium', 'potassium_100g', 1000.0),
        ('calcium', 'calcium_100g', 1000.0),
        ('iron', 'iron_100g', 1000.0),
        ('magnesium', 'magnesium_100g', 1000.0),
        ('zinc', 'zinc_100g', 1000.0),
        ('vitC', 'vitamin-c_100g', 1000.0),
        ('vitD', 'vitamin-d_100g', 1e6),
        ('vitB12', 'vitamin-b12_100g', 1e6),
        ('folate', 'vitamin-b9_100g', 1e6),
        ('vitA', 'vitamin-a_100g', 1e6),
      ])
        if (v(off) case final x? when x >= 0) key: x * scale * f,
    },
    labelAllergens: [
      for (final k in const ['allergens_tags', 'traces_tags'])
        for (final t in (p[k] as List?) ?? const []) '$t',
    ],
  );
}
