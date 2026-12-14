import 'package:ai_exercise_watch/protocol.dart';
import 'package:ai_exercise_watch/tile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const s = WatchSession(
    day: '2026-12-14',
    title: 'Legs',
    person: 'p1',
    items: [WatchItem(id: 'squat', name: 'Squat', sets: 2, reps: 10, restSeconds: 30)],
  );

  test('tile shows today\'s session', () {
    final t = tileText(s, done: false);
    expect(t.day, '2026-12-14');
    expect(t.title, 'Legs');
    expect(t.line, '1 exercise. Tap to start.');
  });

  test('tile says done after the session', () {
    expect(tileText(s, done: true).title, 'Done today');
  });

  test('tile says rest day when there is nothing to do', () {
    const rest = WatchSession(day: '2026-12-14', title: 'Rest', person: 'p1', items: []);
    expect(tileText(rest, done: false).title, 'Rest day');
  });

  test('updateTile fails quietly without the watch', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await updateTile(s);
  });
}
