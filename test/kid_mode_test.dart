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

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('child profile: mission wording, rainbow food game, no calories', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'k',
      name: 'Mia',
      age: 9,
      sex: Sex.female,
      heightCm: 135,
      weightKg: 30,
      goal: Goal.generalFitness,
      parentManaged: true,
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    expect(find.text("Today's mission"), findsOneWidget);
    // No streak pressure for children: a count that only goes up instead.
    await tester.scrollUntilVisible(
      find.text('0 workouts done so far'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('streak'), findsNothing);

    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('Eat the rainbow'), findsOneWidget);
    expect(find.textContaining('kcal'), findsNothing);
    await tester.tap(find.text('Green'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'Green')).value, isTrue);
  });
}
