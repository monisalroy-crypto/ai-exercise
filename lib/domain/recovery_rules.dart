/// Safety rules added December 2026: heat illness, emergency numbers, returning after illness,
/// pacing for people who crash after exertion, and diabetes checks. Wellness guidance, not diagnosis.
library;

/// Heat exhaustion signs (NHS). Same for adults and children.
const heatExhaustionSigns = <String>[
  'Headache, dizziness or confusion',
  'Feeling sick or not hungry',
  'Heavy sweating with pale, clammy skin',
  'Cramps in the arms, legs or stomach',
  'Fast breathing or a fast heartbeat',
  'Feeling very hot or very thirsty',
];

/// Heatstroke: call the emergency number straight away (NHS).
const heatstrokeSigns = <String>[
  'Still unwell after 30 minutes of cooling down',
  'Feeling hot but not sweating',
  'Confused, not making sense, or very sleepy',
  'A fit (seizure) or passing out',
];

/// What to do for heat exhaustion (NHS): cool down; should feel better within 30 minutes.
const heatCoolDownSteps = <String>[
  'Move somewhere cool, in the shade or indoors.',
  'Lie down and raise your feet a little.',
  'Drink plenty of water or a sports or rehydration drink.',
  'Cool your skin with cold water, a wet cloth or a fan. Cool packs under the arms or on the neck help.',
];

/// Signs a child should stop for and tell an adult straight away.
const childWarningSigns = <String>[
  'Fainting or nearly fainting while exercising',
  'Chest pain or tightness when exercising',
  'Heart racing or thumping in a strange way',
  'Much more out of breath than friends doing the same thing',
  'Feeling dizzy, sick or very hot',
  headKnockSign,
];

/// Possible concussion, shown to everyone under 18 (CDC HEADS UP: no return to play the same day; a doctor decides
/// when it's OK to play again).
const headKnockSign =
    'After a knock to the head: headache, dizziness, feeling sick, foggy or confused. No more sport today, and see '
    'a doctor before playing again';

/// The emergency number for a country (two-letter code). 112 works in the EU, India and on most mobiles.
String emergencyNumberFor(String? countryCode) => switch ((countryCode ?? '').toUpperCase()) {
  'US' || 'CA' || 'MX' || 'PR' || 'PH' => '911',
  'GB' || 'IE' => '999',
  'AU' => '000',
  'NZ' => '111',
  _ => '112',
};

/// Returning after illness with a fever (Walsh 2011 position statement):
/// rest while ill, wait at least 1 day after the fever has gone, then build back up over as many days as
/// were missed.
enum IllnessStage { none, ill, waitAfterFever, rebuilding }

class IllnessRecord {
  const IllnessRecord({required this.start, this.feverGone});
  final DateTime start;
  final DateTime? feverGone;

  Map<String, dynamic> toJson() => {'start': start.toIso8601String(), 'feverGone': feverGone?.toIso8601String()};

  static IllnessRecord? fromJson(Map<dynamic, dynamic>? j) {
    final s = DateTime.tryParse('${j?['start']}');
    if (s == null) return null;
    return IllnessRecord(start: s, feverGone: DateTime.tryParse('${j?['feverGone']}'));
  }

  /// Days missed through illness (at least 1).
  int get daysMissed {
    final end = feverGone ?? DateTime.now();
    final d = end.difference(start).inDays;
    return d < 1 ? 1 : d;
  }

  IllnessStage stageAt(DateTime now) {
    final gone = feverGone;
    if (gone == null) return IllnessStage.ill;
    if (now.isBefore(gone.add(const Duration(days: 1)))) return IllnessStage.waitAfterFever;
    if (now.isBefore(gone.add(Duration(days: 1 + daysMissed)))) return IllnessStage.rebuilding;
    return IllnessStage.none;
  }

  /// Day of the rebuild (1-based) and its length, while rebuilding.
  (int, int) rebuildDay(DateTime now) {
    final first = feverGone!.add(const Duration(days: 1));
    return (now.difference(first).inDays + 1, daysMissed);
  }
}

String illnessMessage(IllnessRecord r, DateTime now) => switch (r.stageAt(now)) {
  IllnessStage.ill =>
    'Rest while you\'re ill. Gentle walking only if you feel up to it. Tap "My fever has gone" once it has.',
  IllnessStage.waitAfterFever => 'Wait one full day after your fever has gone before exercising again.',
  IllnessStage.rebuilding => () {
    final (day, of) = r.rebuildDay(now);
    return 'Building back up: day $day of $of, with easier sessions. Stop and rest if the fever comes back, '
        'or if you get a cough, chest pain or breathing problems while exercising.';
  }(),
  IllnessStage.none => '',
};

/// Pacing: for people who feel much worse a day or two after doing too much (for example long COVID or
/// ME/CFS). The plan stops getting harder by itself, sessions stay short, and the app asks the next day.
const pacingMaxMinutes = 15;

/// A "crash" reported in the last 3 days keeps every session at the gentlest level.
bool recentCrash(List<DateTime> crashes, DateTime now) =>
    crashes.any((c) => now.difference(c) < const Duration(days: 3));

/// Ask "did you crash?" 20 to 48 hours after the last session, once per session.
bool shouldAskAboutCrash(DateTime? lastSession, DateTime? lastAsked, DateTime now) {
  if (lastSession == null) return false;
  final since = now.difference(lastSession);
  if (since < const Duration(hours: 20) || since > const Duration(hours: 48)) return false;
  return lastAsked == null || lastAsked.isBefore(lastSession);
}

/// Diabetes check before exercise (ADA Standards of Care 2025, physical activity section).
const diabetesPreExerciseTips = <String>[
  'Check your blood sugar before and after exercise. A good range to start is 90 to 250 mg/dL '
      '(5 to 13.9 mmol/L), unless your care team gave you other numbers.',
  'Below 90 mg/dL (5 mmol/L): have a carb snack first and check again.',
  'Above 300 mg/dL (16.7 mmol/L): skip moderate or hard exercise today. With type 1, check for ketones '
      'as your care team advised.',
  'Keep fast sugar with you (glucose tablets or juice).',
  'Lows can happen 12 or more hours after exercise, including overnight.',
  'Check your feet every day for redness or sores, and wear cushioned shoes and socks.',
  'If you have eye (retinopathy), nerve or heart problems, get your doctor\'s OK before hard exercise.',
];

/// Every 4 weeks, for active people aged 13+: a short check for over-training and not eating enough
/// for the training (signs linked to low energy availability, RED-S). Not a diagnosis.
const energyCheckQuestions = <String>[
  'Do you feel tired most of the time, even after rest days?',
  'Have you been ill or injured more often than usual?',
  'Are you skipping meals or eating less so you can train or lose weight?',
  'Is your training going worse, even though you\'re working hard?',
];

/// Asked only of people who menstruate.
const energyCheckPeriodQuestion = 'Have your periods stopped, or become much less regular?';

/// Due when the person trains at least 3 times a week (over the last 4 weeks), is 13 or older, and
/// hasn't answered for 28 days.
bool energyCheckDue({required int age, required List<DateTime> sessions, DateTime? lastDone, required DateTime now}) {
  if (age < 13) return false;
  if (lastDone != null && now.difference(lastDone) < const Duration(days: 28)) return false;
  final recent = sessions.where((d) => now.difference(d) < const Duration(days: 28)).length;
  return recent >= 12;
}

const energyCheckAdvice =
    'Some of your answers can be signs that your body isn\'t getting enough energy for your training. '
    'Please talk to your doctor. Meanwhile the app has stopped any calorie cut, and it\'s fine to eat more '
    'and train a bit less.';
