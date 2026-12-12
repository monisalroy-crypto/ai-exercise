import 'dart:io';

import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/progress/exercise_log_screen.dart';
import 'package:ai_exercise/features/progress/trends_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> pump(WidgetTester tester, Widget screen, {int age = 40, bool noNumbers = false}) async {
  final storage = (await tester.runAsync(Storage.memory))!;
  final p = Profile(
    safetyAnswers: healthCheckAllNo,
    id: 'a',
    name: 'Sam',
    age: age,
    sex: Sex.male,
    heightCm: 178,
    weightKg: 80,
    goal: Goal.generalFitness,
    noNumbers: noNumbers,
  );
  final logs = [
    WorkoutLog(
      id: '1',
      date: DateTime.now().subtract(const Duration(days: 7)),
      exerciseIds: const ['db_curl'],
      minutes: 20,
      setReps: const {
        'db_curl': [12, 10],
      },
      loadsKg: const {
        'db_curl': [8, 8],
      },
    ),
    WorkoutLog(
      id: '2',
      date: DateTime.now(),
      exerciseIds: const ['db_curl'],
      minutes: 25,
      setReps: const {
        'db_curl': [10, 9],
      },
      loadsKg: const {
        'db_curl': [10, 10],
      },
    ),
  ];
  await tester.runAsync(() async {
    await storage.write('profiles', [p.toJson()]);
    await storage.write('activeProfile', 'a');
    await storage.write('workouts:a', [for (final l in logs) l.toJson()]);
  });
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('trends show food, workouts, weights lifted and body weight', (tester) async {
    final c = await pump(tester, const TrendsScreen());
    expect(find.text('Calories each day'), findsOneWidget);
    expect(find.text('Sessions each week'), findsOneWidget);
    expect(find.text('Dumbbell biceps curl'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Heaviest set went from 8 kg to 10 kg')), findsOneWidget);

    await tester.tap(find.text('lb'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).useLb, isTrue);
    expect(find.bySemanticsLabel(RegExp('from 17.5 lb to 22 lb')), findsOneWidget);

    await tester.tap(find.text('Log weight'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '170');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(weightLogProvider).single.kg, closeTo(77.1, 0.1));
    expect(c.read(activeProfileProvider)!.weightKg, closeTo(77.1, 0.1));
  });

  testWidgets('no calorie or body weight charts on a "no numbers" profile', (tester) async {
    await pump(tester, const TrendsScreen(), noNumbers: true);
    expect(find.text('Calories each day'), findsNothing);
    expect(find.text('Body weight'), findsNothing);
    expect(find.text('Sessions each week'), findsOneWidget);
  });

  testWidgets('exercise history lists every set with reps and weight', (tester) async {
    await pump(tester, const ExerciseLogScreen(exerciseId: 'db_curl'));
    expect(find.textContaining('Set 1: 10 reps × 10 kg'), findsOneWidget);
    expect(find.textContaining('Set 2: 10 reps × 8 kg'), findsOneWidget);
    expect(find.text('Heaviest: 10 kg'), findsOneWidget);
  });
}
