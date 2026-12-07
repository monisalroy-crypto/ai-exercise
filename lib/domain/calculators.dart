import 'dart:math' as math;

import 'models.dart';

/// Free fitness calculators from standard published equations. All results
/// are estimates.

/// Body mass index, kg / m².
double bmi(double weightKg, double heightCm) => weightKg / math.pow(heightCm / 100, 2);

/// WHO adult BMI categories (not for under-18s, who need age charts).
String bmiCategory(double v) => v < 18.5
    ? 'Underweight'
    : v < 25
    ? 'Healthy range'
    : v < 30
    ? 'Overweight'
    : 'Obesity';

/// Weight range for a BMI of 18.5 to 24.9 at this height.
(double, double) healthyWeightRange(double heightCm) {
  final m2 = math.pow(heightCm / 100, 2);
  return (18.5 * m2, 24.9 * m2);
}

/// Body fat % by the US Navy tape method (Hodgdon and Beckett, 1984), in cm.
/// Men: waist and neck. Women: waist, hip and neck. Null if the tape numbers
/// can't be right (for example waist smaller than neck).
double? navyBodyFat({
  required Sex sex,
  required double heightCm,
  required double waistCm,
  required double neckCm,
  double? hipCm,
}) {
  double log10(num x) => math.log(x) / math.ln10;
  if (sex == Sex.female) {
    if (hipCm == null || waistCm + hipCm - neckCm <= 0) return null;
    return 495 / (1.29579 - 0.35004 * log10(waistCm + hipCm - neckCm) + 0.22100 * log10(heightCm)) - 450;
  }
  if (waistCm - neckCm <= 0) return null;
  return 495 / (1.0324 - 0.19077 * log10(waistCm - neckCm) + 0.15456 * log10(heightCm)) - 450;
}

/// Estimated one-rep max: Epley (weight × (1 + reps / 30)). Best for 2 to 10 reps.
double oneRepMax(double weight, int reps) => reps <= 1 ? weight : weight * (1 + reps / 30);

/// Estimated maximum heart rate (Tanaka, Monahan and Seals, 2001).
int maxHeartRate(int age) => (208 - 0.7 * age).round();

class HeartZone {
  const HeartZone(this.name, this.feel, this.low, this.high);
  final String name;
  final String feel;
  final int low;
  final int high;
}

/// Five zones as percentages of maximum heart rate.
List<HeartZone> heartZones(int age) {
  final m = maxHeartRate(age);
  int at(double f) => (m * f).round();
  return [
    HeartZone('Zone 1: very easy', 'Warm-up, easy walking', at(0.5), at(0.6)),
    HeartZone('Zone 2: easy', 'Can chat in full sentences', at(0.6), at(0.7)),
    HeartZone('Zone 3: moderate', 'Can talk in short phrases', at(0.7), at(0.8)),
    HeartZone('Zone 4: hard', 'A few words at a time', at(0.8), at(0.9)),
    HeartZone('Zone 5: maximum', 'Short bursts only', at(0.9), m),
  ];
}

/// Daily water guide from the European Food Safety Authority (2010): total
/// water from drinks and food, adults. About 70 to 80% comes from drinks.
double waterLitres(Sex sex) => sex == Sex.male ? 2.5 : 2.0;

/// Protein range in grams a day: 0.8 g/kg (adult reference intake) up to
/// 1.6 g/kg for people doing regular strength training.
(int, int) proteinRange(double weightKg) => ((0.8 * weightKg).round(), (1.6 * weightKg).round());
