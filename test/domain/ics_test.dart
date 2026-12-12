import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calendar file has one weekly event per workout day', () {
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'A',
      age: 40,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 75,
      goal: Goal.generalFitness,
      daysPerWeek: 3,
    );
    final plan = PlanBuilder().build(p);
    final ics = planToIcs(plan, from: DateTime(2026, 12, 14), hour: 7, minute: 30);
    final workoutDays = plan.days.where((d) => d.all.isNotEmpty).length;
    expect('BEGIN:VEVENT'.allMatches(ics).length, workoutDays);
    expect(ics, contains('T073000'));
    expect(ics, contains('RRULE:FREQ=WEEKLY;COUNT=8'));
    expect(ics.startsWith('BEGIN:VCALENDAR'), isTrue);
  });
}
