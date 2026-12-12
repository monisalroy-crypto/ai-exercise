import 'package:ai_exercise/domain/calculators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plates per side', () {
    final (p, made) = platesPerSide(60);
    expect(p, [20.0]);
    expect(made, 60);
    final (p2, made2) = platesPerSide(101);
    expect(p2, [25.0, 15.0]);
    expect(made2, 100);
    expect(platesPerSide(15).$1, isEmpty);
  });

  test('warm-up ramp', () {
    expect(warmUpRamp(100), [(40.0, 8), (60.0, 5), (80.0, 3)]);
  });
}
