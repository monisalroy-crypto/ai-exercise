import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/gym.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Exercise _ex(String id, {ExerciseCategory c = ExerciseCategory.strength, int sets = 3}) =>
    Exercise(id: id, name: id, category: c, steps: const [], sets: sets, reps: 10);

WorkoutLog _log(
  DateTime d,
  String id, {
  List<double> kg = const [],
  List<int> reps = const [],
  List<int> rir = const [],
  int? form,
  String? effort,
}) => WorkoutLog(
  id: '$d',
  date: d,
  exerciseIds: [id],
  loadsKg: {id: kg},
  setReps: {id: reps},
  setRir: {id: rir},
  formScores: {id: ?form},
  effort: {id: ?effort},
);

void main() {
  group('session order', () {
    final items = [
      PlannedExercise(_ex('warm', c: ExerciseCategory.mobility, sets: 1)),
      PlannedExercise(_ex('a')),
      PlannedExercise(_ex('b', sets: 2)),
      PlannedExercise(_ex('c')),
      PlannedExercise(_ex('cool', c: ExerciseCategory.mobility, sets: 1)),
    ];

    test('one at a time keeps every set of an exercise together', () {
      final o = sessionOrder(items, Grouping.oneAtATime);
      expect(o.map((s) => s.item).toList(), [0, 1, 1, 1, 2, 2, 3, 3, 3, 4]);
      final g = groupsFor(items, Grouping.oneAtATime);
      expect(restAfter(o, 1, g), isTrue); // a set 1 -> a set 2
      expect(restAfter(o, 3, g), isFalse); // a set 3 -> b
    });

    test('superset pairs neighbours and rests only after each round', () {
      final o = sessionOrder(items, Grouping.superset);
      expect(
        [for (final s in o) '${s.item}.${s.set}'],
        ['0.1', '1.1', '2.1', '1.2', '2.2', '1.3', '3.1', '3.2', '3.3', '4.1'],
      );
      final g = groupsFor(items, Grouping.superset);
      expect(restAfter(o, 1, g), isFalse); // a -> b, no rest
      expect(restAfter(o, 2, g), isTrue); // end of round
      expect(restAfter(o, 5, g), isFalse); // a's last set -> c (new group)
    });

    test('circuit goes round all strength moves; warm-up and stretches stay outside', () {
      final o = sessionOrder(items, Grouping.circuit);
      expect([for (final s in o) s.item], [0, 1, 2, 3, 1, 2, 3, 1, 3, 4]);
      expect(o.length, sessionOrder(items, Grouping.oneAtATime).length);
    });
  });

  group('weight suggestion', () {
    final d = DateTime(2026, 12, 1);
    test('heavier only with all reps done and 2+ to spare', () {
      final s = suggestWeight(
        [
          _log(d, 'x', kg: [10, 10, 10], reps: [10, 10, 10], rir: [3, 2, 2]),
        ],
        'x',
        plannedReps: 10,
        stepKg: 1,
      )!;
      expect(s.change, 1);
      expect(s.kg, 11);
    });
    test('never heavier when not allowed (safe mode, under 16, gentle plans)', () {
      final s = suggestWeight(
        [
          _log(d, 'x', kg: [10], reps: [10], rir: [4]),
        ],
        'x',
        plannedReps: 10,
        stepKg: 1,
        allowHeavier: false,
      )!;
      expect(s.kg, 10);
      expect(s.change, 0);
    });
    test('lighter when form slipped or reps fell short', () {
      expect(
        suggestWeight(
          [
            _log(d, 'x', kg: [20], reps: [10], form: 55),
          ],
          'x',
          plannedReps: 10,
          stepKg: 1,
        )!.change,
        -1,
      );
      expect(
        suggestWeight(
          [
            _log(d, 'x', kg: [20, 20], reps: [7, 6]),
          ],
          'x',
          plannedReps: 10,
          stepKg: 1,
        )!.kg,
        18,
      );
    });
    test('easy week is about 10% lighter', () {
      expect(
        suggestWeight(
          [
            _log(d, 'x', kg: [20], reps: [10]),
          ],
          'x',
          plannedReps: 10,
          stepKg: 1,
          easyWeek: true,
        )!.kg,
        18,
      );
    });
    test('no suggestion without a past weight', () {
      expect(suggestWeight(const [], 'x', plannedReps: 10, stepKg: 1), isNull);
    });
  });

  test('drop and warm-up set weights', () {
    expect(dropSetKg(20, 1), 16);
    expect(dropSetKg(2, 1), 1);
    expect(warmUpSetKg(20, 1), 10);
  });

  group('plateau', () {
    final now = DateTime(2026, 12, 13);
    test('flags no improvement over 3+ weeks', () {
      final logs = [
        for (final days in [35, 28, 21, 10, 3])
          _log(
            now.subtract(Duration(days: days)),
            'x',
            kg: [20],
            reps: [8],
          ),
      ];
      expect(plateauedExercises(logs, now: now), ['x']);
    });
    test('improving is not a plateau', () {
      final logs = [
        for (final (i, days) in [35, 28, 21, 10, 3].indexed)
          _log(
            now.subtract(Duration(days: days)),
            'x',
            kg: [20.0 + i],
            reps: [8],
          ),
      ];
      expect(plateauedExercises(logs, now: now), isEmpty);
    });
    test('too few sessions is not a plateau', () {
      final logs = [
        for (final days in [21, 3])
          _log(
            now.subtract(Duration(days: days)),
            'x',
            kg: [20],
            reps: [8],
          ),
      ];
      expect(plateauedExercises(logs, now: now), isEmpty);
    });
  });

  group('easy weeks', () {
    test('every 4th training week, not before', () {
      final start = DateTime(2026, 11, 2); // a Monday
      final logs = [
        WorkoutLog(id: '1', date: start, exerciseIds: const ['x']),
      ];
      expect(isEasyWeek(logs, start.add(const Duration(days: 7)), 4), isFalse);
      expect(isEasyWeek(logs, start.add(const Duration(days: 21)), 4), isTrue);
      expect(isEasyWeek(logs, start.add(const Duration(days: 28)), 4), isFalse);
      expect(isEasyWeek(logs, start.add(const Duration(days: 21)), 0), isFalse);
    });
    test('halves strength sets and adds a note', () {
      final p = Profile(
        id: 'p',
        name: 'T',
        age: 35,
        sex: Sex.male,
        heightCm: 180,
        weightKg: 80,
        goal: Goal.buildStrength,
        daysPerWeek: 3,
        safetyAnswers: healthCheckAllNo,
      );
      final plan = PlanBuilder().build(p);
      final easy = applyEasyWeek(plan);
      expect(easy.notes.first, easyWeekNote);
      for (final (i, d) in plan.days.indexed) {
        for (final (j, m) in d.main.indexed) {
          final before = m.sets ?? m.exercise.sets;
          final after = easy.days[i].main[j].sets ?? easy.days[i].main[j].exercise.sets;
          if (m.exercise.category == ExerciseCategory.strength) {
            expect(after, lessThanOrEqualTo(before));
            expect(after, greaterThanOrEqualTo(1));
          }
        }
      }
    });
    test('off by default for under-16s', () {
      final kid = Profile(
        id: 'k',
        name: 'K',
        age: 12,
        sex: Sex.female,
        heightCm: 150,
        weightKg: 40,
        goal: Goal.generalFitness,
        daysPerWeek: 3,
        safetyAnswers: healthCheckAllNo,
      );
      expect(defaultEasyWeekEvery(kid), 0);
      expect(gymToolsAllowed(kid), isFalse);
    });
  });

  group('own exercises', () {
    test('round trip and safety traits apply', () {
      final m = MyExercise(
        id: '${myExercisePrefix}1',
        name: 'Leg press',
        category: ExerciseCategory.strength,
        reps: 12,
        traits: const {Trait.kneeLoad, Trait.deepKneeBend},
      );
      final back = MyExercise.fromJson(m.toJson())!;
      expect(back.name, 'Leg press');
      expect(back.traits, m.traits);
      registerMyExercises([back]);
      expect(exercisesById['${myExercisePrefix}1']?.name, 'Leg press');
      expect(exercisesById['${myExercisePrefix}1']?.minAge, 13);
      registerMyExercises(const []);
      expect(exercisesById['${myExercisePrefix}1'], isNull);
    });
    test('bad data is ignored', () {
      expect(MyExercise.fromJson({'id': 'squat', 'name': 'x'}), isNull);
      expect(MyExercise.fromJson({'id': 'my_1', 'name': ' '}), isNull);
    });
    test('a gentle-only profile never gets a hard own exercise', () {
      final p = Profile(
        id: 'p',
        name: 'T',
        age: 70,
        sex: Sex.male,
        heightCm: 180,
        weightKg: 80,
        goal: Goal.stayActiveSenior,
        daysPerWeek: 3,
        safetyAnswers: healthCheckAllNo,
        safeMode: true,
      );
      final hard = const MyExercise(
        id: 'my_h',
        name: 'Box jumps',
        category: ExerciseCategory.strength,
        reps: 10,
        level: 3,
        traits: {Trait.highImpact},
      ).toExercise();
      expect(suitsPerson(p)(hard), isFalse);
    });
  });

  test('log keeps reps in reserve and extra sets', () {
    final l = WorkoutLog(
      id: '1',
      date: DateTime(2026),
      exerciseIds: const ['x'],
      setRir: const {
        'x': [2, -1],
      },
      extraSets: {
        'x': [const ExtraSet(SetKind.drop, reps: 8, kg: 8).toJson()],
      },
    );
    final back = WorkoutLog.fromJson(l.toJson());
    expect(back.setRir['x'], [2, -1]);
    expect(ExtraSet.fromJson(back.extraSets['x']!.first)?.kind, SetKind.drop);
  });
}
