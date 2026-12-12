import 'models.dart';

/// Warning signs that mean "stop now and get medical help". Compiled from
/// guideline lists (e.g. ACSM); not a validated algorithm.
const warningSigns = <String>[
  'Chest pain, pressure or tightness',
  'Fainting or feeling about to faint',
  'Breathlessness that is unusual for you',
  'A racing, pounding or irregular heartbeat',
  'Sudden severe headache',
  'New numbness, weakness, or trouble speaking or seeing',
  'Pain or swelling in a calf',
  'Back pain with numbness around your bottom or between your legs, new trouble peeing or pooing, or both legs '
      'getting weak: go to the emergency department now',
];

/// Extra warning signs after an operation or a broken bone.
const surgeryWarningSigns = <String>[
  'A wound that is red, hot, swollen or leaking',
  'A fever or feeling shivery and unwell',
  'Sudden shortness of breath or chest pain: call the emergency number now',
];

const pregnancyWarningSigns = <String>[
  'Vaginal bleeding',
  'Regular painful contractions',
  'Fluid leaking from the vagina',
  'Dizziness that does not go away',
];

/// Traffic-light pain rule (pain-monitoring model).
enum PainAdvice { fine, okIfSettles, easier, stopAndCheck }

PainAdvice adviseFor(PainCheck c) {
  if (c.kind == PainKind.sharp) return PainAdvice.stopAndCheck;
  if (c.level > 5 || c.worseNextMorning) return PainAdvice.easier;
  if (c.level >= 4) return PainAdvice.okIfSettles;
  return PainAdvice.fine;
}

String painMessage(PainAdvice a) => switch (a) {
  PainAdvice.fine => 'That\'s fine. Keep going as planned.',
  PainAdvice.okIfSettles => 'OK if it settles within 24 hours. If it\'s worse tomorrow morning, we\'ll make it easier.',
  PainAdvice.easier => 'We\'ll make your next sessions easier until it settles.',
  PainAdvice.stopAndCheck =>
    'Sharp, locking or nerve-type pain (shooting, tingling) needs checking. Rest that area and see a doctor or '
        'physiotherapist. With back pain plus numbness around your bottom or between your legs, new trouble peeing '
        'or pooing, or weak legs, go to the emergency department now.',
};

/// Recent pain makes the plan easier: any "easier" or "stop" result in the
/// last 3 days lowers difficulty.
bool recentPainNeedsEasier(List<PainCheck> checks, {DateTime? now}) {
  final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 3));
  return checks.any((c) {
    final a = adviseFor(c);
    return c.date.isAfter(cutoff) && (a == PainAdvice.easier || a == PainAdvice.stopAndCheck);
  });
}

/// Fall-risk screen for people 65 and over, based on the World Falls
/// Guidelines' first questions.
class FallQuestion {
  const FallQuestion(this.id, this.text);
  final String id;
  final String text;
}

const fallQuestions = <FallQuestion>[
  FallQuestion('fell', 'Have you fallen in the past year?'),
  FallQuestion('unsteady', 'Do you feel unsteady when standing or walking?'),
  FallQuestion('worry', 'Do you worry about falling?'),
];

bool atFallRisk(Map<String, bool> answers) => answers.values.any((v) => v);

/// Mood check before a session.
enum Mood { great, okay, low, veryLow }

/// Shows support resources when mood is very low or low several times in a row.
bool showSupport(List<Mood> recent) {
  if (recent.isEmpty) return false;
  if (recent.last == Mood.veryLow) return true;
  final last = recent.reversed.take(5).toList();
  return last.length >= 3 && last.take(3).every((m) => m == Mood.low || m == Mood.veryLow);
}

/// A very high blood pressure reading in the last 2 days pauses hard exercise until a lower reading is logged.
/// 180 over 110 or more (ACSM relative contraindication for exercise is above 200/110; the app's urgent note
/// starts at 180/120, so this pauses a little earlier to stay on the safe side).
bool bloodPressureTooHigh(List<Measurement> readings, DateTime now) {
  bool recent(Measurement m) => now.difference(m.date) <= const Duration(days: 2) && !m.date.isAfter(now);
  Measurement? latest(String name) {
    final list = readings.where((m) => m.name == name && recent(m)).toList()..sort((a, b) => a.date.compareTo(b.date));
    return list.lastOrNull;
  }

  final top = latest('Blood pressure, top number');
  final bottom = latest('Blood pressure, bottom number');
  return (top != null && top.value >= 180) || (bottom != null && bottom.value >= 110);
}

const bloodPressurePauseNote =
    'Your last blood pressure reading was very high, so today is gentle movement only. Rest and measure again; '
    'log a lower reading to go back to your usual plan. If it stays this high, call your doctor today.';
