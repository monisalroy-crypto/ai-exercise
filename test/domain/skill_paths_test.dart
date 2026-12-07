import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/skill_paths.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog log(int day, List<String> ids) => WorkoutLog(id: '$day', date: DateTime(2026, 12, day), exerciseIds: ids);

void main() {
  test('every path step is a real exercise, easiest first', () {
    for (final p in skillPaths) {
      for (final id in p.steps) {
        expect(exercisesById.containsKey(id), isTrue, reason: '${p.id} $id');
      }
      final levels = [for (final id in p.steps) exercisesById[id]!.level];
      for (var i = 1; i < levels.length; i++) {
        expect(levels[i], greaterThanOrEqualTo(levels[i - 1]), reason: p.id);
      }
    }
  });

  test('a step is done after 3 separate days and opens the next', () {
    final push = skillPaths.firstWhere((p) => p.id == 'push');
    bool all(Exercise _) => true;
    final twice = sessionsPerExercise([
      log(1, ['wall_pushup']),
      log(1, ['wall_pushup']), // same day counts once
      log(2, ['wall_pushup']),
    ]);
    expect(pathProgress(push, twice, all).map((s) => s.state), [RungState.current, RungState.locked, RungState.locked]);
    final three = sessionsPerExercise([
      log(1, ['wall_pushup']),
      log(2, ['wall_pushup']),
      log(3, ['wall_pushup']),
    ]);
    expect(pathProgress(push, three, all).map((s) => s.state), [RungState.done, RungState.current, RungState.locked]);
  });

  test('steps that do not suit the person never open; pain pauses new steps', () {
    final push = skillPaths.firstWhere((p) => p.id == 'push');
    final three = {'wall_pushup': 3, 'knee_pushup': 3};
    final noFloor = pathProgress(push, three, (e) => !e.traits.contains(Trait.floorWork));
    expect(noFloor.map((s) => s.state), [RungState.done, RungState.notForYou, RungState.notForYou]);

    final paused = pathProgress(push, {'wall_pushup': 3}, (_) => true, paused: true);
    expect(paused[1].state, RungState.locked);
  });
}
