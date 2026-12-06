import 'package:ai_exercise/domain/family.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final c = FamilyChallenge(
    id: 'abc123',
    title: 'Move together this week',
    goalMinutes: 600,
    start: DateTime(2026, 12, 7),
    days: 7,
  );

  test('join code round-trips inside a longer message', () {
    final parsed = parseFamilyCode('Join us!\n\n${c.joinCode}\nthanks') as JoinCode;
    expect(parsed.challenge.id, 'abc123');
    expect(parsed.challenge.title, 'Move together this week');
    expect(parsed.challenge.goalMinutes, 600);
    expect(parsed.challenge.start, DateTime(2026, 12, 7));
    expect(parsed.challenge.days, 7);
  });

  test('update code parses, bad codes are rejected', () {
    final u = parseFamilyCode('Priya: 45 minutes\n${c.updateCode('Priya', 45)}') as UpdateCode;
    expect((u.challengeId, u.name, u.minutes), ('abc123', 'Priya', 45));
    expect(parseFamilyCode('hello'), isNull);
    expect(parseFamilyCode('AIEX-TEAM|abc|Priya|lots'), isNull);
    expect(parseFamilyCode('AIEX-JOIN|abc|0|7|2026-12-07|x'), isNull);
  });

  test('minutes only count inside the challenge window', () {
    expect(
      minutesIn(c, [
        (DateTime(2026, 12, 6), 30),
        (DateTime(2026, 12, 7, 9), 20),
        (DateTime(2026, 12, 13, 23), 10),
        (DateTime(2026, 12, 14), 40),
      ]),
      30,
    );
  });
}
