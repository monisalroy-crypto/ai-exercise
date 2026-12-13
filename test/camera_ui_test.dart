import 'package:ai_exercise/features/workout/form_check_screen.dart';
import 'package:ai_exercise/pose/camera_setup.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('setup guide lists what to fix and can be skipped', (tester) async {
    var skipped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SetupGuideCard(
            hint: 'Stand side-on to the camera.',
            items: const [SetupItem('Body in view', true, ''), SetupItem('Distance', false, 'Come a little closer')],
            onSkip: () => skipped = true,
          ),
        ),
      ),
    );
    expect(find.text('Get set up'), findsOneWidget);
    expect(find.text('Body in view'), findsOneWidget);
    expect(find.text('Distance: Come a little closer'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    expect(skipped, isTrue);
  });

  test('range line shows progress since the first time', () {
    final first = RangeCalibration(low: 120, high: 170, date: DateTime(2026, 12, 1));
    final now = RangeCalibration(low: 100, high: 172, date: DateTime(2026, 12, 13));
    expect(rangeLine([first], usingPersonal: true), 'Your range: 50° of movement. Counting reps to your range.');
    expect(rangeLine([first, now], usingPersonal: false), 'Your range: 72° of movement (first time 50° on 1 Dec).');
  });
}
