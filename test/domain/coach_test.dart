import 'dart:convert';

import 'package:ai_exercise/core/sealed_file.dart';
import 'package:ai_exercise/domain/coach.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/coach/coach_screen.dart' show inactiveClients;
import 'package:ai_exercise/features/coach/my_coach_screen.dart';
import 'package:ai_exercise/state/providers.dart' show CoachClient;
import 'package:flutter_test/flutter_test.dart';

Profile person({Set<String> paused = const {}, Set<String> conditions = const {}, bool seated = false}) => Profile(
  conditionIds: conditions,
  seatedOnly: seated,
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Asha',
  age: 35,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 60,
  goal: Goal.buildStrength,
  daysPerWeek: 3,
  pausedExercises: paused,
);

CoachPlan plan({Map<int, List<Prescribed>>? days}) => CoachPlan(
  id: 'plan1',
  coachName: 'Coach Ravi',
  clientName: 'Asha',
  created: DateTime(2026, 12, 12),
  note: 'Rest 90 seconds between sets',
  days:
      days ??
      {
        1: const [
          Prescribed(exerciseId: 'squat', sets: 3, reps: 12),
          Prescribed(exerciseId: 'plank', sets: 3, seconds: 30, note: 'Squeeze your glutes'),
        ],
        4: const [Prescribed(exerciseId: 'pushup', sets: 4, reps: 8)],
      },
);

