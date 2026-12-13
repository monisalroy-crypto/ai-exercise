// Reads numbers from the text of a nutrition label photo (text found on the phone by ML Kit). Labels differ a lot,
// so the result is always shown in a form the person checks and fixes before saving.

class LabelValues {
  const LabelValues({
    this.kcal,
    this.proteinG,
    this.carbsG,
    this.fatG,
    this.satFatG,
    this.fibreG,
    this.sugarG,
    this.sodiumMg,
    this.servingG,
    this.per100g = false,
  });

  final double? kcal;
  final double? proteinG;
  final double? carbsG;
  final double? fatG;
  final double? satFatG;
  final double? fibreG;
  final double? sugarG;
  final double? sodiumMg;

  /// Serving size in grams or ml, when the label states it.
  final double? servingG;

  /// True when the numbers read are per 100 g (or 100 ml), not per serving.
  final bool per100g;

  /// How many of the main values were found (calories, protein, carbs, fat).
  int get found => [kcal, proteinG, carbsG, fatG].where((v) => v != null).length;
}

final _num = RegExp(r'(\d+(?:[.,]\d+)?)');

double? _first(String s) {
  final m = _num.firstMatch(s);
  return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
}

/// Reads a label's text. Takes the first number after each nutrient name on the same line (or the next line when
/// the line has none). Energy: kcal when given, otherwise kJ / 4.184. Salt is turned into sodium (salt / 2.5).
LabelValues readLabel(String text) {
  final lines = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  final lower = [for (final l in lines) l.toLowerCase()];

  double? after(List<String> names, {List<String> not = const []}) {
    for (var i = 0; i < lower.length; i++) {
      final l = lower[i];
      for (final n in names) {
        final at = l.indexOf(n);
        if (at < 0 || not.any(l.contains)) continue;
        final rest = l.substring(at + n.length);
        final v =
            _first(rest) ??
            (i + 1 < lower.length && _first(lower[i + 1]) != null && !_hasName(lower[i + 1])
                ? _first(lower[i + 1])
                : null);
        if (v != null) return v;
      }
    }
    return null;
  }

  double? kcal;
  for (final l in lower) {
    final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*kcal').firstMatch(l);
    if (m != null) {
      kcal = double.tryParse(m.group(1)!.replaceAll(',', '.'));
      break;
    }
  }
  kcal ??= after(['calories', 'energy'], not: ['kj', 'from fat']);
  if (kcal == null) {
    for (final l in lower) {
      final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*kj').firstMatch(l);
      if (m != null) {
        final kj = double.tryParse(m.group(1)!.replaceAll(',', '.'));
        if (kj != null) kcal = (kj / 4.184).roundToDouble();
        break;
      }
    }
  }
  final sodium = after(['sodium']);
  final salt = after(['salt']);
  double? sodiumMg;
  if (sodium != null) {
    final line = lower.firstWhere((l) => l.contains('sodium'));
    sodiumMg = RegExp(r'\d\s*g\b').hasMatch(line) && !line.contains('mg') ? sodium * 1000 : sodium;
  } else if (salt != null) {
    sodiumMg = salt / 2.5 * 1000;
  }
  final whole = lower.join(' ');
  final per100 = RegExp(r'per\s*100\s*(g|ml)|100\s*(g|ml)').hasMatch(whole) && !whole.contains('per serving');
  double? serving;
  final sm =
      RegExp(r'serving size[^\d]*(\d+(?:[.,]\d+)?)\s*(g|ml)').firstMatch(whole) ??
      RegExp(r'\((\d+(?:[.,]\d+)?)\s*(g|ml)\)').firstMatch(whole);
  if (sm != null) serving = double.tryParse(sm.group(1)!.replaceAll(',', '.'));

  return LabelValues(
    kcal: kcal,
    proteinG: after(['protein']),
    carbsG: after(['total carbohydrate', 'carbohydrate', 'carbs'], not: ['of which']),
    fatG: after(['total fat', 'fat'], not: ['saturated', 'trans', 'sat.', 'mono', 'poly']),
    satFatG: after(['saturated fat', 'saturates', 'saturated']),
    fibreG: after(['dietary fiber', 'dietary fibre', 'fibre', 'fiber']),
    sugarG: after(['total sugars', 'sugars', 'sugar'], not: ['added']),
    sodiumMg: sodiumMg,
    servingG: serving,
    per100g: per100,
  );
}

const _names = ['energy', 'calorie', 'protein', 'carbohydrate', 'fat', 'sugar', 'fibre', 'fiber', 'salt', 'sodium'];

bool _hasName(String l) => _names.any(l.contains);
