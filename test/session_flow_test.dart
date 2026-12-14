import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('session: mood check, lighter option, sets, pain check, saved', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.female,
      heightCm: 165,
      weightKg: 65,
      goal: Goal.generalFitness,
      daysPerWeek: 6,
      physioAreas: {BodyArea.neck},
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();

    final router = container.read(routerProvider);
    router.push('/workout');
    await settle(tester);
    expect(find.text('How are you feeling today?'), findsOneWidget);
    await tester.tap(find.text('Tired or low on energy'));
    await settle(tester);
    expect(find.textContaining('lighter'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await settle(tester);
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await settle(tester);
    expect(find.text('Paused'), findsNothing);

    // Finish early via End: pain check isn't shown when nothing was done.
    final setBtn = find.widgetWithText(FilledButton, 'Set done');
    await tester.tap(setBtn.evaluate().isNotEmpty ? setBtn.first : find.widgetWithText(FilledButton, 'Done').first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('End'));
    await settle(tester);
    expect(find.text('How hard was that overall?'), findsOneWidget);
    await tester.tap(find.text('Just right'));
    await settle(tester);
    expect(find.text('Any pain during or after?'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.text('Done').last);
    await settle(tester);
    expect(container.read(workoutLogProvider), hasLength(1));
    expect(container.read(workoutLogProvider).first.lighter, isTrue);
    expect(container.read(workoutLogProvider).first.rpe, 3);
  });

  testWidgets('stretch routine: Explore shows it, it starts with no mood check and only stretches', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.female,
      heightCm: 165,
      weightKg: 65,
      goal: Goal.generalFitness,
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();

    // Stretch routines live in Explore now (Today keeps only the two picks for the person's goal).
    await tester.tap(find.text('Explore'));
    await settle(tester);
    final tile = find.text('Stretch and loosen up');
    await tester.scrollUntilVisible(tile, 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(tile);
    await settle(tester);
    final chip = find.text('Desk break · 4 min');
    await tester.scrollUntilVisible(chip, 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(chip);
    await settle(tester);
    expect(find.text('How are you feeling today?'), findsNothing);
    expect(find.text('Chin tuck'), findsWidgets);
    expect(find.textContaining('1 of 9'), findsOneWidget);
  });
}
