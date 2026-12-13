import 'dart:io';

import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/family/family_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('start a team challenge, then add a family member\'s update', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    String? clip;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') return clip == null ? null : {'text': clip};
      return null;
    });
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.generalFitness,
    );
    await tester.runAsync(() async {
      await storage.write('profiles', [p.toJson()]);
      await storage.write('activeProfile', 'a');
      await storage.write('workouts:a', [
        WorkoutLog(id: 'w', date: DateTime.now(), exerciseIds: const ['squat'], minutes: 25).toJson(),
      ]);
    });
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: FamilyScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Move together this week'));
    await tester.pumpAndSettle();
    expect(find.text('Together: 25 of 600 minutes'), findsOneWidget);

    final c = container.read(familyChallengeProvider)!;
    clip = 'Priya: 40 minutes\n${c.updateCode('Priya', 40)}';
    await tester.tap(find.text('Add a family update'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Together: 65 of 600 minutes'), findsOneWidget);
    expect(find.text('Priya'), findsOneWidget);
    // No individual minutes are shown for anyone.
    expect(find.textContaining('40'), findsNothing);
  });
}
