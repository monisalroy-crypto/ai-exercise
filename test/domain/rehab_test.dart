import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/questionnaires.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('back questionnaire: 24 items, score and meaningful change', () {
    expect(rmdqItems, hasLength(24));
    expect(rmdqScore([true, false, true]), 2);
    expect(rmdqMeaningful(10, 7), isTrue);
    expect(rmdqMeaningful(10, 9), isFalse);
    expect(rmdqMeaningful(4, 2), isTrue); // 50% drop
    expect(rmdqChange(8, 12), contains('Up 4'));
  });

  test('sides: names, split and gap', () {
    expect(withSide('Knee bend', Side.left), 'Knee bend (left)');
    expect(splitSide('Knee bend (right)'), ('Knee bend', Side.right));
    expect(splitSide('Knee bend'), ('Knee bend', Side.both));
    expect(sideGap('Knee bend', 95, 120, 'degrees'), contains('left side is 21% behind'));
    expect(sideGap('Knee bend', 118, 120, 'degrees'), contains('about the same'));
    expect(sideGap('Stair', 12, 9, 'seconds', higherIsBetter: false), contains('left side'));
    expect(saneName(BodyArea.knee, Side.left), 'Knee rating (left)');
  });

  test('one-side-at-a-time exercises are spotted', () {
    final sided = exerciseLibrary.where(oneSideAtATime).map((e) => e.name).toList();
    expect(sided, isNotEmpty);
    expect(oneSideAtATime(exercisesById['db_row']!), isTrue);
  });

  test('side reps survive saving', () {
    final l = WorkoutLog(
      id: '1',
      date: DateTime(2026),
      exerciseIds: const ['x'],
      sideReps: const {
        'x': {
          'left': [8, 8],
          'right': [10, 10],
        },
      },
    );
    expect(WorkoutLog.fromJson(l.toJson()).sideReps['x']?['left'], [8, 8]);
  });
}
