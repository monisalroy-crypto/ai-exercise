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

/// DESIGN.md sections 3 and 8, for every screen: fits a 360 dp phone at 2x text with nothing cut off, in light,
/// dark high-contrast and kids' mode; tap targets are big enough and labelled; text contrast passes.
/// The camera form check is left out because it needs the phone's camera and voice plugins.
const screens = [
  '/',
  '/settings',
  '/library',
  '/explore',
  '/my-exercises',
  '/cardio',
  '/cardio/session?free=walk',
  '/skills',
  '/programs',
  '/tools',
  '/alone-check',
  '/fitness-check',
  '/timeline',
  '/sway',
  '/week-story',
  '/kids-games',
  '/kids-games/bubbles',
  '/lessons',
  '/fasting',
  '/watch-data',
  '/weather',
  '/spreadsheets',
  '/exercise/squat',
  '/body-scan',
  '/body-progress',
  '/snack/stairs',
  '/micro/two_min',
  '/micro/bed',
  '/scroll-swap',
  '/reports',
  '/history',
  '/trends',
  '/symptoms',
  '/coach',
  '/my-coach',
  '/physio',
  '/family',
  '/meal-plan',
  '/welcome',
  '/breathe',
  '/setup',
  '/workout',
  '/workout?starter=1',
];

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  // 'light' is a 72-year-old (easy-to-read look), 'kid' a 9-year-old (kids' look), 'adult' a 40-year-old (standard look).
  for (final look in ['light', 'dark high contrast', 'kid', 'adult']) {
    for (final route in screens) {
      testWidgets('$route fits and is accessible ($look, 2x text, 360 dp)', (tester) async {
        tester.view.physicalSize = const Size(1080, 2220);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final storage = (await tester.runAsync(Storage.memory))!;
        final kid = look == 'kid';
        final dark = look == 'dark high contrast';
        final adult = look == 'adult';
        final p = Profile(
          safetyAnswers: healthCheckAllNo,
          id: 'a',
          name: kid ? 'Sam' : 'Grandma Lakshmi',
          age: kid ? 9 : (adult ? 40 : 72),
          sex: Sex.female,
          heightCm: kid ? 130 : 155,
          weightKg: kid ? 28 : 60,
          goal: Goal.generalFitness,
        );
        await tester.runAsync(() async {
          await storage.write('profiles', [p.toJson()]);
          await storage.write('textScale', 2.0);
          await storage.write('darkMode', dark);
          await storage.write('highContrast', dark);
        });
        final container = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
        addTearDown(container.dispose);

        // Keep the place in our code where each layout error starts, so a failure says what to fix.
        final problems = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          final at = d.toString().split('\n').where((l) => l.contains('/lib/features/')).map((l) => l.trim());
          problems.add('${d.exceptionAsString().split('\n').first} ${at.take(2).join(' ; ')}');
        };
        addTearDown(() => FlutterError.onError = old);

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AiExerciseApp()));
        await tester.pump(const Duration(seconds: 1));
        container.read(routerProvider).go(route);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        for (final (name, guideline) in [
          ('Tap target too small', androidTapTargetGuideline),
          ('Control without a label', labeledTapTargetGuideline),
          ('Text contrast too low', textContrastGuideline),
        ]) {
          final r = await guideline.evaluate(tester);
          if (!r.passed) problems.add('$name: ${(r.reason ?? '').split('\n').take(3).join(' ')}');
        }

        // Scroll down the page so overflows further down are caught too.
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty) {
          for (var i = 0; i < 12; i++) {
            await tester.drag(scrollable.first, const Offset(0, -600), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 300));
          }
        }
        semantics.dispose();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
        FlutterError.onError = old;
        expect(problems, isEmpty);
      });
    }
  }
}
