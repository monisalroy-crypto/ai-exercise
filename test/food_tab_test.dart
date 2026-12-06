import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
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
    await tester.tap(find.text('Show full macros'));
    await tester.pumpAndSettle();
    expect(find.text('Carbs'), findsOneWidget);
    expect(find.text('Fibre'), findsOneWidget);
    await tester.tap(find.text('Life happened'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Weight loss is paused'), findsOneWidget);
  });

  testWidgets('no-numbers mode shows a balanced plate and no calories', (tester) async {
    await open(tester, adult(noNumbers: true));
    expect(find.text('Balanced plate'), findsOneWidget);
    expect(find.textContaining('kcal'), findsNothing);
  });
}
