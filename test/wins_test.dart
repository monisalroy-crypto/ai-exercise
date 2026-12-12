import 'dart:io';

import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/progress/progress_tab.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('a real-life win can be added from the Progress tab', (tester) async {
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
    });
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ProgressTab())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Weeks on goal'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Add a win'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Add a win'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a win'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carried the shopping easily'));
    await tester.pumpAndSettle();
    expect(container.read(winsProvider).single.text, 'Carried the shopping easily');
    expect(find.textContaining('Carried the shopping easily'), findsOneWidget);
  });
}
