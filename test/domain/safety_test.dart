import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PainCheck pc(int l, {PainKind k = PainKind.ache, bool worse = false, int daysAgo = 0}) => PainCheck(
    date: DateTime(2026, 12, 6).subtract(Duration(days: daysAgo)),
    level: l,
    kind: k,
    worseNextMorning: worse,
  );

  test('traffic-light pain rule', () {
    expect(adviseFor(pc(2)), PainAdvice.fine);
    expect(adviseFor(pc(5)), PainAdvice.okIfSettles);
    expect(adviseFor(pc(6)), PainAdvice.easier);
    expect(adviseFor(pc(3, worse: true)), PainAdvice.easier);
    expect(adviseFor(pc(1, k: PainKind.sharp)), PainAdvice.stopAndCheck);
  });

  test('recent pain window', () {
    final now = DateTime(2026, 12, 6, 12);
    expect(recentPainNeedsEasier([pc(7, daysAgo: 1)], now: now), isTrue);
    expect(recentPainNeedsEasier([pc(7, daysAgo: 5)], now: now), isFalse);
    expect(recentPainNeedsEasier([pc(3)], now: now), isFalse);
  });

  test('support resources for low mood', () {
    expect(showSupport([Mood.veryLow]), isTrue);
    expect(showSupport([Mood.low, Mood.low]), isFalse);
    expect(showSupport([Mood.low, Mood.low, Mood.low]), isTrue);
    expect(showSupport([Mood.low, Mood.great, Mood.low]), isFalse);
  });

  test('fall risk', () {
    expect(atFallRisk({}), isFalse);
    expect(atFallRisk({'worry': true}), isTrue);
  });

  test('action plan sentence', () {
    const a = ActionPlan(
      when: 'Tuesday 7am',
      where: 'living room',
      anchor: 'coffee',
      backup: 'do the 10-minute chair routine',
    );
    expect(
      a.sentence,
      "I'll exercise Tuesday 7am, in the living room, after coffee. If that doesn't work, do the 10-minute chair routine.",
    );
  });
}
