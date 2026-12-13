import 'dart:convert';
import 'dart:io' show gzip;

import 'exercise_library.dart';
import 'models.dart';
import 'plan_builder.dart';

/// A weekly plan a coach or physio writes for one client. Shared as a QR code, a file or a text code:
/// no accounts and no server.
class CoachPlan {
  CoachPlan({
    required this.id,
    required this.coachName,
    required this.clientName,
    required this.created,
    required this.days,
    this.note = '',
    this.questions = const [],
    this.family = false,
  });

  final String id;
  final String coachName;
  final String clientName;
  final DateTime created;

  /// Weekday (1 = Monday ... 7 = Sunday) -> exercises with the coach's dose.
  final Map<int, List<Prescribed>> days;
  final String note;

  /// Weekly check-in questions the coach wants answered (at most [maxCheckInQuestions]).
  final List<String> questions;

  /// Made by a relative helping out (caregiver mode), not a coach or physio: the app uses family words and a
  /// simpler weekly card.
  final bool family;

  /// What the app calls the plan's author: "coach or physio", or "family helper".
  String get helperWord => family ? 'family helper' : 'coach or physio';

  bool get isEmpty => days.values.every((d) => d.isEmpty);
  int get exerciseCount => days.values.fold(0, (s, d) => s + d.length);

  CoachPlan copyWith({
    String? clientName,
    String? coachName,
    Map<int, List<Prescribed>>? days,
    String? note,
    List<String>? questions,
    bool? family,
  }) => CoachPlan(
    id: id,
    coachName: coachName ?? this.coachName,
    clientName: clientName ?? this.clientName,
    created: DateTime.now(),
    days: days ?? this.days,
    note: note ?? this.note,
    questions: questions ?? this.questions,
    family: family ?? this.family,
  );

  /// Days a week with exercises: the sessions the client is asked to do.
  int get sessionsPerWeek => days.values.where((d) => d.isNotEmpty).length;

  Map<String, dynamic> toJson() => {
    'format': coachPlanFormat,
    'v': 1,
    'id': id,
    'coach': coachName,
    'client': clientName,
    'created': created.toIso8601String(),
    'note': note,
    if (questions.isNotEmpty) 'questions': questions,
    if (family) 'family': true,
    'days': {
      for (final e in days.entries)
        if (e.value.isNotEmpty) '${e.key}': [for (final x in e.value) x.toJson()],
    },
  };

  /// Reads a plan, keeping only exercises this version of the app knows. Throws [FormatException] if it isn't one.
  factory CoachPlan.fromJson(Map<dynamic, dynamic> j) {
    if (j['format'] != coachPlanFormat) throw const FormatException('Not a coach plan');
    if (((j['v'] as num?) ?? 1) > coachFileVersion) throw const NewerFileException();
    final days = <int, List<Prescribed>>{};
    for (final e in ((j['days'] as Map?) ?? const {}).entries) {
      final wd = int.tryParse('${e.key}');
      if (wd == null || wd < 1 || wd > 7) continue;
      days[wd] = _capDay([
        for (final x in (e.value as List).whereType<Map>())
          if (_safeDose(x) case final p? when exercisesById.containsKey(p.exerciseId)) p,
      ]);
    }
    return CoachPlan(
      id: '${j['id'] ?? ''}',
      coachName: _clip('${j['coach'] ?? ''}', 60),
      clientName: _clip('${j['client'] ?? ''}', 60),
      created: DateTime.tryParse('${j['created']}') ?? DateTime.now(),
      days: days,
      note: _clip('${j['note'] ?? ''}', 500),
      questions: [
        for (final q in ((j['questions'] as List?) ?? const []).take(maxCheckInQuestions))
          if ('$q'.trim().isNotEmpty) _clip('$q'.trim(), 200),
      ],
      family: j['family'] == true,
    );
  }
}

const maxCheckInQuestions = 10;

/// How the client felt about one exercise, sent back to the coach.
enum ExerciseFeedback { tooEasy, justRight, tooHard, hurt, unclear }

String exerciseFeedbackLabel(ExerciseFeedback f) => switch (f) {
  ExerciseFeedback.tooEasy => 'Too easy',
  ExerciseFeedback.justRight => 'Just right',
  ExerciseFeedback.tooHard => 'Too hard',
  ExerciseFeedback.hurt => 'It hurt',
  ExerciseFeedback.unclear => 'Not sure how',
};

