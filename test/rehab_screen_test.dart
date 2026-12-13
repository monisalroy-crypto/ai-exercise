import 'dart:io';

import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/questionnaires.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/physio/physio_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('back questionnaire saves a score; left and right knee bends are compared', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.mobilityAndPain,
    );
    final now = DateTime.now();
    await tester.runAsync(() async {
      await storage.write('profiles', [p.toJson()]);
      await storage.write('activeProfile', 'a');
      await storage.write('measures:a', [
        Measurement(id: '1', date: now, name: 'Knee bend (left)', value: 95, unit: 'degrees').toJson(),
        Measurement(id: '2', date: now, name: 'Knee bend (right)', value: 125, unit: 'degrees').toJson(),
      ]);
    });
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: PhysioScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('the left side is 24% behind'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Back: how much is your back getting in the way?'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Back: how much is your back getting in the way?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back: how much is your back getting in the way?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1. ${rmdqItems[0]}'));
    await tester.tap(find.text('3. ${rmdqItems[2]}'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Save'), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text('Your score: 2 of 24 (lower is better).'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = container.read(measurementsProvider).where((m) => m.name == rmdqName).single;
    expect(saved.value, 2);
  });
}
