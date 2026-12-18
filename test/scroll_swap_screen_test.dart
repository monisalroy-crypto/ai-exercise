import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:ai_exercise/state/scroll_swap_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> _app(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2220);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final storage = (await tester.runAsync(Storage.memory))!;
  final p = Profile(
    safetyAnswers: healthCheckAllNo,
    id: 'a',
    name: 'Alex',
    age: 40,
    sex: Sex.female,
    heightCm: 165,
    weightKg: 65,
    goal: Goal.generalFitness,
  );
  await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
  final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
  await tester.pump(const Duration(seconds: 1));
  return container;
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('a 2-minute move from a nudge runs on its own, saves, and counts as a swap', (tester) async {
    final c = await _app(tester);
    c.read(routerProvider).go('/micro/two_min?from=nudge');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2-minute body boost'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Start'), 200);
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('1 of 6'), findsOneWidget);
    for (var i = 0; i < 130; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Done!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    final log = c.read(workoutLogProvider);
    expect(log, hasLength(1));
    expect(log.single.exerciseIds, hasLength(6));
    expect(log.single.minutes, 2);
    expect(c.read(scrollSwapProvider).swapsThisWeek(DateTime.now()), 1);
    expect(find.textContaining('1 scroll swap this week'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('stopping early saves only the moves done, and an in-app start is not a swap', (tester) async {
    final c = await _app(tester);
    c.read(routerProvider).push('/micro/one_min');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.text('Start'), 200);
    await tester.tap(find.text('Start'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('2 of 3'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Stop and save'), 200);
    await tester.tap(find.text('Stop and save'));
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(workoutLogProvider).single.exerciseIds, hasLength(1));
    expect(c.read(scrollSwapProvider).swapsThisWeek(DateTime.now()), 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('swap moments turn on and keep their time', (tester) async {
    final c = await _app(tester);
    c.read(routerProvider).push('/scroll-swap');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Swap scrolling for moves'), findsOneWidget);
    final after = find.widgetWithText(SwitchListTile, 'After dinner');
    await tester.scrollUntilVisible(after, 300);
    await tester.tap(after);
    // Saving and the notification checks do real async work.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    final p = c.read(scrollSwapProvider);
    expect(p.moments.map((m) => m.id), ['after_dinner']);
    expect(p.moments.single.minutes, 19 * 60 + 30);
    expect(find.textContaining('Change time for "After dinner"'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
