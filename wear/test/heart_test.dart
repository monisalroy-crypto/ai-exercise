import 'package:ai_exercise_watch/protocol.dart';
import 'package:ai_exercise_watch/workout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const s = WatchSession(
    day: '2026-12-14',
    title: 'Legs',
    person: 'p1',
    items: [WatchItem(id: 'squat', name: 'Squat', sets: 1, reps: 10, restSeconds: 0)],
  );

  test('heart rate average and peak go to the phone, impossible values ignored', () {
    final w = WatchWorkout(s, now: DateTime(2026, 12, 14, 9));
    w.heart.addAll([90, 110, 0, 250, 130]);
    w.setDone();
    final f = w.result(DateTime(2026, 12, 14, 9, 10), 'x');
    expect(f.heartAvg, 110);
    expect(f.heartMax, 130);
    final back = WatchFinished.fromJson(f.toJson())!;
    expect(back.heartAvg, 110);
    expect(back.heartMax, 130);
  });

  test('no readings means no heart rate', () {
    final w = WatchWorkout(s)..setDone();
    final f = w.result(DateTime.now(), 'y');
    expect(f.heartAvg, isNull);
    expect(f.toJson().containsKey('heartAvg'), isFalse);
  });
}
