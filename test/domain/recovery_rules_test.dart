import 'package:ai_exercise/domain/recovery_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emergency numbers by country', () {
    expect(emergencyNumberFor('US'), '911');
    expect(emergencyNumberFor('gb'), '999');
    expect(emergencyNumberFor('IN'), '112');
    expect(emergencyNumberFor('AU'), '000');
    expect(emergencyNumberFor(null), '112');
  });

  test('after a fever: rest, wait a day, then rebuild over the days missed', () {
    final start = DateTime(2026, 12, 1, 9);
    final ill = IllnessRecord(start: start);
    expect(ill.stageAt(DateTime(2026, 12, 3)), IllnessStage.ill);
    final gone = IllnessRecord(start: start, feverGone: DateTime(2026, 12, 5, 9));
    expect(gone.daysMissed, 4);
    expect(gone.stageAt(DateTime(2026, 12, 5, 20)), IllnessStage.waitAfterFever);
    expect(gone.stageAt(DateTime(2026, 12, 6, 10)), IllnessStage.rebuilding);
    expect(gone.rebuildDay(DateTime(2026, 12, 6, 10)), (1, 4));
    expect(gone.stageAt(DateTime(2026, 12, 9, 10)), IllnessStage.rebuilding);
    expect(gone.stageAt(DateTime(2026, 12, 10, 10)), IllnessStage.none);
    expect(IllnessRecord.fromJson(gone.toJson())!.feverGone, gone.feverGone);
  });

  test('pacing asks about a crash once, 20 to 48 hours after a session', () {
    final s = DateTime(2026, 12, 10, 18);
    expect(shouldAskAboutCrash(s, null, DateTime(2026, 12, 11, 8)), isFalse);
    expect(shouldAskAboutCrash(s, null, DateTime(2026, 12, 11, 15)), isTrue);
    expect(shouldAskAboutCrash(s, DateTime(2026, 12, 11, 15), DateTime(2026, 12, 11, 20)), isFalse);
    expect(shouldAskAboutCrash(s, null, DateTime(2026, 12, 13)), isFalse);
    expect(recentCrash([DateTime(2026, 12, 10)], DateTime(2026, 12, 12)), isTrue);
    expect(recentCrash([DateTime(2026, 12, 1)], DateTime(2026, 12, 12)), isFalse);
  });

  test('energy check: monthly, for active people 13+', () {
    final now = DateTime(2026, 12, 12);
    final busy = [for (var i = 0; i < 14; i++) now.subtract(Duration(days: i * 2))];
    expect(energyCheckDue(age: 30, sessions: busy, now: now), isTrue);
    expect(energyCheckDue(age: 11, sessions: busy, now: now), isFalse);
    expect(energyCheckDue(age: 30, sessions: busy.take(5).toList(), now: now), isFalse);
    expect(energyCheckDue(age: 30, sessions: busy, lastDone: DateTime(2026, 12, 1), now: now), isFalse);
  });
}
