/// Pre-exercise health screen, modelled on the general questions of the
/// PAR-Q+ questionnaire. A "yes" to a serious question keeps the plan gentle;
/// a "yes" to a blocking one holds all workouts until the person confirms a
/// doctor has said they can exercise.
class SafetyQuestion {
  const SafetyQuestion(this.id, this.text, {this.serious = false, this.blocking = false});
  final String id;
  final String text;

  /// A yes here keeps the plan to gentle movement.
  final bool serious;

  /// A yes here holds workouts until a doctor's OK is confirmed.
  final bool blocking;
}

const safetyQuestions = <SafetyQuestion>[
  SafetyQuestion('heart', 'Has a doctor ever said you have a heart condition or high blood pressure?', serious: true),
  SafetyQuestion(
    'chest_pain',
    'Do you feel pain in your chest at rest, during daily activities, or when you are active?',
    serious: true,
    blocking: true,
  ),
  SafetyQuestion(
    'dizziness',
    'Have you lost balance because of dizziness, or lost consciousness, in the last 12 months?',
    serious: true,
  ),
  SafetyQuestion('chronic', 'Have you been diagnosed with another long-term medical condition?'),
  SafetyQuestion('medication', 'Do you take prescribed medicine for a long-term condition?'),
  SafetyQuestion('joint', 'Do you have a bone, joint or muscle problem that could get worse with more activity?'),
  SafetyQuestion(
    'supervised',
    'Has a doctor said you should only exercise with medical supervision?',
    serious: true,
    blocking: true,
  ),
];

/// Every health question answered "no". For tests and for showing what a complete set looks like.
const healthCheckAllNo = <String, bool>{
  'heart': false,
  'chest_pain': false,
  'dizziness': false,
  'chronic': false,
  'medication': false,
  'joint': false,
  'supervised': false,
};

/// Questions the person hasn't answered yet.
List<SafetyQuestion> unansweredSafety(Map<String, bool> answers) =>
    safetyQuestions.where((q) => answers[q.id] == null).toList();

class SafetyResult {
  const SafetyResult({
    required this.anyYes,
    required this.gentleOnly,
    required this.message,
    this.clearanceNeeded = false,
    this.unanswered = 0,
  });
  final bool anyYes;
  final bool gentleOnly;
  final String message;

  /// Workouts are held until the person confirms a doctor's OK.
  final bool clearanceNeeded;

  /// How many questions have no answer. A missing answer is never read as "no": the plan stays gentle until
  /// every question is answered.
  final int unanswered;

  /// Show [message] above the plan.
  bool get worthShowing => anyYes || unanswered > 0;
}

const unansweredMessage =
    'Please answer every question in the health check (Settings > Edit profile). Until then, your plan only has '
    'gentle movement.';

SafetyResult evaluateSafety(Map<String, bool> answers) {
  final yes = safetyQuestions.where((q) => answers[q.id] == true).toList();
  final unanswered = unansweredSafety(answers).length;
  if (yes.any((q) => q.blocking)) {
    return SafetyResult(
      anyYes: true,
      gentleOnly: true,
      clearanceNeeded: true,
      unanswered: unanswered,
      message:
          'Please see your doctor before you start exercising. The app will hold workouts until you tell it '
          'a doctor has said you can exercise. Then it starts gently.',
    );
  }
  if (unanswered > 0) {
    return SafetyResult(anyYes: yes.isNotEmpty, gentleOnly: true, unanswered: unanswered, message: unansweredMessage);
  }
  if (yes.isEmpty) {
    return const SafetyResult(
      anyYes: false,
      gentleOnly: false,
      message: 'No warning signs. Start slowly and build up.',
    );
  }
  final serious = yes.any((q) => q.serious);
  return SafetyResult(
    anyYes: true,
    gentleOnly: serious,
    message: serious
        ? 'Please talk to your doctor before starting. Until then, your plan only has gentle movement.'
        : 'Consider checking with your doctor or physiotherapist before you start. Begin gently.',
  );
}
