import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/nutrition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FoodEntry f(String meal, int kcal, double p, {DateTime? d}) => FoodEntry(
    id: '$meal$kcal',
    date: d ?? DateTime(2026, 12, 10),
    name: meal,
    calories: kcal,
    proteinG: p,
    meal: meal,
  );

  test('protein by meal', () {
    final m = proteinByMeal([f('Breakfast', 300, 8), f('Lunch', 500, 25), f('Lunch', 100, 5)]);
    expect(m['Breakfast'], 8);
    expect(m['Lunch'], 30);
    expect(m.containsKey('Snack'), isFalse);
    expect(proteinPerMealTarget(70), 30);
  });

  test('weekly calories since Monday', () {
    final now = DateTime(2026, 12, 10); // Thursday
    final (eaten, budget) = weeklyCalories(
      [f('Lunch', 2000, 0, d: DateTime(2026, 12, 8)), f('Lunch', 1000, 0, d: DateTime(2026, 12, 6))],
      1800,
      now: now,
    );
    expect(eaten, 2000);
    expect(budget, 12600);
  });

  test('recipe portions divide the totals', () {
    final r = Recipe.fromEntries('Dal', 4, [f('Dinner', 800, 40), f('Dinner', 400, 8)]);
    final one = r.portion(id: 'x', date: DateTime(2026, 12, 10), meal: 'Lunch');
    expect(one.calories, 300);
    expect(one.proteinG, 12);
    expect(Recipe.fromJson(r.toJson())!.portions, 4);
  });
}
