import 'package:ai_exercise/core/watch_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('watch buzzes every rep, and form tips no more often than spoken ones', () {
    final sent = <String>[];
    final b = WatchBuzzer(sent.add);
    final t = DateTime(2026, 12, 14, 9);
    b.rep();
    b.rep();
    b.tip('Go lower', t);
    b.tip('Go lower', t.add(const Duration(seconds: 3)));
    b.tip('Knees out', t.add(const Duration(seconds: 1)));
    b.tip('Knees out', t.add(const Duration(seconds: 4)));
    b.tip('Knees out', t.add(const Duration(seconds: 7)));
    b.tip('Knees out', t.add(const Duration(seconds: 14)));
    expect(sent, ['rep', 'rep', 'tip', 'tip', 'tip']);
  });
}
