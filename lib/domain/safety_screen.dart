/// Pre-exercise health screen, modelled on the general questions of the
/// PAR-Q+ questionnaire. A "yes" does not block the app; it switches the plan
/// to gentle mode and tells the person to speak to a doctor first.
class SafetyQuestion {
  const SafetyQuestion(this.id, this.text, {this.serious = false});
  final String id;
  final String text;

  /// A yes here keeps the plan to gentle mobility until a doctor clears it.
  final bool serious;
}

const safetyQuestions = <SafetyQuestion>[
  SafetyQuestion(
    'heart',
    'Has a doctor ever said you have a heart condition or high blood pressure?',
    serious: true,
  ),
  SafetyQuestion(
    'chest_pain',
    'Do you feel pain in your chest at rest, during daily activities, or when you are active?',
    serious: true,
  ),
  SafetyQuestion(
    'dizziness',
    'Have you lost balance because of dizziness, or lost consciousness, in the last 12 months?',
    serious: true,
  ),
  SafetyQuestion(
    'chronic',
    'Have you been diagnosed with another long-term medical condition?',
  ),
  SafetyQuestion(
    'medication',
    'Do you take prescribed medicine for a long-term condition?',
  ),
  SafetyQuestion(
    'joint',
    'Do you have a bone, joint or muscle problem that could get worse with more activity?',
  ),
  SafetyQuestion(
    'supervised',
    'Has a doctor said you should only exercise with medical supervision?',
    serious: true,
  ),
];

class SafetyResult {
  const SafetyResult({required this.anyYes, required this.gentleOnly, required this.message});
  final bool anyYes;
  final bool gentleOnly;
  final String message;
}

SafetyResult evaluateSafety(Map<String, bool> answers) {
  final yes = safetyQuestions.where((q) => answers[q.id] == true).toList();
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
