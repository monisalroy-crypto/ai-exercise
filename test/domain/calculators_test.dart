import 'package:ai_exercise/domain/calculators.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BMI and categories', () {
    expect(bmi(70, 175), closeTo(22.86, 0.01));
    expect(bmiCategory(22.9), 'Healthy range');
    expect(bmiCategory(18.4), 'Underweight');
    expect(bmiCategory(27), 'Overweight');
    expect(bmiCategory(31), 'Obesity');
    final (lo, hi) = healthyWeightRange(175);
    expect(lo, closeTo(56.7, 0.1));
    expect(hi, closeTo(76.3, 0.1));
  });

  test('US Navy body fat', () {
    // Worked example: man 178 cm, waist 86, neck 38 -> about 17%.
    expect(navyBodyFat(sex: Sex.male, heightCm: 178, waistCm: 86, neckCm: 38)!, closeTo(17.0, 1.0));
    expect(navyBodyFat(sex: Sex.female, heightCm: 165, waistCm: 72, neckCm: 33, hipCm: 98)!, closeTo(26, 2));
    expect(navyBodyFat(sex: Sex.male, heightCm: 178, waistCm: 30, neckCm: 38), isNull);
    expect(navyBodyFat(sex: Sex.female, heightCm: 165, waistCm: 72, neckCm: 33), isNull);
  });

  test('one-rep max, heart zones, water, protein', () {
    expect(oneRepMax(100, 5), closeTo(116.7, 0.1));
    expect(oneRepMax(100, 1), 100);
    expect(maxHeartRate(40), 180);
    final z = heartZones(40);
    expect(z.length, 5);
    expect((z[1].low, z[1].high), (108, 126));
    expect(waterLitres(Sex.female), 2.0);
    expect(proteinRange(80), (64, 128));
  });
}
