import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/fasting.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/readiness.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('lessons open and are marked read; fasting mode makes the plan lighter with a note', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 75,
      goal: Goal.generalFitness,
      conditionIds: const {'low_back_pain'},
    );
    await tester.runAsync(() async {
      await storage.write('profiles', [p.toJson()]);
      await storage.write('activeProfile', 'a');
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const AiExerciseApp()));
    await tester.pumpAndSettle();

    c.read(routerProvider).push('/lessons');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moving helps your back'));
    await tester.pumpAndSettle();
    expect(find.textContaining('staying active'), findsOneWidget);
    expect(c.read(lessonsReadProvider), contains('back_moving'));

    expect(c.read(planProvider)!.notes, isNot(contains(fastingPlanNote)));
    await c.read(fastingProvider.notifier).set(FastingMode(until: DateTime.now().add(const Duration(days: 3))));
    expect(c.read(planProvider)!.notes, contains(fastingPlanNote));
    expect(c.read(readinessProvider), Readiness.ready);
  });
}
