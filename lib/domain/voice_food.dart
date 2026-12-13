import 'food_library.dart';

// Turns a spoken sentence like "two eggs and a bowl of dal for breakfast" into food guesses. Speech is recognised
// on the phone; this only splits the words and matches them to the food list. The person checks every item.

class SpokenFood {
  const SpokenFood({required this.words, required this.count, this.grams, this.unit});

  /// The food words as heard ("eggs", "dal").
  final String words;

  /// How many (servings, pieces, cups...). 1 when no number was said.
  final double count;

  /// Grams, when the person said a weight ("200 grams of rice").
  final double? grams;
  final String? unit;
}

class SpokenMeal {
  const SpokenMeal(this.items, this.meal);
  final List<SpokenFood> items;

  /// 'Breakfast', 'Lunch', 'Dinner', 'Snack' when said, else null.
  final String? meal;
}

const _numbers = {
  'a': 1.0,
  'an': 1.0,
  'one': 1.0,
  'half': 0.5,
  'half a': 0.5,
  'two': 2.0,
  'three': 3.0,
  'four': 4.0,
  'five': 5.0,
  'six': 6.0,
  'seven': 7.0,
  'eight': 8.0,
  'nine': 9.0,
  'ten': 10.0,
  'a couple of': 2.0,
  'couple of': 2.0,
  'some': 1.0,
};

const _units = [
  'grams',
  'gram',
  'g',
  'cups',
  'cup',
  'bowls',
  'bowl',
  'katori',
  'katoris',
  'slices',
  'slice',
  'pieces',
  'piece',
  'glasses',
  'glass',
  'plates',
  'plate',
  'spoons',
  'spoon',
  'tablespoons',
  'tablespoon',
  'teaspoons',
  'teaspoon',
  'handful',
  'handfuls',
  'scoops',
  'scoop',
];

/// Rough grams for one of a unit, for foods listed per 100 g. Shown to the person to check.
const unitGrams = {
  'cup': 200.0,
  'bowl': 250.0,
  'katori': 150.0,
  'slice': 30.0,
  'piece': 50.0,
  'glass': 250.0,
  'plate': 300.0,
  'spoon': 15.0,
  'tablespoon': 15.0,
  'teaspoon': 5.0,
  'handful': 30.0,
  'scoop': 30.0,
};

String _singular(String u) => switch (u) {
  'g' || 'gram' || 'grams' => 'g',
  final x when x.endsWith('es') && (x == 'glasses') => 'glass',
  final x when x.endsWith('s') && x != 'katoris' => x.substring(0, x.length - 1),
  'katoris' => 'katori',
  final x => x,
};

SpokenMeal parseSpokenFood(String said) {
  var s = said.toLowerCase().replaceAll(RegExp(r'[.!?]'), ' ').trim();
  String? meal;
  for (final (word, m) in const [
    ('breakfast', 'Breakfast'),
    ('lunch', 'Lunch'),
    ('dinner', 'Dinner'),
    ('supper', 'Dinner'),
    ('snack', 'Snack'),
  ]) {
    if (s.contains(word)) {
      meal = m;
      s = s.replaceAll(RegExp('\\b(for|at|with|as|my)?\\s*$word\\b'), ' ');
    }
  }
  s = s.replaceAll(RegExp(r'^\s*(i (had|ate|drank)|i have had|i just had|log|add)\b'), ' ');
  final parts = s
      .split(RegExp(r',|\band\b|\bwith\b|\bplus\b|\balso\b'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty);
  final out = <SpokenFood>[];
  for (var p in parts) {
    var count = 1.0;
    double? grams;
    String? unit;
    final num = RegExp(r'^(\d+(?:\.\d+)?)\s*').firstMatch(p);
    if (num != null) {
      count = double.parse(num.group(1)!);
      p = p.substring(num.end);
    } else {
      for (final w in (_numbers.keys.toList()..sort((a, b) => b.length.compareTo(a.length)))) {
        if (p == w || p.startsWith('$w ')) {
          count = _numbers[w]!;
          p = p.substring(w.length).trim();
          break;
        }
      }
    }
    for (final u in _units) {
      final m = RegExp('^$u\\b\\s*(of\\s+)?').firstMatch(p);
      if (m != null) {
        unit = _singular(u);
        p = p.substring(m.end);
        if (unit == 'g') {
          grams = count;
          count = 1;
        }
        break;
      }
    }
    p = p.replaceAll(RegExp(r'^(of|some|the)\s+'), '').trim();
    if (p.isEmpty) continue;
    out.add(SpokenFood(words: p, count: count, grams: grams, unit: unit));
  }
  return SpokenMeal(out, meal);
}

/// Best food list match for spoken words: tries the words as said, then without a plural "s".
LibraryFood? bestMatch(String words, List<LibraryFood> Function(String) search) {
  for (final q in {words, words.replaceAll(RegExp(r's\b'), ''), words.split(' ').last}) {
    final hits = search(q);
    if (hits.isNotEmpty) return hits.first;
  }
  return null;
}

/// How many of the food's servings the spoken amount is (for per-100 g foods, uses grams or unit estimates).
double servingsFor(SpokenFood s, LibraryFood f) {
  if (f.serving == '100 g') {
    final g = s.grams ?? (s.unit != null ? (unitGrams[s.unit] ?? 100) * s.count : 100 * s.count);
    return g / 100;
  }
  return s.count;
}
