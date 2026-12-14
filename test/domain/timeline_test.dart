import 'package:ai_exercise/domain/camera_check.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/timeline.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutLog _l(DateTime d, double kg) => WorkoutLog(
  id: '$d',
  date: d,
  exerciseIds: const ['goblet_squat'],
  minutes: 30,
  loadsKg: {
    'goblet_squat': [kg],
  },
);

void main() {
  test('timeline: months newest first, first workout, new heaviest weights, scans and wins', () {
    final t = buildTimeline(
      logs: [_l(DateTime(2026, 10, 2), 10), _l(DateTime(2026, 10, 9), 12), _l(DateTime(2026, 12, 1), 16)],
      scans: [DateTime(2026, 11, 3)],
      wins: [RealWin(id: 'w', date: DateTime(2026, 12, 5), text: 'Carried the shopping upstairs')],
    );
    expect(t.map((m) => m.month.month), [12, 11, 10]);
    expect(t.last.events.first, 'First workout in the app');
    expect(t.last.workouts, 2);
    expect(t.last.minutes, 60);
    expect(t.last.events, contains('New heaviest: Goblet squat 12 kg (was 10 kg)'));
    expect(t[1].events, ['Body scan']);
    expect(t.first.events, contains('Win: Carried the shopping upstairs'));
  });

  test('lift changes compare the first weight with the latest', () {
    final c = liftChanges([_l(DateTime(2026, 10, 2), 10), _l(DateTime(2026, 12, 1), 16)]).single;
    expect(c.firstKg, 10);
    expect(c.lastKg, 16);
    expect(liftChanges([_l(DateTime(2026, 10, 2), 10)]), isEmpty);
  });

  test('camera check: reading and the average difference from the physio', () {
    final r = RangeCalibration(low: 70, high: 170, date: DateTime(2026, 12, 1));
    expect(cameraReading(r), 110);
    final checks = [
      CameraCheck(ruleId: 'heel_slide', date: DateTime(2026, 12, 1), camera: 110, physio: 118),
      CameraCheck(ruleId: 'heel_slide', date: DateTime(2026, 12, 8), camera: 112, physio: 116),
    ];
    expect(cameraCheckSummary(checks, 'heel_slide'), contains('about 6° less'));
    expect(cameraCheckSummary(checks, 'shoulder_raise'), isNull);
    final back = CameraCheck.fromJson(checks.first.toJson())!;
    expect(back.difference, -8);
  });
}
