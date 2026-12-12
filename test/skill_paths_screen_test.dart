import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('skill paths open from Progress and show the first steps as current', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 178,
      weightKg: 80,
      goal: Goal.generalFitness,
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Skill paths'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Skill paths'));
    await tester.pumpAndSettle();
    expect(find.text('Push-up ladder'), findsOneWidget);
    expect(find.text('Now: 0 of 3 days'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
