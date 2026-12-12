import 'package:ai_exercise/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('grip and chair rise notes use EWGSOP2 cut-offs', () {
    expect(measurementNote('Grip strength', 25, sex: Sex.male), isNotNull);
    expect(measurementNote('Grip strength', 25, sex: Sex.female), isNull);
    expect(measurementNote('Grip strength', 15, sex: Sex.female), isNotNull);
    expect(measurementNote('5 chair rises', 16, sex: Sex.male), isNotNull);
    expect(measurementNote('5 chair rises', 12, sex: Sex.male), isNull);
  });

  test('blood pressure notes', () {
    expect(measurementNote('Blood pressure, top number', 125, sex: Sex.male), isNull);
    expect(measurementNote('Blood pressure, top number', 135, sex: Sex.male), contains('talk to your doctor'));
    expect(measurementNote('Blood pressure, top number', 185, sex: Sex.male), contains('emergency'));
    expect(measurementNote('Blood pressure, bottom number', 121, sex: Sex.male), contains('emergency'));
  });
}
