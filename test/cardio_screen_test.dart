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

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('cardio: pick a plan, start a session, parts move on, finish saves it', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 72,
      sex: Sex.female,
      heightCm: 165,
      weightKg: 65,
      goal: Goal.stayActiveSenior,
      look: AppLook.standard, // this tests the flow; big-text layouts are in design_audit_test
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

    container.read(routerProvider).push('/cardio');
    await settle(tester);
    // Running isn't offered to a 72-year-old in this app; walking is.
    await tester.scrollUntilVisible(find.text('Not for you right now'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Start running: 5K in 9 weeks'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Walking: build up to 30 minutes'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    final walk = find.widgetWithText(Card, 'Walking: build up to 30 minutes');
    final startWalk = find.descendant(of: walk, matching: find.text('Start'));
    await tester.ensureVisible(startWalk);
    await settle(tester);
    await tester.tap(startWalk);
    await settle(tester);
    expect(container.read(cardioProgressProvider)?.planId, 'walk_30');
    await tester.scrollUntilVisible(find.text('Start this session'), -300, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Start this session'));
    await settle(tester);
    await tester.tap(find.text('Start this session'));
    await settle(tester);
    expect(find.text('Brisk walk, 10 minutes (1 of 3)'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Start'));
    await settle(tester);
    expect(find.text('Easy walk to warm up'), findsOneWidget);
    await tester.tap(find.text('Skip to the next part'));
    await settle(tester);
    expect(find.textContaining('Brisk walk: a bit out of breath'), findsWidgets);
    // Skip through to the end: the session ran to its end, so it counts as done.
    await tester.tap(find.text('Skip to the next part'));
    await settle(tester);
    expect(find.text('Easy walk to cool down'), findsOneWidget);
    await tester.tap(find.text('Skip to the next part'));
    await settle(tester);
    // Under a minute in real time, so nothing goes in the activity log.
    expect(find.text('Session ended'), findsOneWidget);
    await tester.tap(find.text('Done').last);
    await settle(tester);
    expect(container.read(cardioProgressProvider)?.done, {'1.1'});
    expect(container.read(otherActivityProvider), isEmpty);
  });
}
