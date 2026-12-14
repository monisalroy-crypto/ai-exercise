import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/nutrition.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/saved_lookups.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(int age, double kg) => Profile(
  id: 'a',
  name: 'A',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: kg,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  safetyAnswers: healthCheckAllNo,
);

void main() {
  test('protein per meal follows body weight, within 20 to 40 g (30 g floor at 65+)', () {
    expect(proteinPerMealFor(_p(30, 50)), 20);
    expect(proteinPerMealFor(_p(30, 80)), 32);
    expect(proteinPerMealFor(_p(30, 130)), 40);
    expect(proteinPerMealFor(_p(70, 60)), 30);
  });

  test('cooking fat adds USDA-based calories and fat', () {
    final oil = cookingFatFor(CookingFat.oil, 3); // 1 tbsp, 13.5 g
    expect(oil.kcal, 119);
    expect(oil.fatG, 13.5);
    expect(oil.satFatG, isNull);
    final ghee = cookingFatFor(CookingFat.ghee, 1);
    expect(ghee.kcal, 39);
    expect(ghee.satFatG, 2.8);
    expect(cookingFatFor(CookingFat.butter, 1).kcal, 32);
  });

  test('looked-up foods are kept, found again offline by barcode or name, newest first', () {
    const bar = LibraryFood(
      'Oat bar',
      '',
      '1 bar (40 g)',
      40,
      160,
      4,
      25,
      5,
      3,
      9,
      FoodSource.openFoodFacts,
      labelAllergens: ['en:gluten'],
    );
    const usda = LibraryFood('Tofu, firm', '', '100 g', 100, 144, 17, 3, 9, null, null, FoodSource.usdaOnline);
    var list = rememberLookup(const [], bar, barcode: '5000112637922');
    list = rememberLookup(list, usda);
    list = rememberLookup(list, bar, barcode: '5000112637922');
    expect(list.length, 2);
    expect(list.first.food.name, 'Oat bar');
    final back = savedLookupsFrom(savedLookupsToJson(list));
    expect(savedForBarcode(back, '5000112637922')!.labelAllergens, ['en:gluten']);
    expect(searchSaved(back, 'tofu').single.proteinG, 17);
    expect(searchSaved(back, 'oat bar').single.source, FoodSource.openFoodFacts);
    expect(searchSaved(back, ''), isEmpty);
  });
}
