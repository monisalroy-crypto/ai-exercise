import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/tools/tools_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> show(WidgetTester tester, {int age = 40, bool noNumbers = false}) async {
  final storage = (await tester.runAsync(Storage.memory))!;
  final p = Profile(
    safetyAnswers: healthCheckAllNo,
    id: 'a',
    name: 'Sam',
    age: age,
    sex: Sex.female,
    heightCm: 165,
    weightKg: 62,
    goal: Goal.generalFitness,
    noNumbers: noNumbers,
  );
  await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [storageProvider.overrideWithValue(storage)],
      child: const MaterialApp(home: ToolsScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('adults see all tools; BMI uses their profile', (tester) async {
    await show(tester);
    expect(find.text('Heart rate zones'), findsOneWidget);
    expect(find.text('BMI and healthy weight range'), findsOneWidget);
    await tester.tap(find.text('BMI and healthy weight range'));
    await tester.pumpAndSettle();
    expect(find.textContaining('BMI 22.8: Healthy range'), findsOneWidget);
  });

  testWidgets('no-numbers mode hides body-size tools', (tester) async {
    await show(tester, noNumbers: true);
    expect(find.text('Heart rate zones'), findsOneWidget);
    expect(find.text('BMI and healthy weight range'), findsNothing);
    expect(find.text('Body fat estimate'), findsNothing);
    expect(find.text('Daily calories and protein'), findsNothing);
  });

  testWidgets('teens get heart zones only', (tester) async {
    await show(tester, age: 15);
    expect(find.text('Heart rate zones'), findsOneWidget);
    expect(find.text('One-rep max'), findsNothing);
    expect(find.text('BMI and healthy weight range'), findsNothing);
  });

  testWidgets('children get a water tip instead', (tester) async {
    await show(tester, age: 9);
    expect(find.text('Heart rate zones'), findsNothing);
    expect(find.textContaining('Drink water'), findsOneWidget);
  });
}
