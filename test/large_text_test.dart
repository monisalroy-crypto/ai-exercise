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

/// DESIGN.md section 8: every main tab works on a small phone (360 dp wide) at the largest text size.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  for (final tab in ['Today', 'Plan', 'Food', 'Progress']) {
    testWidgets('$tab fits a small phone at 2x text size', (tester) async {
      tester.view.physicalSize = const Size(1080, 2220);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final storage = (await tester.runAsync(Storage.memory))!;
      final p = Profile(
        safetyAnswers: healthCheckAllNo,
        id: 'a',
        name: 'Grandma Lakshmi',
        age: 72,
        sex: Sex.female,
        heightCm: 155,
        weightKg: 60,
        goal: Goal.generalFitness,
      );
      await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
      await tester.runAsync(() => storage.write('textScale', 2.0));
      final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
      await tester.pumpAndSettle();
      if (tab != 'Today') {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
