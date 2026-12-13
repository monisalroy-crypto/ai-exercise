import 'food_library.dart';
import 'indian_micros.g.dart';

/// Salt, saturated fat, vitamins and minerals. Keys are stored in food entries; the order matches the extra
/// columns of assets/food/world_foods.tsv and lib/domain/indian_micros.g.dart.
const microKeys = [
  'satFat',
  'sodium',
  'potassium',
  'calcium',
  'iron',
  'magnesium',
  'zinc',
  'vitC',
  'vitD',
  'vitB12',
  'folate',
  'vitA',
];

class Nutrient {
  const Nutrient(this.key, this.label, this.unit, this.daily, {this.limit = false});
  final String key;
  final String label;
  final String unit;

  /// US Daily Value for adults and children 4 and over (FDA, 2020 labels). A rough guide only.
  final double daily;

  /// True for things to keep under (salt, saturated fat), false for things to aim for.
  final bool limit;
}

const nutrients = <Nutrient>[
  Nutrient('sodium', 'Salt (as sodium)', 'mg', 2300, limit: true),
  Nutrient('satFat', 'Saturated fat', 'g', 20, limit: true),
  Nutrient('potassium', 'Potassium', 'mg', 4700),
  Nutrient('calcium', 'Calcium', 'mg', 1300),
  Nutrient('iron', 'Iron', 'mg', 18),
  Nutrient('magnesium', 'Magnesium', 'mg', 420),
  Nutrient('zinc', 'Zinc', 'mg', 11),
  Nutrient('vitC', 'Vitamin C', 'mg', 90),
  Nutrient('vitD', 'Vitamin D', 'mcg', 20),
  Nutrient('vitB12', 'Vitamin B12', 'mcg', 2.4),
  Nutrient('folate', 'Folate', 'mcg', 400),
  Nutrient('vitA', 'Vitamin A', 'mcg', 900),
];

Nutrient? nutrientByKey(String k) => nutrients.where((n) => n.key == k).firstOrNull;

/// Grams of salt from milligrams of sodium (salt is about 40% sodium).
double saltGramsFromSodium(double mg) => mg * 2.5 / 1000;

/// Values per serving of a library food, or empty when the source has none.
Map<String, double> microsPerServing(LibraryFood f) {
  final per100 = f.micros.isNotEmpty ? f.micros : microsFromList(indianMicros[f.name]);
  if (per100.isEmpty) return const {};
  if (f.micros.isNotEmpty) return per100; // world foods are already per serving (100 g)
  final scale = f.servingG / 100;
  return {for (final e in per100.entries) e.key: e.value * scale};
}

Map<String, double> microsFromList(List<double?>? values) {
  if (values == null) return const {};
  return {for (var i = 0; i < microKeys.length && i < values.length; i++) microKeys[i]: ?values[i]};
}

/// Day totals: each nutrient's total and how many of the day's foods had a value for it.
class MicroTotals {
  MicroTotals(this.totals, this.counted, this.foods);
  final Map<String, double> totals;
  final Map<String, int> counted;
  final int foods;

  /// Share of the daily guide, 0..n (1 = 100%).
  double share(Nutrient n) => (totals[n.key] ?? 0) / n.daily;

  /// True when fewer than half the foods had data for this nutrient, so the total is likely too low.
  bool partial(Nutrient n) => foods > 0 && (counted[n.key] ?? 0) * 2 < foods;
}

MicroTotals microTotals(Iterable<Map<String, double>> perFood) {
  final totals = <String, double>{};
  final counted = <String, int>{};
  var foods = 0;
  for (final m in perFood) {
    foods++;
    for (final e in m.entries) {
      totals[e.key] = (totals[e.key] ?? 0) + e.value;
      counted[e.key] = (counted[e.key] ?? 0) + 1;
    }
  }
  return MicroTotals(totals, counted, foods);
}

/// "1,200 mg" style text.
String microAmount(double v, String unit) {
  final r = v >= 100 ? v.round().toString() : (v >= 10 ? v.toStringAsFixed(0) : v.toStringAsFixed(1));
  return '$r $unit';
}
