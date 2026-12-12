/// Symptom notes: periods, menopause or anything else. Notes only: the app never builds plans around cycle phases
/// (the evidence doesn't support it); it just suggests going gentler on a rough day.
library;

const symptomOptions = [
  'Period cramps',
  'Heavy bleeding',
  'Hot flushes',
  'Night sweats',
  'Poor sleep',
  'Low energy',
  'Joint aches',
  'Headache',
  'Low mood',
  'Bloating',
];

class SymptomNote {
  SymptomNote({required this.date, required this.symptoms, this.note = ''});
  final DateTime date;
  final Set<String> symptoms;
  final String note;

  String get id => date.toIso8601String();

  Map<String, dynamic> toJson() => {'date': id, 'symptoms': symptoms.toList(), 'note': note};

  factory SymptomNote.fromJson(Map<dynamic, dynamic> j) => SymptomNote(
    date: DateTime.parse('${j['date']}'),
    symptoms: {for (final s in (j['symptoms'] as List?) ?? const []) '$s'},
    note: '${j['note'] ?? ''}',
  );
}

/// Symptoms that call for a gentler session today. Heavy bleeding that soaks through protection every hour or two,
/// or that comes with dizziness, needs a doctor, not exercise advice.
const _rough = {'Period cramps', 'Heavy bleeding', 'Poor sleep', 'Low energy', 'Night sweats'};

/// A note for today's plan, or null. Uses only today's notes.
String? symptomAdvice(List<SymptomNote> notes, DateTime now) {
  final today = notes.where((n) => n.date.year == now.year && n.date.month == now.month && n.date.day == now.day);
  final s = {for (final n in today) ...n.symptoms};
  if (s.isEmpty) return null;
  if (s.contains('Heavy bleeding')) {
    return 'Go gentle today. If bleeding soaks a pad or tampon every 1 to 2 hours, or you feel dizzy or faint, '
        'skip the workout and talk to a doctor.';
  }
  if (s.any(_rough.contains)) {
    return 'A rough day: a lighter session or a walk counts. Gentle movement may help ease cramps.';
  }
  if (s.contains('Hot flushes')) return 'Keep cool: a fan, layers you can take off, and cold water nearby.';
  return null;
}

/// How often each symptom was noted in the past [days] days, most common first.
List<(String, int)> symptomCounts(List<SymptomNote> notes, DateTime now, {int days = 30}) {
  final from = now.subtract(Duration(days: days));
  final counts = <String, int>{};
  for (final n in notes.where((n) => !n.date.isBefore(from))) {
    for (final s in n.symptoms) {
      counts[s] = (counts[s] ?? 0) + 1;
    }
  }
  return [for (final e in counts.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
}
