import 'dart:async';

import 'package:ai_exercise_watch/main.dart';
import 'package:ai_exercise_watch/protocol.dart';
import 'package:ai_exercise_watch/workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;

WatchSession session(String day) => WatchSession(
  day: day,
  title: 'Legs',
  person: 'p1',
  items: const [
    WatchItem(id: 'squat', name: 'Squat', sets: 2, reps: 10, restSeconds: 3),
    WatchItem(id: 'plank', name: 'Plank', sets: 1, seconds: 2, restSeconds: 0),
  ],
);

class FakeData implements WatchData {
  FakeData(this.s);
  final WatchSession? s;
  final sent = <WatchFinished>[];
  @override
  Future<WatchSession?> session() async => s;
  @override
  Stream<WatchSession?> sessions() => const Stream.empty();
  @override
  Future<void> sendFinished(WatchFinished f) async => sent.add(f);
  @override
  Stream<String> buzzes() => const Stream.empty();
}

void main() {
  test('steps through sets, rests and holds', () {
    final w = WatchWorkout(session('2026-12-13'), now: DateTime(2026, 12, 13, 9));
    expect(w.setLine, 'Set 1 of 2 · 10 reps');
    w.setDone();
    expect(w.stage, Stage.rest);
    expect(w.remaining, 3);
    w.addRest(15);
    expect(w.remaining, 18);
    w.skipRest();
    expect((w.stage, w.set), (Stage.exercise, 2));
    w.setDone();
    for (var i = 0; i < 3; i++) {
      w.tick();
    }
    expect((w.stage, w.item, w.setLine), (Stage.exercise, 1, 'Set 1 of 1 · hold 2 s'));
    w.startHold();
    expect(w.tick(), isFalse);
    expect(w.tick(), isTrue);
    expect(w.stage, Stage.finished);
    final r = w.result(DateTime(2026, 12, 13, 9, 7, 30), 'x');
    expect(r.setsDone, {'squat': 2, 'plank': 1});
    expect(r.minutes, 8);
    expect(r.person, 'p1');
  });

  test('skipping leaves the exercise out of the log', () {
    final w = WatchWorkout(session('2026-12-13'));
    w.skipExercise();
    w.skipExercise();
    expect(w.stage, Stage.finished);
    expect(w.setsDone, isEmpty);
  });

  test('protocol round trip and bad data', () {
    final s = session('2026-12-13');
    final back = WatchSession.fromJson(s.toJson())!;
    expect(back.items.length, 2);
    expect(back.items.last.seconds, 2);
    expect(WatchSession.fromJson({'v': 99}), isNull);
    expect(WatchItem.fromJson({'id': 'a', 'name': 'A', 'sets': 1}), isNull, reason: 'needs reps or seconds');
    final f = WatchFinished(id: 'i', date: DateTime(2026), minutes: 5, setsDone: const {'a': 2}, person: 'p');
    expect(WatchFinished.fromJson(f.toJson())!.setsDone, {'a': 2});
  });

  testWidgets('asks to open the phone app when there is no session for today', (tester) async {
    await tester.pumpWidget(WatchApp(link: FakeData(session('2020-01-01'))));
    await tester.pump();
    expect(find.textContaining('Open AI Exercise on your phone'), findsOneWidget);
  });

  testWidgets('runs a session and sends it to the phone', (tester) async {
    final data = FakeData(session(dayKey(DateTime.now())));
    tester.view.physicalSize = const Size(456, 456);
    tester.view.devicePixelRatio = 2.4;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(WatchApp(link: data));
    await tester.pump();
    expect(find.text('Legs'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsOneWidget);
    await tester.tap(find.text('Set done'));
    await tester.pump();
    expect(find.text('Rest'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.tap(find.text('Set done'));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(find.text('Plank'), findsOneWidget);
    await tester.tap(find.text('Start 2 s'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Well done'), findsOneWidget);
    await tester.pump();
    expect(data.sent.single.setsDone, {'squat': 2, 'plank': 1});
    await tester.ensureVisible(find.text('Close'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    unawaited(Future<void>.value());
  });
}
