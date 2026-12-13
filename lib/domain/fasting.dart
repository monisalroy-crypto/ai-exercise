/// Fasting mode, for religious fasts such as Ramadan: sessions are lighter, nothing gets harder by itself, and
/// the app suggests exercising after the fast is broken. It is not a fasting timer and never suggests fasting.
/// Advice follows Johns Hopkins Aramco Healthcare's Ramadan guidance.
class FastingMode {
  const FastingMode({this.until});

  /// Last day of the fast (inclusive). Null when off.
  final DateTime? until;

  bool activeAt(DateTime now) {
    final u = until;
    if (u == null) return false;
    return !DateTime(now.year, now.month, now.day).isAfter(DateTime(u.year, u.month, u.day));
  }

  Map<String, dynamic>? toJson() => until == null ? null : {'until': until!.toIso8601String()};

  factory FastingMode.fromJson(Map<dynamic, dynamic>? j) =>
      FastingMode(until: DateTime.tryParse('${j?['until'] ?? ''}'));
}

/// Fasting mode can be switched on from this age (children usually don't fast, and the app never suggests it).
const fastingMinAge = 13;

/// The note shown with the plan while fasting mode is on.
const fastingPlanNote =
    'Fasting mode: sessions are lighter and won\'t get harder by themselves. The best time is 2 to 3 hours after '
    'you break your fast. Avoid hard exercise while fasting, and drink water between sunset and dawn.';

/// Tips shown on the fasting mode screen.
const fastingTips = [
  'Light to moderate exercise is generally safe while fasting. Avoid hard exercise during fasting hours: it '
      'raises the risk of low blood sugar and dehydration.',
  'Exercise 2 to 3 hours after breaking your fast, or a short gentle session just before it.',
  'Drink plenty of water between breaking the fast and dawn, more on hot days.',
  'Extra prayers and walking to the mosque count as activity: log them with "Log other activity".',
  'Stop and rest if you feel dizzy, shaky, confused or very thirsty.',
];

/// Extra advice for people with diabetes, especially with insulin or tablets that can cause lows.
const fastingDiabetesTips = [
  'Talk to your diabetes team before fasting: doses often need changing.',
  'Break the fast straight away if your blood sugar is below 3.9 mmol/L (70 mg/dL) or above 16.7 mmol/L '
      '(300 mg/dL), or if you feel symptoms of a low or high, or become unwell.',
];

/// Health reasons to talk to a doctor before fasting.
const fastingAskFirst = {'diabetes', 'low_sugar_medicine', 'pregnancy', 'heart', 'postpartum'};
