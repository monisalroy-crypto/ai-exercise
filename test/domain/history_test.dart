import 'package:ai_exercise/domain/history.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorkoutLog log(int day, Map<String, int> amounts, {Map<String, int> form = const {}}) => WorkoutLog(
    id: '$day',
    date: DateTime(2026, 12, day),
    exerciseIds: amounts.keys.toList(),
    amounts: amounts,
    formScores: form,
  );

  test('history groups by exercise with bests', () {
    final h = historyFrom([
      log(1, {'squat': 10}),
      log(3, {'squat': 12, 'plank': 30}, form: {'squat': 90}),
    ]);
    final squat = h.firstWhere((x) => x.exerciseId == 'squat');
    expect(squat.dates.length, 2);
    expect(squat.bestAmount, 12);
    expect(squat.bestForm, 90);
    expect(h.first.last, DateTime(2026, 12, 3));
  });

  test('new bests only when beating an earlier session', () {
    final earlier = [
      log(1, {'squat': 10, 'plank': 30}),
    ];
    expect(newBestsIn(log(2, {'squat': 12, 'plank': 30, 'lunge': 8}), earlier), ['squat']);
  });
}