/// Share of asked-for sessions done, week by week since [since] (0 to 100), or null with nothing asked.
int? adherencePercent(CoachPlan plan, List<WorkoutLog> sessions, {required DateTime since, required DateTime now}) {
  final perWeek = plan.sessionsPerWeek;
  if (perWeek == 0) return null;
  final days = now.difference(since).inDays;
  final weeks = days < 7 ? 1 : days ~/ 7;
  final asked = perWeek * weeks;
  final done = sessions.where((s) => !s.date.isBefore(since) && !s.date.isAfter(now)).length;
  return (done * 100 / asked).round().clamp(0, 100);
}

/// Things a coach should look at first in a progress report.
List<String> coachFlags(CoachPlan plan, ProgressReport r) {
  final since = r.sessions.isEmpty ? r.made : r.sessions.map((s) => s.date).reduce((a, b) => a.isBefore(b) ? a : b);
  final adh = adherencePercent(
    plan,
    r.sessions,
    since: plan.created.isBefore(since) ? plan.created : since,
    now: r.made,
  );
  return [
    if (r.pain.any((p) => p.$2 >= 6)) 'Pain of 6 or more out of 10 reported',
    if (adh != null && adh < 50) 'Did $adh% of the asked-for sessions',
    for (final e in r.feedback.entries)
      if (e.value == ExerciseFeedback.hurt) 'Said ${_exerciseName(e.key)} hurt',
    for (final e in r.feedback.entries)
      if (e.value == ExerciseFeedback.unclear) 'Not sure how to do ${_exerciseName(e.key)}',
  ];
}

String _exerciseName(String id) => exercisesById[id]?.name ?? id;

const coachPlanFormat = 'ai-exercise-coach-plan';

/// The newest coach file version this app reads.
const coachFileVersion = 1;

/// A plan or progress file made by a newer version of the app.
class NewerFileException implements FormatException {
  const NewerFileException();
  @override
  String get message => 'Made by a newer version of AI Exercise';
  @override
  int? get offset => null;
  @override
  dynamic get source => null;
}

/// Most exercises and sets one day of a coach plan may hold. Anything past this is left out, so a damaged
/// or tampered file can't load an extreme day.
const maxExercisesPerDay = 15;
const maxSetsPerDay = 40;

List<Prescribed> _capDay(List<Prescribed> list) {
  final out = <Prescribed>[];
  var sets = 0;
  for (final x in list) {
    if (out.length >= maxExercisesPerDay || sets + x.sets > maxSetsPerDay) break;
    out.add(x);
    sets += x.sets;
  }
  return out;
}

/// Plans older than this are shown with a reminder to ask for an update.
const planStaleAfter = Duration(days: 84);

/// Whether the text holds a coach plan or progress file made by a newer app version.
bool needsNewerApp(String text) {
  try {
    final j = jsonDecode(text.trim());
    return j is Map &&
        (j['format'] == coachPlanFormat || j['format'] == progressFormat) &&
        ((j['v'] as num?) ?? 1) > coachFileVersion;
  } catch (_) {
    return false;
  }
}

const progressFormat = 'ai-exercise-progress';
const _codePrefix = 'AIEX-PLAN:';

String _clip(String s, int n) => s.length > n ? s.substring(0, n) : s;

Prescribed? _safeDose(Map<dynamic, dynamic> x) {
  try {
    final p = Prescribed.fromJson(x);
    if (p.sets < 1 || p.sets > 10) return null;
    if (p.reps != null && (p.reps! < 1 || p.reps! > 200)) return null;
    if (p.seconds != null && (p.seconds! < 1 || p.seconds! > 600)) return null;
    return Prescribed(
      exerciseId: p.exerciseId,
      sets: p.sets,
      reps: p.reps,
      seconds: p.seconds,
      note: _clip(p.note, 200),
    );
  } catch (_) {
    return null;
  }
}

/// Short text code for a QR code or a message: compressed so a week's plan fits in one QR code.
String planToCode(CoachPlan plan) =>
    _codePrefix + base64Url.encode(gzip.encode(utf8.encode(jsonEncode(plan.toJson())))).replaceAll('=', '');

