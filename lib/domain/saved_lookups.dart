import 'food_library.dart';

/// Foods found online (barcode or USDA search) that the person logged, kept on the phone so they still work
/// without internet: they show up in the normal food search, and a barcode scanned before is found offline.
/// Only the food's name and numbers are kept, newest first, at most [savedLookupsMax].
const savedLookupsMax = 150;
const savedLookupsKey = 'savedLookups';

Map<String, dynamic> libraryFoodToJson(LibraryFood f) => {
  'name': f.name,
  'alt': f.altName,
  'serving': f.serving,
  'servingG': f.servingG,
  'kcal': f.kcal,
  'p': f.proteinG,
  'c': f.carbsG,
  'f': f.fatG,
  if (f.fibreG != null) 'fibre': f.fibreG,
  if (f.sugarG != null) 'sugar': f.sugarG,
  'source': f.source.name,
  if (f.micros.isNotEmpty) 'micros': f.micros,
  if (f.labelAllergens.isNotEmpty) 'allergens': f.labelAllergens,
};

LibraryFood? libraryFoodFromJson(Object? j) {
  if (j is! Map) return null;
  final name = j['name'], kcal = j['kcal'];
  if (name is! String || kcal is! num) return null;
  double d(Object? v) => v is num ? v.toDouble() : 0;
  return LibraryFood(
    name,
    j['alt'] is String ? j['alt'] as String : '',
    j['serving'] is String ? j['serving'] as String : '100 g',
    d(j['servingG']),
    kcal.round(),
    d(j['p']),
    d(j['c']),
    d(j['f']),
    j['fibre'] is num ? d(j['fibre']) : null,
    j['sugar'] is num ? d(j['sugar']) : null,
    FoodSource.values.firstWhere((s) => s.name == j['source'], orElse: () => FoodSource.usdaOnline),
    micros: {
      for (final e in ((j['micros'] as Map?) ?? const {}).entries)
        if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    },
    labelAllergens: [for (final a in (j['allergens'] as List?) ?? const []) '$a'],
  );
}

/// One saved food and, for packaged food, its barcode.
typedef SavedLookup = ({String? barcode, LibraryFood food});

List<SavedLookup> savedLookupsFrom(Object? raw) => [
  for (final j in (raw is List ? raw : const []))
    if (j is Map)
      if (libraryFoodFromJson(j['food']) case final f?)
        (barcode: j['barcode'] is String ? j['barcode'] as String : null, food: f),
];

List<Map<String, dynamic>> savedLookupsToJson(List<SavedLookup> l) => [
  for (final s in l) {'barcode': ?s.barcode, 'food': libraryFoodToJson(s.food)},
];

/// Adds [food] at the front, replacing an older copy (same barcode, or same name and source).
List<SavedLookup> rememberLookup(List<SavedLookup> list, LibraryFood food, {String? barcode}) => [
  (barcode: barcode, food: food),
  for (final s in list)
    if (!(barcode != null && s.barcode == barcode) && !(s.food.name == food.name && s.food.source == food.source)) s,
].take(savedLookupsMax).toList();

LibraryFood? savedForBarcode(List<SavedLookup> list, String code) {
  for (final s in list) {
    if (s.barcode == code) return s.food;
  }
  return null;
}

/// Saved foods whose name contains every word of [query].
List<LibraryFood> searchSaved(List<SavedLookup> list, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  return [
    for (final s in list)
      if (words.every((w) => '${s.food.name} ${s.food.altName}'.toLowerCase().contains(w))) s.food,
  ];
}
