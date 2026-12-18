import 'package:ai_exercise/domain/micro_workouts.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/scroll_swap.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({int age = 35, bool seated = false, Set<String> conditions = const {}}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.female,
  heightCm: 165,
  weightKg: 65,
  goal: Goal.generalFitness,
  daysPerWeek: 3,
  seatedOnly: seated,
  conditionIds: conditions,
);

void main() {
  group('micro workouts', () {
    test('every move id exists in the library', () {
      for (final w in microWorkouts) {
        for (final chain in w.chains) {
          for (final id in chain) {
            expect(exercisesById[id], isNotNull, reason: '${w.id}: $id');
          }
        }
      }
    });

    test('each lasts 60 to 120 seconds for an adult, child and older person', () {
      for (final p in [person(), person(age: 9), person(age: 75)]) {
        final suits = suitsPerson(p);
        for (final w in microWorkouts) {
          expect(microFits(w, suits), isTrue, reason: '${w.id} age ${p.age}');
          final s = microSeconds(w, suits);
          expect(s, inInclusiveRange(60, 120), reason: '${w.id} age ${p.age}: $s s');
        }
      }
    });

    test('seated-only people get chair moves only, including in the standing routines', () {
      final suits = suitsPerson(person(seated: true));
      for (final w in microWorkouts.where((w) => w.id != 'bed')) {
        for (final m in microMovesFor(w, suits)) {
          expect(suits(m.exercise), isTrue);
        }
        expect(microFits(w, suits), isTrue, reason: w.id);
      }
      final two = microMovesFor(microWorkoutById('two_min')!, suits).map((m) => m.exercise.id);
      expect(two, isNot(contains('squat')));
      expect(two, contains('seated_march'));
    });

    test('no-get-up routines never ask the person to stand', () {
      for (final w in microWorkouts.where((w) => w.noGetUp)) {
        for (final m in microMovesFor(w, suitsPerson(person()))) {
          expect(['march', 'squat', 'sit_to_stand', 'calf_raise', 'wall_pushup'], isNot(contains(m.exercise.id)));
        }
      }
    });

    test('length label', () {
      expect(microLengthLabel(60), '1 min');
      expect(microLengthLabel(120), '2 min');
      expect(microLengthLabel(80), '80 sec');
    });
  });

  group('scroll swap settings', () {
    test('round-trips through storage and ignores junk', () {
      final p = ScrollSwapPrefs(
        nudgeOn: true,
        nudgeAfter: 30,
        maxPerDay: 2,
        quietFrom: 23 * 60,
        quietTo: 6 * 60,
        apps: const {'com.example'},
        moments: [presetMoments.first.copyWith(minutes: 8 * 60)],
        swaps: const {'2026-12-18': 2},
      );
      final back = ScrollSwapPrefs.fromJson(p.toJson());
      expect(back.toJson(), p.toJson());
      final junk = ScrollSwapPrefs.fromJson({
        'nudgeAfter': 'x',
        'maxPerDay': 99,
        'moments': [1, {}],
        'apps': [3],
      });
      expect(junk.nudgeAfter, 20);
      expect(junk.maxPerDay, 10);
      expect(junk.moments, isEmpty);
      expect(junk.apps, isEmpty);
      expect(ScrollSwapPrefs.fromJson(null).nudgeOn, isFalse);
    });

    test('quiet time works across midnight and can be off', () {
      const p = ScrollSwapPrefs(quietFrom: 22 * 60 + 30, quietTo: 7 * 60);
      expect(p.isQuiet(23 * 60), isTrue);
      expect(p.isQuiet(3 * 60), isTrue);
      expect(p.isQuiet(7 * 60), isFalse);
      expect(p.isQuiet(12 * 60), isFalse);
      const day = ScrollSwapPrefs(quietFrom: 9 * 60, quietTo: 17 * 60);
      expect(day.isQuiet(10 * 60), isTrue);
      expect(day.isQuiet(18 * 60), isFalse);
      expect(const ScrollSwapPrefs(quietFrom: 0, quietTo: 0).isQuiet(0), isFalse);
    });

    test('swaps count by week and old days are dropped', () {
      var p = const ScrollSwapPrefs(swaps: {'2026-01-01': 4, '2026-12-14': 1});
      final thu = DateTime(2026, 12, 17, 20);
      p = p.addSwap(thu).addSwap(thu);
      expect(p.swaps.containsKey('2026-01-01'), isFalse);
      expect(p.swaps['2026-12-17'], 2);
      expect(p.swapsThisWeek(thu), 3); // Mon 14 to Sun 20 December
      expect(p.swapsThisWeek(DateTime(2026, 12, 21)), 0);
    });

    test('every swap moment offers a no-get-up move with its own notification id', () {
      final ids = {for (final m in presetMoments) momentNotificationId(m.id)};
      expect(ids.length, presetMoments.length);
      expect(ids, everyElement(inInclusiveRange(40, 49)));
      expect(allMomentNotificationIds.toSet(), ids);
      for (final m in presetMoments) {
        expect(microWorkoutById(m.microId)?.noGetUp, isTrue, reason: m.id);
      }
      final t = momentText(presetMoments.last, 'sofa moves');
      expect(t.body, contains("don't need to get up"));
    });
  });
}
