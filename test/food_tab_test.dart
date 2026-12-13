import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/meal_plan.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> open(WidgetTester tester, Profile p) async {
  final storage = (await tester.runAsync(Storage.memory))!;
  await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Food'));
  await tester.pumpAndSettle();
  return container;
}

Profile adult({bool noNumbers = false}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'a',
  name: 'Sam',
  age: 40,
  sex: Sex.male,
  heightCm: 178,
  weightKg: 80,
  goal: Goal.loseWeight,
  noNumbers: noNumbers,
);

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('simple food view by default, full macros on request, water glasses', (tester) async {
    final c = await open(tester, adult());
    expect(find.textContaining('Protein:'), findsOneWidget);
    expect(find.text('Carbs'), findsNothing);
    await tester.tap(find.byTooltip('Glass 3'));
    await tester.pumpAndSettle();
    expect(c.read(waterProvider), 3);
    await tester.tap(find.text('Show carbs, fat, fibre and sugar'));
    await tester.pumpAndSettle();
    expect(find.text('Carbs'), findsOneWidget);
    expect(find.text('Fibre'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Life happened'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Life happened'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Weight loss is paused'), findsOneWidget);
  });

  testWidgets('no-numbers mode shows a balanced plate and no calories', (tester) async {
    await open(tester, adult(noNumbers: true));
    expect(find.text('Balanced plate'), findsOneWidget);
    expect(find.textContaining('kcal'), findsNothing);
  });

  test('food search finds dishes by name and fruit by Hindi name', () {
    expect(searchFoods('roti').first.name, 'Roti');
    expect(searchFoods('dal').every((f) => '${f.name} ${f.altName}'.toLowerCase().contains('dal')), isTrue);
    expect(searchFoods('kela').any((f) => f.name.startsWith('Banana')), isTrue);
    expect(searchFoods('').first.source, FoodSource.katori);
    expect(foodLibrary.length, greaterThan(200));
  });

  test('with world foods loaded, Indian dishes still come first and other foods appear', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadWorldFoods();
    expect(worldFoodsLoaded, isTrue);
    expect(searchFoods('roti').first.name, 'Roti');
    expect(searchFoods('kela').any((f) => f.name.startsWith('Banana')), isTrue);
    expect(searchFoods('spaghetti').any((f) => f.source == FoodSource.usda), isTrue);
    expect(searchFoods('tortilla').isNotEmpty, isTrue);
    expect(searchFoods('tofu').isNotEmpty, isTrue);
  });

  testWidgets('pick a food from the Indian food list with a portion', (tester) async {
    final c = await open(tester, adult());
    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'roti');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('204 kcal · 8 g protein'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final e = c.read(foodProvider).single;
    expect((e.name, e.calories, e.proteinG), ('Roti × 2', 204, 8.0));
  });

  testWidgets('type a food in yourself from the picker', (tester) async {
    await open(tester, adult());
    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type it in myself'));
    await tester.pumpAndSettle();
    expect(find.text('What did you eat?'), findsOneWidget);
  });

  testWidgets('meal plan: pick an eating style, log a meal, open the shopping list', (tester) async {
    await tester.runAsync(loadWorldFoods);
    final c = await open(tester, adult());
    await tester.tap(find.text('Meal plan and shopping list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetarian'));
    await tester.pumpAndSettle();
    expect(find.text('Breakfast'), findsOneWidget);
    await tester.tap(find.text('I ate this').first);
    await tester.pumpAndSettle();
    expect(c.read(foodProvider).length, greaterThanOrEqualTo(1)); // each breakfast item is logged
    await tester.tap(find.text('Shopping list'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping list for the week'), findsOneWidget);
  });

  testWidgets('meal plan cuisines can be narrowed to favourites', (tester) async {
    await tester.runAsync(loadWorldFoods);
    final c = await open(tester, adult());
    await tester.tap(find.text('Meal plan and shopping list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vegetarian'));
    await tester.pumpAndSettle();
    expect(find.text('Cuisines you like'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Indian'));
    await tester.pumpAndSettle();
    expect(c.read(cuisinesProvider).contains(Cuisine.indian), isFalse);
    expect(c.read(cuisinesProvider).length, Cuisine.values.length - 1);
  });

  test('Open Food Facts product becomes a per-serving food', () {
    final f = foodFromOpenFoodFacts({
      'status': 1,
      'product': {
        'product_name': 'Masala oats',
        'brands': 'Brand A, Brand B',
        'serving_quantity': 40,
        'serving_size': '1 pack (40 g)',
        'nutriments': {'energy-kcal_100g': 380, 'proteins_100g': 10.5, 'carbohydrates_100g': 65, 'fat_100g': '8'},
      },
    })!;
    expect(f.name, 'Masala oats · Brand A');
    expect((f.serving, f.servingG, f.kcal, f.proteinG, f.fatG), ('1 pack (40 g)', 40.0, 152, 4.2, 3.2));
    expect(f.fibreG, isNull);

    final per100 = foodFromOpenFoodFacts({
      'status': 1,
      'product': {
        'product_name': 'Biscuits',
        'nutriments': {'energy-kj_100g': 2092},
      },
    })!;
    expect((per100.serving, per100.kcal), ('100 g', 500));
    expect(foodFromOpenFoodFacts({'status': 0}), isNull);
    expect(
      foodFromOpenFoodFacts({
        'status': 1,
        'product': {'product_name': 'x', 'nutriments': {}},
      }),
      isNull,
    );
  });

  testWidgets('look back at yesterday and log food on that day; weekly average shown', (tester) async {
    final c = await open(tester, adult());
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await tester.runAsync(
      () => c
          .read(foodProvider.notifier)
          .add(FoodEntry(id: 'y', date: yesterday, name: 'Yesterday toast', calories: 300, proteinG: 10)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Yesterday toast'), findsNothing);
    expect(find.textContaining('Average 300 kcal'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.text('Yesterday'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Yesterday toast'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Yesterday toast'), findsOneWidget);
    expect(find.textContaining('Add food to'), findsOneWidget);
    expect(find.text('Water today'), findsNothing);
    await tester.scrollUntilVisible(find.byTooltip('Next day'), -300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsWidgets);
    expect(find.byTooltip('Next day'), findsOneWidget);
  });
}
