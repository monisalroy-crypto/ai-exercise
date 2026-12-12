import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/pin.dart';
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

  test('PIN hash checks the right PIN only', () async {
    final h = await hashPin('2468');
    expect(h, isNot(contains('2468')));
    expect(await checkPin('2468', h), isTrue);
    expect(await checkPin('1357', h), isFalse);
  });

  testWidgets('profile with a PIN is locked until the PIN is entered', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final pin = (await tester.runAsync(() => hashPin('2468')))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.generalFitness,
      pin: pin,
    );
    await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN to open your profile.'), findsOneWidget);
    expect(find.textContaining('Good'), findsNothing);
    await tester.enterText(find.byType(TextField), '2468');
    await tester.runAsync(() async {
      await tester.tap(find.text('Open'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN to open your profile.'), findsNothing);
  });

  test('deleting a profile removes all of its data', () async {
    final storage = await Storage.memory();
    final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(container.dispose);
    final a = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'aaa',
      name: 'A',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.generalFitness,
    );
    final b = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'bbb',
      name: 'B',
      age: 40,
      sex: Sex.male,
      heightCm: 180,
      weightKg: 80,
      goal: Goal.generalFitness,
    );
    await container.read(profilesProvider.notifier).upsert(a);
    await container.read(profilesProvider.notifier).upsert(b);
    await storage.write('workouts:aaa', [1]);
    await storage.write('food:aaa', [1]);
    await storage.write('water:aaa:2026-12-6', 3);
    await storage.write('workouts:bbb', [1]);
    await container.read(profilesProvider.notifier).remove('aaa');
    expect(storage.keys.where((k) => k.contains('aaa')), isEmpty);
    expect(storage.read<List<dynamic>>('workouts:bbb'), [1]);
    expect(container.read(profilesProvider).map((p) => p.id), ['bbb']);
  });

  test('Health Connect is never used for under-18s, even if linked earlier', () {
    Profile who(int age) => Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'k',
      name: 'Kid',
      age: age,
      sex: Sex.female,
      heightCm: 150,
      weightKg: 40,
      goal: Goal.generalFitness,
    );
    expect(healthConnectAllowed(who(15), 'k'), isFalse);
    expect(healthConnectAllowed(who(17), 'k'), isFalse);
    expect(healthConnectAllowed(who(18), 'k'), isTrue);
    expect(healthConnectAllowed(who(40), 'other'), isFalse);
    expect(healthConnectAllowed(null, 'k'), isFalse);
  });
}
