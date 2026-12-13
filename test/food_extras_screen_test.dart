import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/allergens.dart';
import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/food/voice_food_screen.dart';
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

final adult = Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'a',
  name: 'Sam',
  age: 40,
  sex: Sex.male,
  heightCm: 178,
  weightKg: 80,
  goal: Goal.generalFitness,
);

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('food tab: allergies, salt and the calorie-learning switch', (tester) async {
    final c = await open(tester, adult);
    await tester.scrollUntilVisible(
      find.text('Allergies and foods to avoid'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Vitamins, minerals and salt'), findsOneWidget);
    expect(find.text('Learn my calorie target from my weight', skipOffstage: false), findsOneWidget);
    await tester.tap(find.text('Allergies and foods to avoid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    expect(c.read(allergiesProvider), {Allergen.milk});
    expect(find.text(allergyNote), findsOneWidget);
  });

  testWidgets('say what you ate: typed sentence becomes foods to check and add', (tester) async {
    final c = await open(tester, adult);
    await tester.runAsync(loadWorldFoods);
    final nav = c.read(routerProvider).routerDelegate.navigatorKey.currentState!;
    nav.push(
      MaterialPageRoute<bool>(
        builder: (_) => VoiceFoodScreen(meal: 'Lunch', date: DateTime.now()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'two idli and a bowl of sambar for breakfast');
    await tester.tap(find.byTooltip('Find these foods'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You said "idli"'), findsOneWidget);
    await tester.tap(find.text('Add 2 foods'));
    await tester.pumpAndSettle();
    final food = c.read(foodProvider);
    expect(food, hasLength(2));
    expect(food.every((e) => e.meal == 'Breakfast'), isTrue);
  });
}
