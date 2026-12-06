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
}
