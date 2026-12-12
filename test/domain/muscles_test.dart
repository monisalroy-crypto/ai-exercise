import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/muscles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every library exercise is mapped to muscles or deliberately left out', () {
    for (final e in exerciseLibrary) {
      expect(musclesFor.containsKey(e.id) || unmappedExercises.contains(e.id), isTrue, reason: e.id);
    }
    for (final id in musclesFor.keys) {
      expect(exercisesById.containsKey(id), isTrue, reason: 'unknown id $id');
    }
  });

  test('sets add up per muscle within the week only', () {
    final logs = [
      WorkoutLog(id: '1', date: DateTime(2026, 12, 1), exerciseIds: const ['squat', 'band_row']),
      WorkoutLog(id: '2', date: DateTime(2026, 11, 20), exerciseIds: const ['pushup']),
    ];
    final s = muscleSets(logs, DateTime(2026, 11, 30), DateTime(2026, 12, 7));
    expect(s[MuscleGroup.legs], exercisesById['squat']!.sets);
    expect(s[MuscleGroup.back], exercisesById['band_row']!.sets);
    expect(s[MuscleGroup.chest], 0);
  });

  test('muscles worked hard in the past 48 hours are recovering; stretches do not count', () {
    final now = DateTime(2026, 12, 10, 18);
    final logs = [
      WorkoutLog(id: '1', date: DateTime(2026, 12, 9, 18), exerciseIds: const ['squat']),
      WorkoutLog(id: '2', date: DateTime(2026, 12, 5), exerciseIds: const ['pushup']),
    ];
    expect(exercisesById['squat']!.category, ExerciseCategory.strength);
    final r = recoveringMuscles(logs, now);
    expect(r, contains(MuscleGroup.legs));
    expect(r, isNot(contains(MuscleGroup.chest)));
    expect(recoveringMuscles(logs, DateTime(2026, 12, 12, 19)), isEmpty);
  });

  test('training load ratio waits for 4 weeks of history and flags big jumps', () {
    final now = DateTime(2026, 12, 29);
    expect(
      loadRatio([WorkoutLog(id: 'a', date: DateTime(2026, 12, 20), exerciseIds: const [], minutes: 30)], now),
      isNull,
    );
    WorkoutLog s(int day, int min) =>
        WorkoutLog(id: '$day', date: DateTime(2026, 12, day), exerciseIds: const [], minutes: min, rpe: 5);
    final steady = [s(1, 30), s(3, 30), s(8, 30), s(15, 30), s(22, 30), s(23, 30)];
    final steadyRatio = loadRatio([
      WorkoutLog(id: 'x', date: DateTime(2026, 11, 20), exerciseIds: const []),
      ...steady,
    ], now);
    expect(steadyRatio, isNotNull);
    expect(loadMessage(steadyRatio), isNull);
    final spike = [...steady, s(26, 60), s(27, 60), s(28, 60)];
    expect(
      loadMessage(loadRatio([WorkoutLog(id: 'x', date: DateTime(2026, 11, 20), exerciseIds: const []), ...spike], now)),
      contains('harder'),
    );
  });
}
