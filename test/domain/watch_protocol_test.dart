import 'dart:io';

import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/watch_protocol.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p() => Profile(
  id: 'p1',
  name: 'T',
  age: 40,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 65,
  goal: Goal.buildStrength,
  daysPerWeek: 7,
  safetyAnswers: healthCheckAllNo,
);

void main() {
  test('phone and watch use the one shared protocol package', () {
    const shared = "export 'package:watch_protocol/watch_protocol.dart';";
    expect(File('wear/lib/protocol.dart').readAsStringSync(), contains(shared));
    expect(File('lib/domain/watch_protocol.dart').readAsStringSync(), contains(shared));
    expect(File('wear/pubspec.yaml').readAsStringSync(), contains('path: ../packages/watch_protocol'));
  });

  test('today\'s session for the watch matches the phone plan, with rest', () {
    final profile = _p();
    final plan = PlanBuilder().build(profile);
    final now = DateTime(2026, 12, 14);
    final s = watchSessionFor(profile, plan, (tools: null, easyWeekEvery: null, rest: const {}, grouping: 'one'), now)!;
    final day = plan.forWeekday(now.weekday);
    expect(s.day, '2026-12-14');
    expect(s.person, 'p1');
    expect(s.items.map((i) => i.id), day.all.map((p) => p.exercise.id));
    for (final i in s.items) {
      expect(i.reps != null || i.seconds != null, isTrue);
      expect(i.restSeconds, inInclusiveRange(15, 300));
    }
    final back = WatchSession.fromJson(s.toJson())!;
    expect(back.items.length, s.items.length);
  });

  test('a plan on hold sends nothing to do', () {
    final s = watchSessionFor(
      _p(),
      const WeeklyPlan(days: [], notes: ['Doctor first'], gentleOnly: true, blocked: true),
      (tools: null, easyWeekEvery: null, rest: const {}, grouping: 'one'),
      DateTime(2026, 12, 14),
    )!;
    expect(s.items, isEmpty);
    expect(s.title, contains('On hold'));
  });
}
