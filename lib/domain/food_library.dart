import 'indian_foods.g.dart';

enum FoodSource { katori, ifct, openFoodFacts }

String sourceLabel(FoodSource s) => switch (s) {
  FoodSource.katori => 'Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0), recipe estimate',
  FoodSource.ifct => 'Indian Food Composition Tables 2017, ICMR-NIN',
  FoodSource.openFoodFacts => 'Open Food Facts (ODbL), from the product label. Check it against the pack',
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
    this.source,
  );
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
}

List<LibraryFood> get foodLibrary => indianFoods;

/// Case-insensitive search on the name and Hindi name. Names that start with
/// the query come first; an empty query lists home-cooked dishes first.
List<LibraryFood> searchFoods(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return [
      ...foodLibrary.where((f) => f.source == FoodSource.katori && !f.name.contains('(')),
      ...foodLibrary.where((f) => f.source == FoodSource.ifct),
    ];
  }
  final words = q.split(RegExp(r'\s+'));
  bool matches(LibraryFood f) {
    final hay = '${f.name} ${f.altName}'.toLowerCase();
    return words.every(hay.contains);
  }

  final hits = foodLibrary.where(matches).toList();
  int rank(LibraryFood f) => f.name.toLowerCase().startsWith(q)
      ? 0
      : f.altName.toLowerCase().startsWith(q)
      ? 1
      : 2;
  hits.sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    final s = a.source.index.compareTo(b.source.index);
    return s != 0 ? s : a.name.length.compareTo(b.name.length);
  });
  return hits;
}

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
  );
}
