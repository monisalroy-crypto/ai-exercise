import 'package:ai_exercise/domain/symptoms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10, 9);

  test('advice only from today and heavy bleeding points to a doctor', () {
    expect(symptomAdvice([], now), isNull);
    expect(
      symptomAdvice([
        SymptomNote(date: DateTime(2026, 12, 9), symptoms: {'Period cramps'}),
      ], now),
      isNull,
    );
    expect(
      symptomAdvice([
        SymptomNote(date: now, symptoms: {'Period cramps'}),
      ], now),
      contains('lighter'),
    );
    expect(
      symptomAdvice([
        SymptomNote(date: now, symptoms: {'Heavy bleeding'}),
      ], now),
      contains('doctor'),
    );
    expect(
      symptomAdvice([
        SymptomNote(date: now, symptoms: {'Hot flushes'}),
      ], now),
      contains('cool'),
    );
    expect(
      symptomAdvice([
        SymptomNote(date: now, symptoms: {'Headache'}),
      ], now),
      isNull,
    );
  });

  test('counts cover the past 30 days, most common first, and notes round-trip', () {
    final notes = [
      SymptomNote(date: DateTime(2026, 12, 1), symptoms: {'Poor sleep', 'Hot flushes'}),
      SymptomNote(date: DateTime(2026, 12, 5), symptoms: {'Hot flushes'}, note: 'warm room'),
      SymptomNote(date: DateTime(2026, 10, 1), symptoms: {'Headache'}),
    ];
    expect(symptomCounts(notes, now), [('Hot flushes', 2), ('Poor sleep', 1)]);
    final back = SymptomNote.fromJson(notes[1].toJson());
    expect(back.symptoms, {'Hot flushes'});
    expect(back.note, 'warm room');
  });
}