void main() {
  test('plan survives a QR or message code, inside other text', () {
    final code = planToCode(plan());
    final back = planFromText('Hi Asha, here is your plan:\n$code\nSee you Monday!')!;
    expect(back.coachName, 'Coach Ravi');
    expect(back.days[1]!.length, 2);
    expect(back.days[1]![1].note, 'Squeeze your glutes');
    expect(back.days[4]!.single.reps, 8);
    expect(back.note, 'Rest 90 seconds between sets');
    // The file version (plain JSON) works too.
    expect(planFromText(jsonEncode(plan().toJson()))!.id, 'plan1');
    expect(planFromText('nothing here'), isNull);
    expect(planFromText('AIEX-PLAN:not-valid'), isNull);
  });

  test('a full week of 8 exercises a day still fits in one QR code', () {
    final ids = exerciseLibrary.take(8).map((e) => e.id).toList();
    final big = plan(
      days: {
        for (var d = 1; d <= 7; d++)
          d: [for (final id in ids) Prescribed(exerciseId: id, sets: 3, reps: 10, note: 'Slow on the way down')],
      },
    );
    expect(fitsInQr(planToCode(big)), isTrue);
  });

  test('unknown exercises and silly doses are dropped when reading a plan', () {
    final j = plan().toJson();
    (j['days'] as Map)['2'] = [
      {'exerciseId': 'made_up', 'sets': 3, 'reps': 10},
      {'exerciseId': 'squat', 'sets': 99, 'reps': 10},
      {'exerciseId': 'lunge', 'sets': 2, 'reps': 10},
    ];
    (j['days'] as Map)['9'] = [
      {'exerciseId': 'squat', 'sets': 2, 'reps': 10},
    ];
    final p = CoachPlan.fromJson(j);
    expect(p.days[2]!.map((x) => x.exerciseId), ['lunge']);
    expect(p.days.containsKey(9), isFalse);
    expect(() => CoachPlan.fromJson({'format': 'other'}), throwsFormatException);
  });

  test('coach days replace the app\'s days; paused moves left out; pain pauses the plan', () {
    final base = PlanBuilder().build(person());
    final p = applyCoachPlan(base, plan(), person(paused: {'plank'}));
    final mon = p.forWeekday(1);
    expect(mon.title, 'From Coach Ravi');
    expect(mon.main.map((x) => x.exercise.id), ['squat']);
    expect(mon.main.single.sets, 3);
    expect(mon.main.single.reps, 12);
    expect(p.forWeekday(4).main.single.exercise.id, 'pushup');
    expect(p.forWeekday(2).title, base.forWeekday(2).title); // untouched
    expect(p.notes.first, contains('Coach Ravi'));
    expect(p.notes, contains('Note from Coach Ravi: Rest 90 seconds between sets'));

    final paused = applyCoachPlan(base, plan(), person(), pauseForPain: true);
    expect(paused.forWeekday(1).title, base.forWeekday(1).title);
    expect(paused.notes.first, contains('paused'));
  });

  test('coach moves still go through the safety checks', () {
    // Pregnancy: no lying on the back or front, so plank is left out and named; squat stays.
    final pregnant = person(conditions: {'pregnancy'});
    final p = applyCoachPlan(PlanBuilder().build(pregnant), plan(), pregnant);
    expect(p.forWeekday(1).main.map((x) => x.exercise.id), ['squat']);
    expect(p.notes.any((n) => n.startsWith('Left out of the plan from Coach Ravi') && n.contains('Plank')), isTrue);

    // Seated only: standing squat is left out.
    final seated = person(seated: true);
    final s = applyCoachPlan(PlanBuilder().build(seated), plan(), seated);
    expect(s.forWeekday(1).main.map((x) => x.exercise.id), isNot(contains('squat')));

    // Pain in an area is the coach's call: knee pain doesn't remove the squat they chose.
    final knee = person(conditions: {'knee_pain'});
    final k = applyCoachPlan(PlanBuilder().build(knee), plan(), knee);
    expect(k.forWeekday(1).main.map((x) => x.exercise.id), contains('squat'));
    expect(k.notes.any((n) => n.startsWith('Left out')), isFalse);
  });

  test('progress report: only sessions since the plan, set by set, and back again', () {
    final logs = [
      WorkoutLog(id: 'old', date: DateTime(2026, 12, 1), exerciseIds: const ['squat']),
      WorkoutLog(
        id: 'new',
        date: DateTime(2026, 12, 14),
        exerciseIds: const ['squat'],
        minutes: 30,
        rpe: 3,
        setReps: const {
          'squat': [12, 12, 10],
        },
        loadsKg: const {
          'squat': [10, 10, 12],
        },
        formScores: const {'squat': 88},
      ),
    ];
    final r = buildProgressReport(
      plan(),
      clientName: 'Asha',
      logs: logs,
      pain: [PainCheck(date: DateTime(2026, 12, 14), level: 3)],
      since: DateTime(2026, 12, 12),
    );
    expect(r.sessions.length, 1);
    final back = reportFromText(jsonEncode(r.toJson()))!;
    expect(back.planId, 'plan1');
    expect(back.sessions.single.setReps['squat'], [12, 12, 10]);
    expect(back.sessions.single.heaviestKg('squat'), 12);
    expect(back.sessions.single.formScores['squat'], 88);
    expect(back.pain.single.$2, 3);
    expect(reportFromText(jsonEncode(plan().toJson())), isNull);
  });

  group('coach file safeguards', () {
    test('a day can hold at most 15 exercises and 40 sets', () {
      final j = plan().toJson();
      j['days'] = {
        '1': [for (var i = 0; i < 30; i++) const Prescribed(exerciseId: 'squat', sets: 3, reps: 10).toJson()],
      };
      final p = CoachPlan.fromJson(jsonDecode(jsonEncode(j)) as Map);
      final day = p.days[1]!;
      expect(day.length, lessThanOrEqualTo(maxExercisesPerDay));
      expect(day.fold<int>(0, (s, x) => s + x.sets), lessThanOrEqualTo(maxSetsPerDay));
    });

    test('files from a newer app version are recognised, not half-read', () {
      final j = plan().toJson()..['v'] = 2;
      final text = jsonEncode(j);
      expect(needsNewerApp(text), isTrue);
      expect(planFromText(text), isNull);
      expect(needsNewerApp(jsonEncode(plan().toJson())), isFalse);
    });

    test('progress can leave out pain, form scores and weights', () {
      final log = WorkoutLog(
        id: 'x',
        date: DateTime(2026, 12, 1),
        exerciseIds: const ['squat'],
        minutes: 20,
        formScores: const {'squat': 80},
        loadsKg: const {
          'squat': [20.0],
        },
      );
      final r = ProgressReport(
        planId: 'p',
        clientName: 'Sam',
        made: DateTime(2026, 12, 2),
        sessions: [log],
        pain: [(DateTime(2026, 12, 1), 3, 'knee')],
      );
      final cut = r.without(pain: true, form: true, loads: true);
      expect(cut.pain, isEmpty);
      expect(cut.sessions.single.formScores, isEmpty);
      expect(cut.sessions.single.loadsKg, isEmpty);
      expect(cut.sessions.single.exerciseIds, ['squat']);
      final kept = r.without();
      expect(kept.pain, hasLength(1));
      expect(kept.sessions.single.formScores['squat'], 80);
    });

    test('password-locked files open only with the right password', () async {
      final sealed = await sealText('{"hello":1}', 'tiger42');
      expect(isSealed(sealed), isTrue);
      expect(sealed.contains('hello'), isFalse);
      expect(await openSealed(sealed, 'tiger42'), '{"hello":1}');
      expect(await openSealed(sealed, 'wrong'), isNull);
      expect(isSealed('{"format":"ai-exercise-progress"}'), isFalse);
    });

    test('clients quiet for 6 months are offered for clean-up', () {
      final now = DateTime(2026, 12, 12);
      CoachPlan at(DateTime d) => CoachPlan(id: '$d', coachName: '', clientName: 'X', created: d, days: const {});
      final old = CoachClient(plan: at(DateTime(2026, 1, 1)));
      final fresh = CoachClient(plan: at(DateTime(2026, 11, 1)));
      expect(inactiveClients([old, fresh], now).map((c) => c.plan.created), [DateTime(2026, 1, 1)]);
    });
  });

  group('coach upgrades', () {
    test('check-in questions, feedback and answers survive the round trip', () {
      final p = plan().copyWith(questions: ['How did you sleep?', ' ', 'Any new pain?']);
      final back = planFromText(planToCode(p))!;
      expect(back.questions, ['How did you sleep?', 'Any new pain?']);
      final r = ProgressReport(
        planId: 'plan1',
        clientName: 'Asha',
        made: DateTime(2026, 12, 20),
        sessions: const [],
        feedback: {'squat': ExerciseFeedback.hurt},
        checkIn: [('How did you sleep?', 'Badly')],
      );
      final r2 = reportFromText(jsonEncode(r.toJson()))!;
      expect(r2.feedback['squat'], ExerciseFeedback.hurt);
      expect(r2.checkIn.single.$2, 'Badly');
    });

    test('adherence and flags', () {
      final p = plan(); // 2 sessions a week
      final start = DateTime(2026, 12, 1);
      final logs = [
        WorkoutLog(id: '1', date: DateTime(2026, 12, 2), exerciseIds: const ['squat']),
      ];
      expect(adherencePercent(p, logs, since: start, now: DateTime(2026, 12, 15)), 25);
      final r = ProgressReport(
        planId: 'plan1',
        clientName: 'Asha',
        made: DateTime(2026, 12, 15),
        sessions: logs,
        pain: [(DateTime(2026, 12, 3), 7, 'knee')],
        feedback: {'plank': ExerciseFeedback.unclear},
      );
      final flags = coachFlags(p, r);
      expect(flags.any((f) => f.contains('Pain of 6')), isTrue);
      expect(flags.any((f) => f.contains('Plank') || f.contains('plank')), isTrue);
    });
  });

  group('caregiver mode', () {
    test('family flag round-trips and old files read as coach plans', () {
      final p = CoachPlan(
        id: 'f',
        coachName: 'Sam',
        clientName: 'Mum',
        created: DateTime(2026, 12, 1),
        days: const {},
        family: true,
      );
      expect(CoachPlan.fromJson(p.toJson()).family, isTrue);
      expect(CoachPlan.fromJson(p.toJson()).helperWord, 'family helper');
      final old = p.toJson()..remove('family');
      expect(CoachPlan.fromJson(old).family, isFalse);
    });

    test('weekly card counts only the last 7 days and can hide pain', () {
      final now = DateTime(2026, 12, 14, 18);
      final r = ProgressReport(
        planId: 'f',
        clientName: 'Mum',
        made: now,
        sessions: [
          WorkoutLog(id: 'a', date: DateTime(2026, 12, 1), exerciseIds: const ['squat'], minutes: 40),
          WorkoutLog(id: 'b', date: DateTime(2026, 12, 9), exerciseIds: const ['squat'], minutes: 20),
          WorkoutLog(id: 'c', date: DateTime(2026, 12, 13), exerciseIds: const ['squat'], minutes: 15),
        ],
        pain: [(DateTime(2026, 12, 12), 4, 'knee'), (DateTime(2026, 12, 2), 8, 'knee')],
        feedback: const {'squat': ExerciseFeedback.hurt},
      );
      final text = weeklyCardText(r, sessionsAsked: 3, now: now);
      expect(text, contains("Mum's week"));
      expect(text, contains('2 workouts of 3 planned, 35 minutes'));
      expect(text, contains('Highest pain: 4 out of 10'));
      expect(text, contains('it hurt'));
      expect(weeklyCardText(r, sessionsAsked: 3, now: now, withPain: false), isNot(contains('pain')));
      final empty = ProgressReport(planId: 'f', clientName: '', made: now, sessions: const []);
      expect(weeklyCardText(empty, sessionsAsked: 2, now: now), 'My week in AI Exercise\nNo workouts this week.');
    });
  });
}
