import 'dart:math';

import 'package:ai_exercise/domain/alone_check.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/fitness_check.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/motion.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gravity seen by a phone along the thigh at [deg] from upright.
List<double> thigh(double deg) {
  final r = deg * pi / 180;
  return [0, 9.81 * cos(r), 9.81 * sin(r)];
}

void main() {
  test('pocket counter counts sit-to-stands from thigh angle', () {
    final c = PocketRepCounter(pocketMoves['sit_to_stand']!);
    var t = DateTime(2026);
    void feed(double deg, int n) {
      for (var i = 0; i < n; i++) {
        final g = thigh(deg);
        c.add(g[0], g[1], g[2], t);
        t = t.add(const Duration(milliseconds: 20));
      }
    }

    feed(0, 30); // standing still sets the start
    expect(c.ready, isTrue);
    for (var rep = 0; rep < 5; rep++) {
      feed(85, 40); // sitting
      feed(0, 40); // standing
    }
    expect(c.reps, 5);
    // Small wobbles don't count.
    feed(15, 20);
    feed(0, 20);
    expect(c.reps, 5);
  });

  test('knee lifts are doubled for both legs', () {
    final c = PocketRepCounter(pocketMoves['march']!);
    var t = DateTime(2026);
    for (var i = 0; i < 20; i++) {
      final g = thigh(0);
      c.add(g[0], g[1], g[2], t = t.add(const Duration(milliseconds: 20)));
    }
    for (var rep = 0; rep < 3; rep++) {
      for (final d in [50.0, 0.0]) {
        for (var i = 0; i < 25; i++) {
          final g = thigh(d);
          c.add(g[0], g[1], g[2], t = t.add(const Duration(milliseconds: 20)));
        }
      }
    }
    expect(c.reps, 6);
  });

  test('every pocket move is a real exercise', () {
    for (final id in pocketMoves.keys) {
      expect(exercisesById[id], isNotNull, reason: id);
    }
  });

  test('sway meter: still is low, wobbly is higher, a step stops it', () {
    SwayMeter run(double size, {bool step = false}) {
      final m = SwayMeter();
      var t = DateTime(2026);
      for (var i = 0; i < 300; i++) {
        final s = step && i == 200 ? 6.0 : size * sin(i / 3);
        m.add(s, 0, s / 2, t = t.add(const Duration(milliseconds: 20)));
      }
      return m;
    }

    final still = run(0.05).score!;
    final wobbly = run(0.4).score!;
    expect(still, lessThan(wobbly));
    final stepped = run(0.1, step: true);
    expect(stepped.stopped, isTrue);
    expect(stepped.heldSeconds, closeTo(4.0, 0.1));
    expect(swayChange(10, null), contains('First'));
    expect(swayChange(10, 20), contains('Steadier'));
    expect(swayChange(30, 20), contains('More sway'));
    expect(swayChange(21, 20), contains('same'));
  });

  test('fitness check: direction of better, due date, latest two', () {
    final chair = fitnessTests.firstWhere((t) => t.id == 'chair_stand');
    final go = fitnessTests.firstWhere((t) => t.id == 'up_and_go');
    expect(fitnessChange(chair, 14, 12), contains('Better'));
    expect(fitnessChange(go, 5.0, 6.0), contains('Better'));
    expect(fitnessChange(go, 6.0, 5.0), contains('Lower'));
    expect(fitnessChange(go, 5.1, 5.0), contains('same'));
    final d = DateTime(2026, 1, 1);
    final ms = [
      Measurement(id: '1', date: d, name: chair.measurement, value: 10, unit: 'times'),
      Measurement(id: '2', date: d.add(const Duration(days: 90)), name: chair.measurement, value: 12, unit: 'times'),
      Measurement(id: '3', date: d, name: 'Knee bend', value: 100, unit: 'degrees'),
    ];
    expect(nextFitnessCheck(ms), d.add(const Duration(days: 90 + 84)));
    final (last, before) = latestTwo(ms, chair);
    expect(last!.value, 12);
    expect(before!.value, 10);
    expect(fitnessTests, hasLength(6));
  });

  test('alone check: deadline and message', () {
    const prefs = AloneCheckPrefs(on: true, graceMinutes: 15);
    final start = DateTime(2026, 1, 1, 9, 5);
    expect(aloneDeadline(start, const Duration(minutes: 30), prefs), DateTime(2026, 1, 1, 9, 50));
    final msg = aloneMessage(name: 'Gran', started: start, what: 'a workout');
    expect(msg, contains('Gran started a workout alone at 09:05'));
    expect(AloneCheckPrefs.fromJson({'on': true, 'grace': 500}).graceMinutes, 60);
    expect(AloneCheckPrefs.fromJson(null).on, isFalse);
  });
}