/// Finds a plan in a QR code, a pasted message or a file's text. Null if there isn't one.
CoachPlan? planFromText(String text) {
  try {
    final i = text.indexOf(_codePrefix);
    if (i >= 0) {
      var b = RegExp(r'[A-Za-z0-9_-]+').matchAsPrefix(text, i + _codePrefix.length)?.group(0) ?? '';
      b += '=' * ((4 - b.length % 4) % 4);
      return CoachPlan.fromJson(jsonDecode(utf8.decode(gzip.decode(base64Url.decode(b)))) as Map);
    }
    final j = jsonDecode(text.trim());
    if (j is Map && j['format'] == coachPlanFormat) return CoachPlan.fromJson(j);
  } catch (_) {}
  return null;
}

/// QR codes hold up to about 2,900 bytes; leave room for error correction.
bool fitsInQr(String code) => code.length <= 2000;

/// What a client sends back: sessions done since the plan arrived, set by set.
class ProgressReport {
  ProgressReport({
    required this.planId,
    required this.clientName,
    required this.made,
    required this.sessions,
    this.pain = const [],
    this.feedback = const {},
    this.checkIn = const [],
  });
  final String planId;
  final String clientName;
  final DateTime made;
  final List<WorkoutLog> sessions;

  /// (date, 0-10 score, kind) pain check-ins.
  final List<(DateTime, int, String)> pain;

  /// Exercise id -> how the client felt about it.
  final Map<String, ExerciseFeedback> feedback;

  /// (question, answer) pairs from the coach's check-in questions.
  final List<(String, String)> checkIn;

  Map<String, dynamic> toJson() => {
    'format': progressFormat,
    'v': 1,
    'plan': planId,
    'client': clientName,
    'made': made.toIso8601String(),
    'sessions': [
      for (final s in sessions)
        {
          'date': s.date.toIso8601String(),
          'minutes': s.minutes,
          'rpe': s.rpe,
          'exercises': s.exerciseIds,
          'amounts': s.amounts,
          'setReps': s.setReps,
          'loadsKg': s.loadsKg,
          'form': s.formScores,
          'effort': s.effort,
        },
    ],
    'pain': [
      for (final p in pain) {'date': p.$1.toIso8601String(), 'score': p.$2, 'kind': p.$3},
    ],
    if (feedback.isNotEmpty) 'feedback': {for (final e in feedback.entries) e.key: e.value.name},
    if (checkIn.isNotEmpty)
      'checkIn': [
        for (final c in checkIn) {'q': c.$1, 'a': c.$2},
      ],
  };

  /// A copy without the parts the person chose not to share.
  ProgressReport without({bool pain = false, bool form = false, bool loads = false}) => ProgressReport(
    planId: planId,
    clientName: clientName,
    made: made,
    sessions: [
      for (final s in sessions)
        WorkoutLog.fromJson({...s.toJson(), if (form) 'formScores': null, if (loads) 'loadsKg': null}),
    ],
    pain: pain ? const [] : this.pain,
    feedback: feedback,
    checkIn: checkIn,
  );

  factory ProgressReport.fromJson(Map<dynamic, dynamic> j) {
    if (j['format'] != progressFormat) throw const FormatException('Not a progress report');
    if (((j['v'] as num?) ?? 1) > coachFileVersion) throw const NewerFileException();
    return ProgressReport(
      planId: '${j['plan'] ?? ''}',
      clientName: _clip('${j['client'] ?? ''}', 60),
      made: DateTime.tryParse('${j['made']}') ?? DateTime.now(),
      sessions: [
        for (final (i, s) in ((j['sessions'] as List?) ?? const []).whereType<Map>().indexed)
          WorkoutLog.fromJson({
            'id': 'r$i',
            'date': s['date'],
            'exerciseIds': s['exercises'] ?? const [],
            'minutes': s['minutes'],
            'rpe': s['rpe'],
            'amounts': s['amounts'],
            'setReps': s['setReps'],
            'loadsKg': s['loadsKg'],
            'formScores': s['form'],
            'effort': s['effort'],
          }),
      ],
      pain: [
        for (final p in ((j['pain'] as List?) ?? const []).whereType<Map>())
          if (DateTime.tryParse('${p['date']}') case final d?)
            (d, ((p['score'] as num?) ?? 0).toInt(), _clip('${p['kind'] ?? ''}', 40)),
      ],
      feedback: {
        for (final e in ((j['feedback'] as Map?) ?? const {}).entries)
          _clip('${e.key}', 60): ?ExerciseFeedback.values.where((f) => f.name == '${e.value}').firstOrNull,
      },
      checkIn: [
        for (final c in ((j['checkIn'] as List?) ?? const []).whereType<Map>().take(maxCheckInQuestions))
          (_clip('${c['q'] ?? ''}', 200), _clip('${c['a'] ?? ''}', 1000)),
      ],
    );
  }
}

