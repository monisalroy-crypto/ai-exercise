/// What the phone and the Pixel Watch send each other. Both apps use this one file (through the local
/// watch_protocol package), so the two sides can't drift apart.
library;

const watchProtocolVersion = 1;

/// One exercise of today's session, as the watch shows it.
class WatchItem {
  const WatchItem({
    required this.id,
    required this.name,
    required this.sets,
    this.reps,
    this.seconds,
    required this.restSeconds,
    this.tip = '',
  });
  final String id;
  final String name;
  final int sets;
  final int? reps;
  final int? seconds;
  final int restSeconds;

  /// One short line on how to do it safely.
  final String tip;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'reps': ?reps,
    'seconds': ?seconds,
    'rest': restSeconds,
    'tip': tip,
  };

  static WatchItem? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], sets = j['sets'];
    if (id is! String || name is! String || sets is! num) return null;
    final reps = (j['reps'] as num?)?.toInt(), seconds = (j['seconds'] as num?)?.toInt();
    if (reps == null && seconds == null) return null;
    return WatchItem(
      id: id,
      name: name,
      sets: sets.toInt().clamp(1, 10),
      reps: reps,
      seconds: seconds,
      restSeconds: ((j['rest'] as num?)?.toInt() ?? 60).clamp(0, 300),
      tip: j['tip'] is String ? j['tip'] as String : '',
    );
  }
}

/// Today's session for the watch. [day] is the date it is for (yyyy-mm-dd), so the watch never runs yesterday's plan.
class WatchSession {
  const WatchSession({required this.day, required this.title, required this.person, required this.items});
  final String day;
  final String title;
  final String person;
  final List<WatchItem> items;

  Map<String, Object?> toJson() => {
    'v': watchProtocolVersion,
    'day': day,
    'title': title,
    'person': person,
    'items': [for (final i in items) i.toJson()],
  };

  static WatchSession? fromJson(Object? j) {
    if (j is! Map || j['v'] != watchProtocolVersion) return null;
    final day = j['day'], title = j['title'], person = j['person'], items = j['items'];
    if (day is! String || title is! String || items is! List) return null;
    return WatchSession(
      day: day,
      title: title,
      person: person is String ? person : '',
      items: [for (final i in items) ?WatchItem.fromJson(i)],
    );
  }
}

/// A session finished on the watch, sent back so the phone can log it.
class WatchFinished {
  const WatchFinished({
    required this.id,
    required this.date,
    required this.minutes,
    required this.setsDone,
    required this.person,
    this.heartAvg,
    this.heartMax,
  });
  final String id;
  final DateTime date;
  final int minutes;

  /// Average and highest heart rate during the session, from the watch's sensor (null when it gave none).
  final int? heartAvg;
  final int? heartMax;

  /// Exercise id to sets done. Exercises with none were skipped.
  final Map<String, int> setsDone;

  /// Who the session was for, so the phone logs it to the right family member.
  final String person;

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'minutes': minutes,
    'sets': setsDone,
    'person': person,
    if (heartAvg != null) 'heartAvg': heartAvg,
    if (heartMax != null) 'heartMax': heartMax,
  };

  static WatchFinished? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], date = DateTime.tryParse('${j['date']}'), sets = j['sets'];
    if (id is! String || date == null || sets is! Map) return null;
    return WatchFinished(
      id: id,
      date: date,
      minutes: ((j['minutes'] as num?)?.toInt() ?? 0).clamp(0, 300),
      setsDone: {
        for (final e in sets.entries)
          if (e.value is num && (e.value as num) > 0) '${e.key}': (e.value as num).toInt(),
      },
      person: j['person'] is String ? j['person'] as String : '',
      heartAvg: _bpm(j['heartAvg']),
      heartMax: _bpm(j['heartMax']),
    );
  }

  /// A believable heart rate (30 to 230 beats a minute), or null.
  static int? _bpm(Object? v) => v is num && v >= 30 && v <= 230 ? v.round() : null;
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Summary of heart-rate readings taken during a session: average and highest, ignoring impossible values.
({int? avg, int? max}) heartSummary(List<int> bpm) {
  final ok = [
    for (final b in bpm)
      if (b >= 30 && b <= 230) b,
  ];
  if (ok.isEmpty) return (avg: null, max: null);
  return (avg: (ok.reduce((a, b) => a + b) / ok.length).round(), max: ok.reduce((a, b) => a > b ? a : b));
}
