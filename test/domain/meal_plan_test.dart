import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/meal_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadWorldFoods);

  test('world foods load from the app assets', () {
    expect(worldFoodsLoaded, isTrue);
    expect(foodLibrary.length, greaterThan(5000));
    expect(searchFoods('pasta').isNotEmpty, isTrue);
    expect(searchFoods('chicken breast').isNotEmpty, isTrue);
  });

  test('every food a plan uses is in the food list', () {
    final names = {for (final f in foodLibrary) f.name};
    for (final n in mealPlanFoodNames) {
      expect(names.contains(n), isTrue, reason: n);
    }
  });

  test('plans land near the calorie target for different needs', () {
    for (final target in [1600, 2000, 2400]) {
      for (final diet in Diet.values) {
        final plan = weekPlan(start: DateTime(2026, 12, 7), calories: target, proteinG: 70, diet: diet);
        expect(plan.length, 7);
        final avg = plan.fold(0, (s, d) => s + d.kcal) / 7;
        expect((avg - target).abs(), lessThan(target * 0.15), reason: '$target $diet avg $avg');
      }
    }
  });

  test('vegetarian plans have no meat or eggs; plans are stable', () {
    final a = weekPlan(start: DateTime(2026, 12, 7), calories: 2000, proteinG: 70, diet: Diet.vegetarian);
    final names = [
      for (final d in a)
        for (final m in d.meals)
          for (final i in m.items) i.food.name.toLowerCase(),
    ];
    expect(
      names.any((n) => n.contains('chicken') || n.contains('egg') || n.contains('fish') || n.contains('beef')),
      isFalse,
    );
    final b = weekPlan(start: DateTime(2026, 12, 7), calories: 2000, proteinG: 70, diet: Diet.vegetarian);
    expect([for (final d in b) d.kcal], [for (final d in a) d.kcal]);
  });

  test('shopping list collects main ingredients', () {
    final plan = weekPlan(start: DateTime(2026, 12, 7), calories: 2000, proteinG: 70, diet: Diet.nonVeg);
    final list = groceryList(plan);
    expect(list.containsKey('Atta (wheat flour)'), isTrue); // dinner always has rotis
    expect(list['Atta (wheat flour)'], contains('Roti'));
  });

  test('plans stick to the chosen cuisines', () {
    for (final c in Cuisine.values) {
      final plan = weekPlan(
        start: DateTime(2026, 12, 7),
        calories: 2000,
        proteinG: 70,
        diet: Diet.nonVeg,
        cuisines: {c},
      );
      expect(plan.length, 7);
      for (final d in plan) {
        expect(d.kcal, greaterThan(1400), reason: '$c ${d.date}');
      }
    }
    final it = weekPlan(
      start: DateTime(2026, 12, 7),
      calories: 2000,
      proteinG: 70,
      diet: Diet.vegetarian,
      cuisines: {Cuisine.italian},
    );
    final names = [
      for (final d in it)
        for (final m in d.meals)
          for (final i in m.items) i.food.name,
    ];
    expect(names.any((n) => n == 'Roti'), isFalse);
  });
}