/// Reads a progress report file's text. Null if it isn't one.
ProgressReport? reportFromText(String text) {
  try {
    final j = jsonDecode(text.trim());
    if (j is Map) return ProgressReport.fromJson(j);
  } catch (_) {}
  return null;
}

/// The client's week with the coach's exercises on the coach's days. Other days, warm-ups, cool-downs and the
/// app's safety rules stay. Exercises the person has paused because of pain, and any that fail the safety checks
/// for prescribed moves ([suitsPrescribed]), are left out; the notes name the second kind.
WeeklyPlan applyCoachPlan(WeeklyPlan base, CoachPlan coach, Profile p, {bool pauseForPain = false}) {
  final who = coach.coachName.isEmpty ? 'your coach' : coach.coachName;
  if (base.blocked || p.safeMode) return base;
  if (pauseForPain) {
    return WeeklyPlan(
      days: base.days,
      notes: ['The plan from $who is paused while you have pain or a flare-up. Tell them how you feel.', ...base.notes],
      gentleOnly: base.gentleOnly,
      maxLevel: base.maxLevel,
    );
  }
  final ok = suitsPrescribed(p, gentle: base.gentleOnly);
  final leftOut = <Exercise>[
    for (final list in coach.days.values)
      for (final x in list)
        if (exercisesById[x.exerciseId] case final e? when !p.pausedExercises.contains(e.id) && !ok(e)) e,
  ];
  final days = [
    for (final d in base.days)
      if (coach.days[d.weekday] case final list? when list.isNotEmpty)
        PlanDay(
          weekday: d.weekday,
          type: DayType.workout,
          title: 'From $who',
          warmUp: d.warmUp,
          main: [
            for (final x in list)
              if (exercisesById[x.exerciseId] case final e? when ok(e))
                PlannedExercise(e, sets: x.sets, reps: x.reps, seconds: x.seconds),
          ],
          physio: d.physio,
          coolDown: d.coolDown,
        )
      else
        d,
  ];
  return WeeklyPlan(
    days: days,
    notes: [
      'Days marked "From $who" follow the plan they sent. '
          'Stop if anything causes sharp pain and tell them.',
      ?leftOutNote(leftOut, who),
      if (coach.note.isNotEmpty) 'Note from $who: ${coach.note}',
      ...base.notes,
    ],
    gentleOnly: base.gentleOnly,
    maxLevel: base.maxLevel,
  );
}

/// Caregiver mode: a short, plain message about the past 7 days that a parent can send to the relative who set up
/// their plan. Readable in any chat app, so the relative doesn't need to open a file. Pain shows only if [withPain].
String weeklyCardText(ProgressReport r, {required int sessionsAsked, required DateTime now, bool withPain = true}) {
  final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
  final week = r.sessions.where((s) => !s.date.isBefore(from) && !s.date.isAfter(now)).toList();
  final minutes = week.fold<int>(0, (a, s) => a + s.minutes);
  final pains = withPain ? r.pain.where((p) => !p.$1.isBefore(from) && !p.$1.isAfter(now)).toList() : const [];
  final name = r.clientName.trim().isEmpty ? 'My' : '${r.clientName.trim()}\'s';
  final lines = <String>[
    '$name week in AI Exercise',
    if (week.isEmpty)
      'No workouts this week.'
    else
      '${week.length} workout${week.length == 1 ? '' : 's'}'
          '${sessionsAsked > 0 ? ' of $sessionsAsked planned' : ''}, $minutes minutes in total.',
    if (pains.isNotEmpty) 'Highest pain: ${pains.map((p) => p.$2).reduce((a, b) => a > b ? a : b)} out of 10.',
    for (final e in r.feedback.entries)
      if (e.value == ExerciseFeedback.hurt || e.value == ExerciseFeedback.unclear)
        '${_exerciseName(e.key)}: ${exerciseFeedbackLabel(e.value).toLowerCase()}.',
    for (final (q, a) in r.checkIn) '$q $a',
  ];
  return lines.join('\n');
}
