// Allergy filter: flags foods whose NAME suggests a common allergen. It can't see hidden ingredients, so the app
// always says to read the label and follow your own allergy plan. Packaged foods scanned by barcode also use the
// allergen list on the product (Open Food Facts).

enum Allergen { milk, egg, peanut, treeNut, soy, gluten, fish, shellfish, sesame }

String allergenLabel(Allergen a) => switch (a) {
  Allergen.milk => 'Milk',
  Allergen.egg => 'Egg',
  Allergen.peanut => 'Peanut',
  Allergen.treeNut => 'Tree nuts',
  Allergen.soy => 'Soy',
  Allergen.gluten => 'Wheat and gluten',
  Allergen.fish => 'Fish',
  Allergen.shellfish => 'Shellfish',
  Allergen.sesame => 'Sesame',
};

/// Words in food names (English and common Indian dish names) that point to each allergen.
const allergenWords = <Allergen, List<String>>{
  Allergen.milk: [
    'milk',
    'cheese',
    'butter',
    'cream',
    'yogurt',
    'yoghurt',
    'curd',
    'paneer',
    'ghee',
    'whey',
    'dahi',
    'lassi',
    'raita',
    'kheer',
    'khoa',
    'khoya',
    'chai',
    'latte',
    'cappuccino',
    'custard',
    'kulfi',
    'rasgulla',
    'gulab jamun',
    'malai',
    'rabri',
    'shrikhand',
    'kadhi',
    'korma',
    'makhani',
    'naan',
    'milkshake',
    'smoothie',
    'pudding',
    'chocolate',
    'casein',
    'ice cream',
    'buttermilk',
    'chhena',
    'sandesh',
    'barfi',
    'burfi',
    'peda',
  ],
  Allergen.egg: ['egg', 'omelet', 'omelette', 'mayonnaise', 'mayo', 'meringue', 'frittata', 'quiche', 'french toast'],
  Allergen.peanut: ['peanut', 'groundnut', 'moongphali', 'chikki', 'satay', 'poha'],
  Allergen.treeNut: [
    'almond',
    'cashew',
    'kaju',
    'badam',
    'walnut',
    'akhrot',
    'pistachio',
    'pista',
    'hazelnut',
    'pecan',
    'macadamia',
    'brazil nut',
    'praline',
    'marzipan',
    'pesto',
    'korma',
    'nut',
  ],
  Allergen.soy: ['soy', 'soya', 'tofu', 'edamame', 'tempeh', 'miso'],
  Allergen.gluten: [
    'wheat',
    'bread',
    'roti',
    'chapati',
    'chapatti',
    'naan',
    'paratha',
    'puri',
    'poori',
    'pasta',
    'spaghetti',
    'macaroni',
    'noodle',
    'couscous',
    'barley',
    'rye',
    'semolina',
    'suji',
    'sooji',
    'rava',
    'upma',
    'maida',
    'biscuit',
    'cracker',
    'cake',
    'cookie',
    'muffin',
    'pizza',
    'bulgur',
    'seitan',
    'samosa',
    'kachori',
    'bhatura',
    'dalia',
    'pancake',
    'waffle',
    'bagel',
    'croissant',
    'pretzel',
    'tortilla, flour',
    'flour',
    'oat',
    'cereal',
    'beer',
    'breaded',
    'burger',
    'sandwich',
    'pie',
    'pastry',
    'dumpling',
    'momo',
    'farro',
    'spelt',
  ],
  Allergen.fish: [
    'fish',
    'salmon',
    'tuna',
    'cod',
    'sardine',
    'mackerel',
    'trout',
    'tilapia',
    'anchov',
    'haddock',
    'pollock',
    'herring',
    'halibut',
    'pomfret',
    'rohu',
    'hilsa',
    'bass',
    'catfish',
    'fish sauce',
    'machli',
    'surimi',
  ],
  Allergen.shellfish: [
    'shrimp',
    'prawn',
    'crab',
    'lobster',
    'crayfish',
    'clam',
    'mussel',
    'oyster',
    'scallop',
    'squid',
    'octopus',
    'calamari',
    'jhinga',
    'crustacean',
    'mollus',
  ],
  Allergen.sesame: ['sesame', 'tahini', 'til', 'hummus', 'halva', 'gingelly'],
};

/// Open Food Facts allergen tags for each allergen.
const offAllergenTags = <Allergen, List<String>>{
  Allergen.milk: ['en:milk'],
  Allergen.egg: ['en:eggs'],
  Allergen.peanut: ['en:peanuts'],
  Allergen.treeNut: ['en:nuts'],
  Allergen.soy: ['en:soybeans'],
  Allergen.gluten: ['en:gluten'],
  Allergen.fish: ['en:fish'],
  Allergen.shellfish: ['en:crustaceans', 'en:molluscs'],
  Allergen.sesame: ['en:sesame-seeds'],
};

/// Words that look like an allergen word but aren't one ("coconut" is not a tree nut for most allergy plans,
/// "butternut" squash and "nutmeg" have no nuts, "peanut" is its own allergen, "cream of tartar" has no milk).
const _notAllergen = <Allergen, List<String>>{
  Allergen.treeNut: ['coconut', 'butternut', 'nutmeg', 'peanut', 'groundnut', 'nutrition', 'doughnut', 'donut'],
  Allergen.milk: [
    'coconut milk',
    'almond milk',
    'soy milk',
    'soymilk',
    'oat milk',
    'rice milk',
    'cream of tartar',
    'peanut butter',
    'cocoa butter',
    'apple butter',
    'butternut',
    'butter bean',
  ],
  Allergen.gluten: [
    'buckwheat',
    'gluten-free',
    'gluten free',
    'rice flour',
    'corn flour',
    'cornflour',
    'potato flour',
    'cauliflower',
    'flourless',
  ],
  Allergen.sesame: ['tilapia', 'tilsit', 'til '],
  Allergen.egg: ['eggplant', 'eggfruit'],
};

bool _hasWord(String hay, String w) => RegExp('(^|[^a-z])${RegExp.escape(w)}').hasMatch(hay);

/// Allergens a food's name suggests, plus any [tags] from a product label.
Set<Allergen> allergensIn(String name, {Iterable<String> tags = const []}) {
  final hay = name.toLowerCase();
  final out = <Allergen>{};
  for (final MapEntry(key: a, value: words) in allergenWords.entries) {
    var h = hay;
    for (final not in _notAllergen[a] ?? const <String>[]) {
      h = h.replaceAll(not, ' ');
    }
    if (words.any((w) => _hasWord(h, w))) out.add(a);
  }
  for (final MapEntry(key: a, value: t) in offAllergenTags.entries) {
    if (tags.any(t.contains)) out.add(a);
  }
  return out;
}

/// The allergens in [food] that the person avoids.
Set<Allergen> clashes(String name, Set<Allergen> avoid, {Iterable<String> tags = const []}) =>
    avoid.isEmpty ? const {} : allergensIn(name, tags: tags).intersection(avoid);

const allergyNote =
    'The app checks food names (and packet labels when you scan a barcode). It can miss hidden ingredients, so '
    'always read the label and follow your own allergy plan.';
