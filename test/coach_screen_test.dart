import 'dart:io';

import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/coach.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/features/coach/coach_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('coach sees the client\'s plan and their progress set by set', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    final plan = CoachPlan(
      id: 'c1',
      coachName: 'Ravi',
      clientName: 'Asha',
      created: DateTime(2026, 12, 12),
      days: {
        1: const [Prescribed(exerciseId: 'squat', sets: 3, reps: 12)],
      },
    );
    final report = ProgressReport(
      planId: 'c1',
      clientName: 'Asha',
      made: DateTime(2026, 12, 20),
      sessions: [
        WorkoutLog(
          id: 'a',
          date: DateTime(2026, 12, 14),
          exerciseIds: const ['squat'],
          rpe: 3,
          setReps: const {
            'squat': [12, 11],
          },
          loadsKg: const {
            'squat': [10, 12],
          },
        ),
      ],
      pain: [(DateTime(2026, 12, 15), 2, 'ache')],
    );
    await tester.runAsync(
      () => storage.write('coachClients', [
        CoachClient(plan: plan, reports: [report]).toJson(),
      ]),
    );
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageProvider.overrideWithValue(storage)],
        child: const MaterialApp(home: CoachClientScreen(clientId: 'c1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Mon (1)'), findsOneWidget);
    expect(find.text('Bodyweight squat'), findsWidgets);
    expect(find.text('Send plan to Asha'), findsOneWidget);
    expect(find.textContaining('2 out of 10'), findsOneWidget);
    await tester.tap(find.textContaining('heaviest 12 kg'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Set 2: 11 reps × 12 kg'), findsOneWidget);
  });
}
