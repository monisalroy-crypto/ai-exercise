import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  for (final tab in ['Today', 'Plan', 'Food', 'Progress']) {
    testWidgets('$tab screen: tap targets are big enough and labelled', (tester) async {
      final handle = tester.ensureSemantics();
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
      await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
      final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
      await tester.pumpAndSettle();
      if (tab != 'Today') {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
      }
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
