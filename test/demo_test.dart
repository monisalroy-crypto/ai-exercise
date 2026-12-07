import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/features/library/exercise_demo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every demo animates without errors', (tester) async {
    final ids = exerciseLibrary.map((e) => e.id).where(hasDemo).toList();
    expect(ids.length, greaterThanOrEqualTo(15));
    for (final id in ids) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ExerciseDemo(exerciseId: id)),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(tester.takeException(), isNull, reason: id);
    }
  });

  test('all form-check exercises have a demo', () {
    for (final e in exerciseLibrary.where((e) => e.formCheck != null)) {
      expect(hasDemo(e.id), isTrue, reason: e.id);
    }
  });

  test('seated exercises are shown on a chair', () {
    // These say "sit or lie" / "sit or stand", so another position is fine.
    const either = {'quad_set', 'scap_squeeze'};
    for (final e in exerciseLibrary.where((e) => e.seated && hasDemo(e.id) && !either.contains(e.id))) {
      expect(demoPropFor(e.id), 'chair', reason: e.id);
    }
  });
}
