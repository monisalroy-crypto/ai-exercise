import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/meal_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    expect(names.any((n) => n.contains('chicken') || n.contains('egg')), isFalse);
    final b = weekPlan(start: DateTime(2026, 12, 7), calories: 2000, proteinG: 70, diet: Diet.vegetarian);
    expect([for (final d in b) d.kcal], [for (final d in a) d.kcal]);
  });

  test('shopping list collects main ingredients', () {
    final plan = weekPlan(start: DateTime(2026, 12, 7), calories: 2000, proteinG: 70, diet: Diet.nonVeg);
    final list = groceryList(plan);
    expect(list.containsKey('Atta (wheat flour)'), isTrue); // dinner always has rotis
    expect(list['Atta (wheat flour)'], contains('Roti'));
  });
}
