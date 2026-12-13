import 'dart:io';

import 'package:ai_exercise/domain/allergens.dart';
import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/label_reader.dart';
import 'package:ai_exercise/domain/meal_plan.dart';
import 'package:ai_exercise/domain/micros.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/nutrition.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/voice_food.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('vitamins, minerals and salt', () {
    final world = parseWorldFoods(File('assets/food/world_foods.tsv').readAsStringSync());
    test('most world foods have sodium, and values look right', () {
      final withSodium = world.where((f) => f.micros.containsKey('sodium')).length;
      expect(withSodium / world.length, greaterThan(0.85));
      final oj = world.firstWhere((f) => f.name == 'Orange juice, raw');
      expect(oj.micros['vitC'], inInclusiveRange(40, 60));
      final milk = world.firstWhere((f) => f.name.startsWith('Milk, whole, 3.25%'));
      expect(milk.micros['calcium'], inInclusiveRange(100, 130));
    });
    test('Indian foods from IFCT have values per serving', () {
      final f =
          foodNamed('Milk, whole, Cow') ??
          const LibraryFood('Milk, whole, Cow', '', '100 g', 100, 72, 3, 4, 4, null, null, FoodSource.ifct);
      final m = microsPerServing(f);
      expect(m['calcium'], inInclusiveRange(100, 140));
      expect(m.containsKey('vitB12'), isFalse);
    });
    test('day totals note when many foods have no data', () {
      final t = microTotals([
        {'sodium': 500.0},
        const {},
        const {},
      ]);
      final sodium = nutrientByKey('sodium')!;
      expect(t.totals['sodium'], 500);
      expect(t.partial(sodium), isTrue);
      expect(saltGramsFromSodium(2300), closeTo(5.75, 0.01));
    });
    test('Open Food Facts nutrients and allergens are read', () {
      final f = foodFromOpenFoodFacts({
        'status': 1,
        'product': {
          'product_name': 'Crackers',
          'serving_quantity': 30,
          'nutriments': {'energy-kcal_100g': 450, 'sodium_100g': 0.8, 'saturated-fat_100g': 5},
          'allergens_tags': ['en:gluten'],
          'traces_tags': ['en:sesame-seeds'],
        },
      })!;
      expect(f.micros['sodium'], closeTo(240, 0.1));
      expect(f.micros['satFat'], closeTo(1.5, 0.01));
      expect(clashes(f.name, {Allergen.gluten, Allergen.sesame}, tags: f.labelAllergens), {
        Allergen.gluten,
        Allergen.sesame,
      });
    });
  });

  group('allergens', () {
    test('names point to allergens, without common false alarms', () {
      expect(allergensIn('Paneer tikka'), contains(Allergen.milk));
      expect(allergensIn('Butter chicken'), contains(Allergen.milk));
      expect(allergensIn('Peanut butter'), {Allergen.peanut});
      expect(allergensIn('Coconut milk'), isEmpty);
      expect(allergensIn('Squash, winter, butternut'), isEmpty);
      expect(allergensIn('Fish, tilapia, cooked'), {Allergen.fish});
      expect(allergensIn('Eggplant, raw'), isEmpty);
      expect(allergensIn('Roti'), {Allergen.gluten});
      expect(allergensIn('Buckwheat groats'), isEmpty);
      expect(allergensIn('Hummus, home prepared'), contains(Allergen.sesame));
      expect(allergensIn('Shrimp, cooked'), {Allergen.shellfish});
    });
    test('meal plan leaves out meals with avoided allergens', () {
      final plan = weekPlan(
        start: DateTime(2026, 12, 14),
        calories: 2000,
        proteinG: 80,
        diet: Diet.vegetarian,
        avoid: {Allergen.milk},
      );
      for (final d in plan) {
        for (final m in d.meals) {
          for (final i in m.items) {
            expect(allergensIn(i.food.name), isNot(contains(Allergen.milk)), reason: i.food.name);
          }
        }
      }
    });
  });

  group('nutrition label', () {
    test('reads a UK-style per 100 g label with kJ, kcal and salt', () {
      final v = readLabel('''
Nutrition
Typical values per 100g
Energy 1046kJ / 250kcal
Fat 9.0g
of which saturates 3.1g
Carbohydrate 30g
of which sugars 4.2g
Fibre 2.5g
Protein 11g
Salt 1.2g''');
      expect(v.kcal, 250);
      expect(v.fatG, 9);
      expect(v.satFatG, 3.1);
      expect(v.carbsG, 30);
      expect(v.sugarG, 4.2);
      expect(v.fibreG, 2.5);
      expect(v.proteinG, 11);
      expect(v.sodiumMg, closeTo(480, 1));
      expect(v.per100g, isTrue);
      expect(v.found, 4);
    });
    test('reads a US-style per serving label', () {
      final v = readLabel('''
Nutrition Facts
Serving size 1 cup (228g)
Calories 250
Total Fat 12g
Saturated Fat 3g
Sodium 470mg
Total Carbohydrate 31g
Dietary Fiber 0g
Total Sugars 5g
Includes 2g Added Sugars
Protein 5g''');
      expect(v.kcal, 250);
      expect(v.fatG, 12);
      expect(v.sodiumMg, 470);
      expect(v.carbsG, 31);
      expect(v.sugarG, 5);
      expect(v.servingG, 228);
      expect(v.per100g, isFalse);
    });
  });

  group('voice', () {
    test('splits foods, numbers, units and the meal', () {
      final m = parseSpokenFood('I had two rotis, a bowl of dal and 200 grams of rice for dinner');
      expect(m.meal, 'Dinner');
      expect([for (final f in m.items) f.words], ['rotis', 'dal', 'rice']);
      expect(m.items[0].count, 2);
      expect(m.items[1].unit, 'bowl');
      expect(m.items[2].grams, 200);
    });
    test('portion for a per-100 g food uses grams or unit guesses', () {
      const rice = LibraryFood('Rice, white, cooked', '', '100 g', 100, 130, 2.7, 28, 0.3, 0.4, 0, FoodSource.usda);
      expect(servingsFor(const SpokenFood(words: 'rice', count: 1, grams: 200), rice), 2);
      expect(servingsFor(const SpokenFood(words: 'rice', count: 1, unit: 'bowl'), rice), 2.5);
    });
  });

  group('calorie target from weight trend', () {
    final p = Profile(
      id: 'p',
      name: 'T',
      age: 40,
      sex: Sex.male,
      heightCm: 178,
      weightKg: 80,
      goal: Goal.generalFitness,
      daysPerWeek: 3,
      safetyAnswers: healthCheckAllNo,
    );
    final now = DateTime(2026, 12, 13);
    List<FoodEntry> eat(int kcal, int days) => [
      for (var i = 0; i < days; i++)
        FoodEntry(
          id: '$i',
          date: now.subtract(Duration(days: i)),
          name: 'x',
          calories: kcal,
        ),
    ];
    List<WeightEntry> weigh(List<double> kgs) => [
      for (final (i, kg) in kgs.indexed)
        WeightEntry(
          id: '$i',
          date: now.subtract(Duration(days: 21 - i * 7)),
          kg: kg,
        ),
    ];
    test('needs enough data', () {
      expect(adaptiveCalories(p, eat(2400, 10), weigh([80, 80, 80, 80]), now: now), isNull);
      expect(adaptiveCalories(p, eat(2400, 20), weigh([80, 80]), now: now), isNull);
    });
    test('steady weight means intake is about your needs', () {
      final a = adaptiveCalories(p, eat(2400, 20), weigh([80, 80, 80, 80]), now: now)!;
      expect(a.estimatedNeeds, 2400);
      expect(a.target, inInclusiveRange(2390, 2410));
    });
    test('gaining weight lowers the estimate, within 500 of the formula', () {
      final a = adaptiveCalories(p, eat(2600, 20), weigh([80, 80.5, 81, 81.5]), now: now)!;
      expect(a.estimatedNeeds, lessThan(2600));
      expect((a.target - targetsFor(p).calories!).abs(), lessThanOrEqualTo(500));
    });
    test('fast loss never pushes the target lower', () {
      final lose = Profile.fromJson({...p.toJson(), 'goal': Goal.loseWeight.name});
      final a = adaptiveCalories(lose, eat(1500, 20), weigh([80, 78.5, 77, 75.5]), now: now)!;
      expect(a.target, greaterThanOrEqualTo(targetsFor(lose).calories!));
    });
    test('never for under-18s', () {
      final teen = Profile.fromJson({...p.toJson(), 'age': 16});
      expect(adaptiveCalories(teen, eat(2400, 20), weigh([60, 60, 60, 60]), now: now), isNull);
    });
  });
}
