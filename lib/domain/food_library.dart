import 'indian_foods.g.dart';

enum FoodSource { katori, ifct }

String sourceLabel(FoodSource s) => switch (s) {
  FoodSource.katori => 'Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0), recipe estimate',
  FoodSource.ifct => 'Indian Food Composition Tables 2017, ICMR-NIN',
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
