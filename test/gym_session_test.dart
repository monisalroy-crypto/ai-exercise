import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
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

  testWidgets('gym tools: superset order, warm-up set, reps left, suggested weight', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 35,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.buildStrength,
      daysPerWeek: 3,
      equipment: {Equipment.dumbbells},
    );
    await tester.runAsync(() async {
      await storage.write('profiles', [p.toJson()]);
      await storage.write('favourites:a', [
        {
          'name': 'Push pull',
          'ids': ['db_row', 'db_shoulder_press'],
        },
      ]);
      await storage.write('gym:a', {'grouping': 'superset', 'rest': <String, int>{}});
      await storage.write('workouts:a', [
        WorkoutLog(
          id: 'old',
          date: DateTime.now().subtract(const Duration(days: 3)),
          exerciseIds: const ['db_row'],
          loadsKg: const {
            'db_row': [10, 10],
          },
          setReps: const {
            'db_row': [12, 12],
          },
          setRir: const {
            'db_row': [3, 3],
          },
        ).toJson(),
      ]);
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    expect(gymToolsOn(container.read(activeProfileProvider), container.read(gymPrefsProvider)), isTrue);

    container.read(routerProvider).push('/workout?fav=0');
    await settle(tester);

    // Superset: next is the other exercise, no rest.
    expect(find.textContaining('next: Dumbbell shoulder press'), findsOneWidget);
    // Suggested weight from last time (all reps with 3 to spare: one step up).
    expect(find.textContaining('Suggested 11 kg'), findsOneWidget);

    // Warm-up set first: lighter and not counted.
    await tester.tap(find.text('Do a warm-up set first'));
    await settle(tester);
    expect(find.textContaining('Warm-up set'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, 'Set done'));
    await settle(tester);
    await tester.tap(find.text('Skip rest'));
    await settle(tester);

    // Working set with reps left answered.
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '2'));
    await tester.tap(find.widgetWithText(ChoiceChip, '2'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Set done'));
    await settle(tester);
    // Straight on to the paired exercise, no rest card.
    expect(find.text('Skip rest'), findsNothing);
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.textContaining('next: One-arm dumbbell row after a rest'), findsOneWidget);

    await tester.tap(find.text('End'));
    await settle(tester);
    // No exercise finished all its sets, so nothing new is logged.
    expect(find.text('Session ended'), findsOneWidget);
    await tester.tap(find.text('Done').last);
    await settle(tester);
    expect(container.read(workoutLogProvider), hasLength(1));
  });

  testWidgets('my exercises: make one and it shows in the list and the lookup', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 35,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.buildStrength,
      daysPerWeek: 3,
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/my-exercises');
    await settle(tester);
    await tester.tap(find.text('Make an exercise'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Leg press machine');
    await tester.scrollUntilVisible(
      find.text('Deep knee bend (like a low squat)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Deep knee bend (like a low squat)'));
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Save'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('Leg press machine'), findsOneWidget);
    final mine = container.read(myExercisesProvider);
    expect(mine.single.traits, contains(Trait.deepKneeBend));
    expect(exercisesById[mine.single.id]?.name, 'Leg press machine');
  });
}
