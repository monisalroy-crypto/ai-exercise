import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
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
      if (hasFrontView(id)) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ExerciseDemo(key: ValueKey('$id-front'), exerciseId: id, initialFront: true),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull, reason: '$id front');
      }
    }
  });

  test('every demo frame has a head, body, two arms and two legs', () {
    for (final e in exerciseLibrary.where((e) => hasDemo(e.id))) {
      for (final f in demoFramesFor(e.id)) {
        for (final j in demoJoints) {
          expect(f.containsKey(j), isTrue, reason: '${e.id} missing $j');
        }
      }
    }
  });

  test('exercises that use equipment draw it', () {
    for (final e in exerciseLibrary.where((e) => hasDemo(e.id) && e.equipment != Equipment.none)) {
      expect(demoEquipmentFor(e.id), isNotNull, reason: e.id);
    }
    expect(demoEquipmentFor('goblet_squat'), 'dumbbell');
    expect(demoEquipmentFor('band_row'), 'band');
  });

  test('standing and seated moves have a front view; jumping jacks has its own', () {
    expect(hasFrontView('jumping_jacks'), isTrue);
    expect(hasFrontView('squat'), isTrue);
    expect(hasFrontView('seated_march'), isTrue);
    expect(hasFrontView('plank'), isFalse); // only makes sense from the side
    final jj = frontFramesFor('jumping_jacks');
    expect(jj.last['anR']!.dx, lessThan(jj.first['anR']!.dx)); // feet jump apart
  });

  test('bird dog keeps a hand and a knee on the floor', () {
    for (final f in demoFramesFor('bird_dog')) {
      final onFloor = [f['wr']!, f['wr2']!, f['kn']!, f['kn2']!].where((o) => o.dy >= 0.89);
      expect(onFloor.length, greaterThanOrEqualTo(2));
    }
  });

  test('form-check exercises have a demo, apart from known gaps', () {
    // Camera checks were added for these before their animations exist.
    const noDemoYet = {
      'band_face_pull',
      'dead_hang',
      'band_pull_apart',
      'side_leg_raise',
      'clamshell',
      'chair_dip',
      'side_plank',
      'stick_shoulder_raise',
      'band_chest_fly',
      'db_side_bend',
      'band_pallof_press',
      'band_clamshell',
      'step_dip',
      'step_down',
      'single_leg_bridge',
      'db_renegade_row',
      'band_single_arm_press',
      'band_triceps_pushdown',
      'bar_assisted_hang',
      'incline_plank',
    };
    for (final e in exerciseLibrary.where((e) => e.formCheck != null && !noDemoYet.contains(e.id))) {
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
