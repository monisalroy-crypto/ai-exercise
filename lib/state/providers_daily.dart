part of 'providers.dart';

// Breaks, illness, pacing, coach, programmes, readiness and food targets.

/// Breaks from sitting the person logged ("I stood up and moved"), last 30 days.
class MoveBreaksNotifier extends Notifier<List<DateTime>> {
  String get _key => 'moveBreaks:${ref.watch(activeProfileProvider)?.id}';

  @override
  List<DateTime> build() => [
    for (final s in ref.read(storageProvider).read<List<dynamic>>(_key) ?? const []) ?DateTime.tryParse('$s'),
  ];

  Future<void> add() async {
    final now = DateTime.now();
    state = [
      for (final d in state)
        if (now.difference(d) < const Duration(days: 30)) d,
      now,
    ];
    await ref.read(storageProvider).write(_key, [for (final d in state) d.toIso8601String()]);
  }
}

final moveBreaksProvider = NotifierProvider<MoveBreaksNotifier, List<DateTime>>(MoveBreaksNotifier.new);

/// "I'm ill" record for the active person (returning-after-illness rule).
class IllnessNotifier extends Notifier<IllnessRecord?> {
  String get _key => 'illness:${ref.watch(activeProfileProvider)?.id}';

  @override
  IllnessRecord? build() {
    final r = IllnessRecord.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));
    if (r != null && r.stageAt(DateTime.now()) == IllnessStage.none) return null;
    return r;
  }

  Future<void> set(IllnessRecord? r) async {
    state = r;
    await ref.read(storageProvider).write(_key, r?.toJson());
  }
}

final illnessProvider = NotifierProvider<IllnessNotifier, IllnessRecord?>(IllnessNotifier.new);

/// Pacing mode for the active person, with the "crash" reports and when the app last asked.
typedef PacingState = ({bool on, List<DateTime> crashes, DateTime? lastAsked});

class PacingNotifier extends Notifier<PacingState> {
  String get _key => 'pacing:${ref.watch(activeProfileProvider)?.id}';

  @override
  PacingState build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    return (
      on: raw?['on'] == true,
      crashes: [for (final c in (raw?['crashes'] as List?) ?? const []) ?DateTime.tryParse('$c')],
      lastAsked: DateTime.tryParse('${raw?['lastAsked']}'),
    );
  }

  Future<void> _save(PacingState s) async {
    state = s;
    await ref.read(storageProvider).write(_key, {
      'on': s.on,
      'crashes': [
        for (final c in s.crashes)
          if (DateTime.now().difference(c) < const Duration(days: 60)) c.toIso8601String(),
      ],
      'lastAsked': s.lastAsked?.toIso8601String(),
    });
  }

  Future<void> setOn(bool on) => _save((on: on, crashes: state.crashes, lastAsked: state.lastAsked));

  /// Answer to "did you crash after your last session?".
  Future<void> answer({required bool crashed}) =>
      _save((on: state.on, crashes: [...state.crashes, if (crashed) DateTime.now()], lastAsked: DateTime.now()));
}

final pacingProvider = NotifierProvider<PacingNotifier, PacingState>(PacingNotifier.new);

/// The plan this person's coach or physio sent (client side).
class CoachPlanNotifier extends Notifier<CoachPlan?> {
  String get _key => 'coachPlan:${ref.watch(activeProfileProvider)?.id}';

  @override
  CoachPlan? build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null) return null;
    try {
      return CoachPlan.fromJson(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> set(CoachPlan? plan) async {
    state = plan;
    plan == null
        ? await ref.read(storageProvider).delete(_key)
        : await ref.read(storageProvider).write(_key, plan.toJson());
  }
}

final coachPlanProvider = NotifierProvider<CoachPlanNotifier, CoachPlan?>(CoachPlanNotifier.new);

/// Coach side: the people this phone's owner coaches. One plan and the progress reports received for each.
class CoachClient {
  CoachClient({required this.plan, this.reports = const []});
  final CoachPlan plan;
  final List<ProgressReport> reports;

  String get id => plan.id;

  Map<String, dynamic> toJson() => {
    'plan': plan.toJson(),
    'reports': [for (final r in reports) r.toJson()],
  };

  factory CoachClient.fromJson(Map<dynamic, dynamic> j) => CoachClient(
    plan: CoachPlan.fromJson(j['plan'] as Map),
    reports: [for (final r in ((j['reports'] as List?) ?? const []).whereType<Map>()) ProgressReport.fromJson(r)],
  );
}

class CoachClientsNotifier extends Notifier<List<CoachClient>> {
  static const _key = 'coachClients';

  @override
  List<CoachClient> build() {
    final raw = ref.read(storageProvider).read<List<dynamic>>(_key) ?? const [];
    return [for (final r in raw.whereType<Map>()) ?_tryClient(r)];
  }

  static CoachClient? _tryClient(Map<dynamic, dynamic> r) {
    try {
      return CoachClient.fromJson(r);
    } on FormatException {
      return null;
    }
  }

  Future<void> upsert(CoachClient c) async {
    final i = state.indexWhere((x) => x.id == c.id);
    state = i < 0 ? [...state, c] : [...state.sublist(0, i), c, ...state.sublist(i + 1)];
    await ref.read(storageProvider).write(_key, [for (final x in state) x.toJson()]);
  }

  Future<void> remove(String id) async {
    state = state.where((x) => x.id != id).toList();
    await ref.read(storageProvider).write(_key, [for (final x in state) x.toJson()]);
  }
}

final coachClientsProvider = NotifierProvider<CoachClientsNotifier, List<CoachClient>>(CoachClientsNotifier.new);

/// The person's chosen ready-made program and when they started it.
class ProgramChoiceNotifier extends Notifier<({String id, DateTime start})?> {
  String get _key => 'program:${ref.watch(activeProfileProvider)?.id}';

  @override
  ({String id, DateTime start})? build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null || raw['id'] == null) return null;
    return (id: raw['id'] as String, start: DateTime.parse(raw['start'] as String));
  }

  Future<void> start(String id) async {
    final now = DateTime.now();
    state = (id: id, start: DateTime(now.year, now.month, now.day));
    await ref.read(storageProvider).write(_key, {'id': id, 'start': state!.start.toIso8601String()});
  }

  Future<void> stop() async {
    state = null;
    await ref.read(storageProvider).write(_key, <String, dynamic>{});
  }
}

