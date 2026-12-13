import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/report.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/progress/pdf_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = Profile(
    safetyAnswers: healthCheckAllNo,
    id: 'p',
    name: 'T',
    age: 50,
    sex: Sex.female,
    heightCm: 165,
    weightKg: 70,
    goal: Goal.mobilityAndPain,
    physioAreas: const {BodyArea.knee},
  );
  const programme = [
    Prescribed(exerciseId: 'clamshell', sets: 3, reps: 15, note: 'Slow'),
    Prescribed(exerciseId: 'wall_sit', sets: 2, seconds: 20),
  ];

  test('physio programme replaces the general physio moves, except paused ones', () {
    final general = PlanBuilder().build(base);
    expect(general.days.first.physio.map((x) => x.exercise.id), contains('quad_set'));

    final own = PlanBuilder().build(base.copyWith(physioProgramme: programme));
    final physio = own.days.first.physio;
    expect(physio.map((x) => x.exercise.id), ['clamshell', 'wall_sit']);
    expect(physio.first.dose, '3 × 15 reps');
    expect(own.notes.any((n) => n.contains('your physio\'s programme')), isTrue);
    // Physio shows up every day.
    expect(own.days.every((d) => d.physio.isNotEmpty), isTrue);

    final paused = PlanBuilder().build(base.copyWith(physioProgramme: programme, pausedExercises: {'clamshell'}));
    expect(paused.days.first.physio.map((x) => x.exercise.id), ['wall_sit']);

    // Seated only: the standing wall sit is left out and named; knee pain alone wouldn't remove it.
    final seated = PlanBuilder().build(base.copyWith(physioProgramme: programme, seatedOnly: true));
    expect(seated.days.first.physio.map((x) => x.exercise.id), isNot(contains('wall_sit')));
    expect(seated.notes.any((n) => n.startsWith('Left out of the plan from your physio')), isTrue);
    final knee = PlanBuilder().build(base.copyWith(physioProgramme: programme, conditionIds: {'knee_pain'}));
    expect(knee.days.first.physio.map((x) => x.exercise.id), ['clamshell', 'wall_sit']);
  });

  test('programme and rehab goal survive saving', () {
    final p = Profile.fromJson(base.copyWith(physioProgramme: programme, rehabGoal: 'Stairs').toJson());
    expect(p.physioProgramme.length, 2);
    expect(p.physioProgramme.last.seconds, 20);
    expect(p.rehabGoal, 'Stairs');
  });

  test('PDF builds with a lot of data without overflowing', () async {
    final p = base.copyWith(physioProgramme: programme, rehabGoal: 'Walk to the shops');
    final from = DateTime(2026, 11, 1);
    final r = buildReport(
      profile: p,
      logs: [
        for (var d = 1; d <= 28; d++)
          WorkoutLog(id: '$d', date: DateTime(2026, 11, d), exerciseIds: const ['clamshell', 'quad_set'], rpe: 3),
      ],
      pains: [for (var d = 1; d <= 28; d++) PainCheck(date: DateTime(2026, 11, d), level: d % 6)],
      moods: const [],
      from: from,
      to: DateTime(2026, 12, 1),
      wins: [for (var i = 0; i < 8; i++) RealWin(id: '$i', date: DateTime(2026, 11, i + 1), text: 'Win $i')],
    );
    final bytes = await buildPdfReport(
      p,
      r,
      measurements: [
        for (var i = 0; i < 6; i++)
          Measurement(id: '$i', date: DateTime(2026, 11, i + 1), name: 'Knee bend', value: 90.0 + i, unit: 'degrees'),
      ],
    );
    expect(bytes.length, greaterThan(1000));
  });
}
