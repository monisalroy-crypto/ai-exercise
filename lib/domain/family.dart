/// Family team challenge: everyone's active minutes add up toward one shared
/// goal. There is deliberately no ranking: the app shows the team total and
/// who has joined in, never who did the most.
class FamilyChallenge {
  const FamilyChallenge({
    required this.id,
    required this.title,
    required this.goalMinutes,
    required this.start,
    required this.days,
    this.updates = const {},
  });

  final String id;
  final String title;
  final int goalMinutes;
  final DateTime start;
  final int days;

  /// Latest minutes reported from family members on other phones: name -> minutes.
  final Map<String, int> updates;

  DateTime get end => DateTime(start.year, start.month, start.day + days);
  bool activeOn(DateTime now) => !now.isBefore(start) && now.isBefore(end);

  FamilyChallenge withUpdate(String name, int minutes) => FamilyChallenge(
    id: id,
    title: title,
    goalMinutes: goalMinutes,
    start: start,
    days: days,
    updates: {...updates, name: minutes},
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'goalMinutes': goalMinutes,
    'start': start.toIso8601String(),
    'days': days,
    'updates': updates,
  };
  factory FamilyChallenge.fromJson(Map<dynamic, dynamic> j) => FamilyChallenge(
    id: j['id'] as String,
    title: j['title'] as String,
    goalMinutes: (j['goalMinutes'] as num).toInt(),
    start: DateTime.parse(j['start'] as String),
    days: (j['days'] as num).toInt(),
    updates: Map<String, int>.from((j['updates'] as Map?) ?? const {}),
  );

  /// A short code family members paste into their app to join the same challenge.
  String get joinCode => 'AIEX-JOIN|$id|$goalMinutes|$days|${_ymd(start)}|$title';

  /// A short code with this phone's minutes, to send to the rest of the family.
  String updateCode(String name, int minutes) => 'AIEX-TEAM|$id|$name|$minutes';
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Ready-made team goals, sized for a family of 2 to 5.
const challengeIdeas = [
  ('Move together this week', 600, 7),
  ('Family month of movement', 2400, 28),
  ('Weekend warriors', 240, 3),
];

sealed class ParsedCode {}

class JoinCode extends ParsedCode {
  JoinCode(this.challenge);
  final FamilyChallenge challenge;
}

class UpdateCode extends ParsedCode {
  UpdateCode(this.challengeId, this.name, this.minutes);
  final String challengeId;
  final String name;
  final int minutes;
}

/// Finds a join or update code anywhere in pasted text (for example a whole
/// WhatsApp message). Returns null if there isn't a valid one.
ParsedCode? parseFamilyCode(String text) {
  final m = RegExp(r'AIEX-(JOIN|TEAM)\|[^\n]+').firstMatch(text);
  if (m == null) return null;
  final parts = m.group(0)!.trim().split('|');
  try {
    if (m.group(1) == 'JOIN' && parts.length >= 6) {
      final goal = int.parse(parts[2]);
      final days = int.parse(parts[3]);
      if (goal <= 0 || days <= 0 || days > 366) return null;
      return JoinCode(
        FamilyChallenge(
          id: parts[1],
          goalMinutes: goal,
          days: days,
          start: DateTime.parse(parts[4]),
          title: parts.sublist(5).join('|').trim(),
        ),
      );
    }
    if (m.group(1) == 'TEAM' && parts.length == 4) {
      final minutes = int.parse(parts[3]);
      final name = parts[2].trim();
      if (name.isEmpty || minutes < 0 || minutes > 100000) return null;
      return UpdateCode(parts[1], name, minutes);
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// Active minutes inside the challenge window.
int minutesIn(FamilyChallenge c, Iterable<(DateTime, int)> sessions) =>
    sessions.where((s) => !s.$1.isBefore(c.start) && s.$1.isBefore(c.end)).fold(0, (sum, s) => sum + s.$2);