final programChoiceProvider = NotifierProvider<ProgramChoiceNotifier, ({String id, DateTime start})?>(
  ProgramChoiceNotifier.new,
);

/// The active program and its current week, or null when none is running or
/// it has finished.
final activeProgramProvider = Provider<(Program, int)?>((ref) {
  final c = ref.watch(programChoiceProvider);
  if (c == null) return null;
  final prog = programById(c.id);
  if (prog == null) return null;
  final week = programWeek(c.start, DateTime.now());
  return week > prog.weeks ? null : (prog, week);
});

/// Today's morning check for the active person, or null if not done today.
class ReadinessCheckNotifier extends Notifier<ReadinessCheck?> {
  String get _key => 'readiness:${ref.watch(activeProfileProvider)?.id}';

  @override
  ReadinessCheck? build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null) return null;
    final c = ReadinessCheck.fromJson(raw);
    final now = DateTime.now();
    return c.date.year == now.year && c.date.month == now.month && c.date.day == now.day ? c : null;
  }

  Future<void> save(ReadinessCheck c) async {
    state = c;
    await ref.read(storageProvider).write(_key, c.toJson());
  }

  Future<void> clear() async {
    state = null;
    await ref.read(storageProvider).delete(_key);
  }
}

final readinessCheckProvider = NotifierProvider<ReadinessCheckNotifier, ReadinessCheck?>(ReadinessCheckNotifier.new);

/// Today's readiness, or "ready" when the person skipped the check.
final readinessProvider = Provider<Readiness>((ref) {
  final c = ref.watch(readinessCheckProvider);
  return c == null ? Readiness.ready : readinessFor(c, ref.watch(workoutLogProvider));
});

final nutritionTargetsProvider = Provider<NutritionTargets?>((ref) {
  final p = ref.watch(activeProfileProvider);
  if (p == null) return null;
  final base = targetsFor(p);
  if (!ref.watch(adaptiveCaloriesProvider)) return base;
  final a = ref.watch(adaptiveResultProvider);
  return a == null ? base : withCalories(base, a);
});

/// What the food log and weight trend say about calorie needs (null when there isn't enough data yet).
final adaptiveResultProvider = Provider<AdaptiveCalories?>((ref) {
  final p = ref.watch(activeProfileProvider);
  if (p == null) return null;
  return adaptiveCalories(p, ref.watch(foodProvider), ref.watch(weightLogProvider));
});

/// Generic per-profile list store for food entries and workout logs.
abstract class ProfileListNotifier<T> extends Notifier<List<T>> {
  String get prefix;
  T fromJson(Map<dynamic, dynamic> j);
  Map<String, dynamic> toJson(T item);
  String idOf(T item);

  String? get _pid => ref.watch(activeProfileProvider)?.id;
  String get _key => '$prefix:$_pid';

  @override
  List<T> build() {
    if (_pid == null) return const [];
    final raw = ref.read(storageProvider).read<List<dynamic>>(_key) ?? const [];
    return raw.map((e) => fromJson(e as Map)).toList();
  }

  Future<void> _save() => ref.read(storageProvider).write(_key, state.map(toJson).toList());

  Future<void> add(T item) async {
    state = [...state, item];
    await _save();
  }

  /// Adds several at once, skipping any whose id is already saved.
  Future<void> addAll(Iterable<T> items) async {
    final have = {for (final x in state) idOf(x)};
    state = [...state, ...items.where((x) => !have.contains(idOf(x)))];
    await _save();
  }

  Future<void> remove(String id) async {
    state = state.where((x) => idOf(x) != id).toList();
    await _save();
  }
}
