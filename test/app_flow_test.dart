import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('new user sets up a profile and sees today\'s plan', (tester) async {
    final storage = await tester.runAsync(Storage.memory);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(overrides: [storageProvider.overrideWithValue(storage!)], child: const AiExerciseApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Set up your profile'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Alex');
    await tester.enterText(fields.at(1), '40');
    await tester.enterText(fields.at(2), '170');
    await tester.enterText(fields.at(3), '75');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Your goal'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Health check'), findsOneWidget);
    // Skipping the questions is not allowed: every one needs a yes or no.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Health check'), findsOneWidget);
    expect(find.textContaining('Please answer'), findsOneWidget);
    for (final q in safetyQuestions) {
      final no = find.descendant(of: find.byKey(ValueKey('safety_${q.id}')), matching: find.text('No'));
      await tester.ensureVisible(no);
      await tester.tap(no);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Conditions and injuries'), findsOneWidget);
    await tester.tap(find.text('Knee pain or injury'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(find.text('Your reason and your plan'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'To feel strong');
    await tester.tap(find.text('Build my plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('To feel strong'), findsOneWidget);

    expect(find.textContaining(', Alex'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('streak'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('streak'), findsWidgets);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);

    // Stop-and-get-help sheet is one tap away.
    await tester.tap(find.byTooltip('Stop and get help'));
    await tester.pumpAndSettle();
    expect(find.text('Chest pain, pressure or tightness'), findsOneWidget);
    await tester.tap(find.text("I'm OK"));
    await tester.pumpAndSettle();
  });
}
