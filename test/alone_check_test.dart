import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/extra_providers.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

Future<ProviderContainer> _app(WidgetTester tester, {int age = 70}) async {
  final storage = (await tester.runAsync(Storage.memory))!;
  final p = Profile(
    safetyAnswers: healthCheckAllNo,
    id: 'a',
    name: 'Gran',
    age: age,
    sex: Sex.female,
    heightCm: 160,
    weightKg: 60,
    goal: Goal.values.first,
    look: AppLook.standard, // this tests the flow; big-text layouts are in design_audit_test
  );
  await tester.runAsync(() async {
    await storage.write('profiles', [p.toJson()]);
    await storage.write('activeProfile', 'a');
    await storage.write('emergencyInfo:a', {'contact': 'Sam', 'phone': '0123'});
  });
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('alone check: off by default; the alarm shows over the app and "I\'m OK" clears it', (tester) async {
    final c = await _app(tester);
    final guard = c.read(aloneGuardProvider.notifier);
    guard.start(expected: const Duration(minutes: 1), what: 'a workout');
    expect(c.read(aloneGuardProvider).running, isFalse, reason: 'off until switched on');

    await c.read(aloneCheckPrefsProvider.notifier).set(c.read(aloneCheckPrefsProvider).copyWith(on: true));
    guard.start(expected: Duration.zero, what: 'a workout');
    expect(c.read(aloneGuardProvider).running, isTrue);
    await tester.runAsync(() => guard.tick(DateTime.now().add(const Duration(minutes: 16))));
    await tester.pump();
    expect(find.text('Are you OK?'), findsOneWidget);
    expect(find.text('Call Sam'), findsOneWidget);
    await tester.tap(find.text('I\'m OK'));
    await tester.pump();
    expect(find.text('Are you OK?'), findsNothing);
    // Still in the session: it asks again later.
    expect(c.read(aloneGuardProvider).running, isTrue);
    guard.stop();
    expect(c.read(aloneGuardProvider).running, isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('fitness check screen opens from Progress and saves a result', (tester) async {
    final c = await _app(tester);
    c.read(routerProvider).push('/fitness-check');
    await tester.pumpAndSettle();
    expect(find.text('Fitness check'), findsOneWidget);
    await tester.tap(find.text('Back scratch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gap -'));
    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Save result'));
    await tester.pumpAndSettle();
    final m = c.read(measurementsProvider).single;
    expect(m.name, 'Fitness check: back scratch');
    expect(m.value, -5);
    expect(find.textContaining('First result'), findsOneWidget);
  });
}
