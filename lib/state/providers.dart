import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/health_service.dart';
import '../core/storage.dart';
import '../core/watch_link.dart';
import '../domain/camera_check.dart';
import '../domain/food_library.dart';
import '../domain/saved_lookups.dart';
import '../domain/comeback.dart';
import '../domain/rotation.dart';
import '../domain/week_changes.dart';
import '../domain/symptoms.dart';
import '../domain/watch_protocol.dart';
import '../domain/family.dart';
import '../domain/fasting.dart';
import '../domain/gym.dart';
import '../domain/meal_plan.dart';
import '../domain/allergens.dart';
import '../domain/cardio.dart';
import '../domain/coach.dart';
import '../domain/models.dart';
import '../domain/recovery_rules.dart';
import '../domain/nutrition.dart';
import '../domain/plan_builder.dart';
import '../domain/programs.dart';
import '../domain/progression.dart';
import '../domain/readiness.dart';
import '../domain/safety.dart';
import '../pose/body_scan.dart';
import '../pose/form_rules.dart';

const uuid = Uuid();

/// Overridden in main() with the opened storage.
final storageProvider = Provider<Storage>((ref) => throw UnimplementedError());

/// Profiles on this phone. One is the owner; extra profiles can be added for a
/// child the owner manages. Each family member's own phone has its own data.
class ProfilesNotifier extends Notifier<List<Profile>> {
  static const _key = 'profiles';

  @override
  List<Profile> build() {
    final raw = ref.read(storageProvider).read<List<dynamic>>(_key) ?? const [];
    return raw.map((e) => Profile.fromJson(e as Map)).toList();
  }

  Future<void> _save() => ref.read(storageProvider).write(_key, state.map((p) => p.toJson()).toList());

  Future<void> upsert(Profile p) async {
    final i = state.indexWhere((x) => x.id == p.id);
    final next = [...state];
    if (i < 0) {
      next.add(p);
    } else {
      next[i] = p;
    }
    state = next;
    await _save();
  }

  /// Deletes the profile and everything stored for it: workouts, food, pain,
  /// mood, scans, water, swaps and kept photos.
  Future<void> remove(String id) async {
    state = state.where((p) => p.id != id).toList();
    await _save();
    final storage = ref.read(storageProvider);
    for (final k in storage.keys.where((k) => k.contains(':$id')).toList()) {
      await storage.delete(k);
    }
    if (storage.read<String>('activeProfile') == id) await storage.delete('activeProfile');
    if (storage.read<String>('healthProfileId') == id) await storage.delete('healthProfileId');
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/scans/$id');
      if (dir.existsSync()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}

/// Profiles unlocked with their PIN since the app opened.
class UnlockedNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};
  void unlock(String id) => state = {...state, id};
  void lockAll() => state = {};
}

final unlockedProvider = NotifierProvider<UnlockedNotifier, Set<String>>(UnlockedNotifier.new);

/// True when the active profile has a PIN that hasn't been entered yet.
final lockedProvider = Provider<bool>((ref) {
  final p = ref.watch(activeProfileProvider);
  return p?.pin != null && !ref.watch(unlockedProvider).contains(p!.id);
});

final profilesProvider = NotifierProvider<ProfilesNotifier, List<Profile>>(ProfilesNotifier.new);

class ActiveProfileId extends Notifier<String?> {
  static const _key = 'activeProfile';

  @override
  String? build() => ref.read(storageProvider).read<String>(_key);

  Future<void> set(String id) async {
    state = id;
    await ref.read(storageProvider).write(_key, id);
  }
}

final activeProfileIdProvider = NotifierProvider<ActiveProfileId, String?>(ActiveProfileId.new);

final activeProfileProvider = Provider<Profile?>((ref) {
  final id = ref.watch(activeProfileIdProvider);
  final all = ref.watch(profilesProvider);
  if (all.isEmpty) return null;
  return all.firstWhere((p) => p.id == id, orElse: () => all.first);
});

final planProvider = Provider<WeeklyPlan?>((ref) {
  final p = ref.watch(activeProfileProvider);
  if (p == null) return null;
  final now = DateTime.now();
  final illness = ref.watch(illnessProvider)?.stageAt(now) ?? IllnessStage.none;
  final pacing = ref.watch(pacingProvider);
  final crashed = pacing.on && recentCrash(pacing.crashes, now);
  final rebuilding = illness == IllnessStage.rebuilding;
  final resting = illness == IllnessStage.ill || illness == IllnessStage.waitAfterFever || crashed;
  final easier = recentPainNeedsEasier(ref.watch(painProvider)) || rebuilding;
  final coach = ref.watch(coachPlanProvider);
  var readiness = ref.watch(readinessProvider);
  final bpHigh = bloodPressureTooHigh(ref.watch(measurementsProvider), now);
  final fasting = ref.watch(fastingProvider).activeAt(now) && p.age >= fastingMinAge;
  if (resting || bpHigh) {
    readiness = Readiness.recovery;
  } else if ((pacing.on || fasting) && readiness == Readiness.ready) {
    readiness = Readiness.easier;
  }
  ref.watch(myExercisesProvider);
  final gym = ref.watch(gymPrefsProvider);
  final comeback = rebuilding ? null : comebackAt(ref.watch(workoutLogProvider), now);
  final easyWeek =
      comeback == null && isEasyWeek(ref.watch(workoutLogProvider), now, gym.easyWeekEvery ?? defaultEasyWeekEvery(p));
  var progress = progressFor(ref.watch(workoutLogProvider));
  if ((easyWeek || comeback != null) && progress == Progress.harder) progress = Progress.same;
  if ((pacing.on || rebuilding || fasting) && progress == Progress.harder) progress = Progress.same;
  final built = PlanBuilder().build(
    p,
    easier: easier,
    swaps: ref.watch(swapsProvider),
    dayMode: ref.watch(dayModeProvider),
    progress: progress,
    readiness: readiness,
    program: ref.watch(activeProgramProvider)?.$1,
    programWeek: ref.watch(activeProgramProvider)?.$2 ?? 1,
    rotate: rotateExercises(ref.watch(workoutLogProvider), now),
  );
  final extra = [
    if (bpHigh) bloodPressurePauseNote,
    if (fasting) fastingPlanNote,
    if (ref.watch(illnessProvider) case final r? when illness != IllnessStage.none) illnessMessage(r, now),
    if (pacing.on)
      crashed
          ? 'Pacing: you crashed recently, so today is rest or the gentlest moves only.'
          : 'Pacing is on: keep sessions under $pacingMaxMinutes minutes and stop before you feel tired.',
  ];
  final base0 = extra.isEmpty
      ? built
      : WeeklyPlan(
          days: built.days,
          notes: [...extra, ...built.notes],
          gentleOnly: built.gentleOnly,
          maxLevel: built.maxLevel,
        );
  final base = resting
      ? base0
      : comeback != null
      ? applyComeback(base0, comeback)
      : easyWeek
      ? applyEasyWeek(base0)
      : base0;
  final moves = ref.watch(weekMovesProvider);
  if (coach == null || coach.isEmpty) return applyWeekMoves(base, moves);
  return applyWeekMoves(
    applyCoachPlan(base, coach, p, pauseForPain: easier || resting || ref.watch(dayModeProvider) == DayMode.flareUp),
    moves,
  );
});

/// Days moved for this week only ("Move a workout"). Cleared by itself when a new week starts.
class WeekMovesNotifier extends Notifier<Map<int, int>> {
  String get _key => 'weekMoves:${ref.watch(activeProfileProvider)?.id}';

  @override
  Map<int, int> build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null || raw['week'] != mondayOf(DateTime.now()).toIso8601String()) return const {};
    return {
      for (final e in ((raw['moves'] as Map?) ?? const {}).entries)
        ?int.tryParse('${e.key}'): ?int.tryParse('${e.value}'),
    };
  }

  Future<void> move(int from, int to) => _save({...state, from: to});

  Future<void> undo() => _save(const {});

  Future<void> _save(Map<int, int> next) async {
    state = next;
    await ref
        .read(storageProvider)
        .write(
          _key,
          next.isEmpty
              ? null
              : {
                  'week': mondayOf(DateTime.now()).toIso8601String(),
                  'moves': {for (final e in next.entries) '${e.key}': e.value},
                },
        );
  }
}

final weekMovesProvider = NotifierProvider<WeekMovesNotifier, Map<int, int>>(WeekMovesNotifier.new);

/// Named equipment setups ("Home", "Gym", "Hotel"), per profile. Picking one sets the profile's equipment.
class EquipmentSetupsNotifier extends Notifier<List<EquipmentSetup>> {
  String get _key => 'equipmentSetups:${ref.watch(activeProfileProvider)?.id}';

  @override
  List<EquipmentSetup> build() => [
    for (final j in ref.read(storageProvider).read<List<dynamic>>(_key) ?? const [])
      if (j is Map) ?EquipmentSetup.fromJson(j),
  ];

  Future<void> save(EquipmentSetup s) async {
    final rest = state.where((x) => x.name.toLowerCase() != s.name.toLowerCase()).toList();
    state = [...rest, s].take(maxEquipmentSetups).toList();
    await ref.read(storageProvider).write(_key, [for (final x in state) x.toJson()]);
  }

  Future<void> remove(String name) async {
    state = state.where((x) => x.name != name).toList();
    await ref.read(storageProvider).write(_key, [for (final x in state) x.toJson()]);
  }
}

final equipmentSetupsProvider = NotifierProvider<EquipmentSetupsNotifier, List<EquipmentSetup>>(
  EquipmentSetupsNotifier.new,
);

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

class FoodNotifier extends ProfileListNotifier<FoodEntry> {
  @override
  String get prefix => 'food';
  @override
  FoodEntry fromJson(Map<dynamic, dynamic> j) => FoodEntry.fromJson(j);
  @override
  Map<String, dynamic> toJson(FoodEntry item) => item.toJson();
  @override
  String idOf(FoodEntry item) => item.id;
}

final foodProvider = NotifierProvider<FoodNotifier, List<FoodEntry>>(FoodNotifier.new);

/// The day shown on the Food tab (midnight). Food added there is logged on that day.
class FoodDayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => dayOf(DateTime.now());

  void show(DateTime day) {
    final d = dayOf(day), today = dayOf(DateTime.now());
    state = d.isAfter(today) ? today : d;
  }
}

final foodDayProvider = NotifierProvider<FoodDayNotifier, DateTime>(FoodDayNotifier.new);

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// When to date food added while [day] is shown: now for today, otherwise that day at the meal's usual time.
DateTime foodTimeFor(DateTime day, String meal) {
  final now = DateTime.now();
  if (sameDay(day, now)) return now;
  final hour = switch (meal) {
    'Breakfast' => 8,
    'Lunch' => 13,
    'Dinner' => 19,
    _ => 16,
  };
  return DateTime(day.year, day.month, day.day, hour);
}

class WeightLogNotifier extends ProfileListNotifier<WeightEntry> {
  @override
  String get prefix => 'weights';
  @override
  WeightEntry fromJson(Map<dynamic, dynamic> j) => WeightEntry.fromJson(j);
  @override
  Map<String, dynamic> toJson(WeightEntry item) => item.toJson();
  @override
  String idOf(WeightEntry item) => item.id;
}

final weightLogProvider = NotifierProvider<WeightLogNotifier, List<WeightEntry>>(WeightLogNotifier.new);

class WorkoutLogNotifier extends ProfileListNotifier<WorkoutLog> {
  @override
  String get prefix => 'workouts';
  @override
  WorkoutLog fromJson(Map<dynamic, dynamic> j) => WorkoutLog.fromJson(j);
  @override
  Map<String, dynamic> toJson(WorkoutLog item) => item.toJson();
  @override
  String idOf(WorkoutLog item) => item.id;
}

final workoutLogProvider = NotifierProvider<WorkoutLogNotifier, List<WorkoutLog>>(WorkoutLogNotifier.new);

/// App-wide display settings.
class Settings {
  const Settings({
    this.darkMode,
    this.largeText = false,
    this.voiceCues = true,
    this.noCamera = false,
    this.remindersOn = false,
    this.reminderMinutes,
    this.healthProfileId,
    this.readAloud = false,
    this.fullMacros = false,
    this.textScale = 1.0,
    this.highContrast = false,
    this.onlineFoodSearch = false,
    this.usdaKey = '',
    this.onlinePhoto = false,
    this.geminiKey = '',
    this.geminiPaidKey = false,
    this.useLb = false,
  });

  /// Show weights in pounds instead of kilograms (stored in kg either way).
  final bool useLb;
  final bool noCamera;

  /// Food: search USDA FoodData Central online (only the search words are sent).
  final bool onlineFoodSearch;

  /// The person's own free FoodData Central key; empty = the shared DEMO_KEY (a few searches an hour).
  final String usdaKey;

  /// Food photo: also ask Google Gemini online (the photo leaves the phone). Adults only.
  final bool onlinePhoto;

  /// The person's own free Gemini API key, kept in the encrypted app storage on this phone.
  final String geminiKey;

  /// The person says their Gemini key has billing turned on (needed in the EEA, Switzerland and UK).
  final bool geminiPaidKey;
  final bool? darkMode; // null = follow the phone
  final bool largeText;
  final bool voiceCues;
  final bool remindersOn;

  /// Profile that connected Health Connect (Pixel Watch via Google Health).
  /// Only that person sees watch data, since it belongs to the phone's owner.
  final String? healthProfileId;

  /// Read each exercise aloud during a workout (always on in simple mode).
  final bool readAloud;

  /// Food: show carbs, fat, fibre and sugar too (simple view shows calories, protein and water).
  final bool fullMacros;

  /// Text size multiplier, 1.0 to 2.0.
  final double textScale;

  /// Stronger colours and edges for low vision.
  final bool highContrast;

  /// Minutes after midnight for the daily reminder; null = the person's usual time.
  final int? reminderMinutes;

  Settings copyWith({
    bool? Function()? darkMode,
    bool? largeText,
    bool? voiceCues,
    bool? noCamera,
    bool? remindersOn,
    int? Function()? reminderMinutes,
    String? Function()? healthProfileId,
    bool? readAloud,
    bool? fullMacros,
    double? textScale,
    bool? highContrast,
    bool? onlineFoodSearch,
    String? usdaKey,
    bool? onlinePhoto,
    String? geminiKey,
    bool? geminiPaidKey,
    bool? useLb,
  }) => Settings(
    darkMode: darkMode != null ? darkMode() : this.darkMode,
    largeText: largeText ?? this.largeText,
    voiceCues: voiceCues ?? this.voiceCues,
    noCamera: noCamera ?? this.noCamera,
    remindersOn: remindersOn ?? this.remindersOn,
    reminderMinutes: reminderMinutes != null ? reminderMinutes() : this.reminderMinutes,
    healthProfileId: healthProfileId != null ? healthProfileId() : this.healthProfileId,
    readAloud: readAloud ?? this.readAloud,
    fullMacros: fullMacros ?? this.fullMacros,
    textScale: textScale ?? this.textScale,
    highContrast: highContrast ?? this.highContrast,
    onlineFoodSearch: onlineFoodSearch ?? this.onlineFoodSearch,
    usdaKey: usdaKey ?? this.usdaKey,
    onlinePhoto: onlinePhoto ?? this.onlinePhoto,
    geminiKey: geminiKey ?? this.geminiKey,
    geminiPaidKey: geminiPaidKey ?? this.geminiPaidKey,
    useLb: useLb ?? this.useLb,
  );
}

class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final s = ref.read(storageProvider);
    return Settings(
      darkMode: s.read<bool>('darkMode'),
      largeText: s.read<bool>('largeText') ?? false,
      voiceCues: s.read<bool>('voiceCues') ?? true,
      noCamera: s.read<bool>('noCamera') ?? false,
      remindersOn: s.read<bool>('remindersOn') ?? false,
      reminderMinutes: s.read<int>('reminderMinutes'),
      healthProfileId: s.read<String>('healthProfileId'),
      readAloud: s.read<bool>('readAloud') ?? false,
      fullMacros: s.read<bool>('fullMacros') ?? false,
      textScale: s.read<double>('textScale') ?? ((s.read<bool>('largeText') ?? false) ? 1.3 : 1.0),
      highContrast: s.read<bool>('highContrast') ?? false,
      onlineFoodSearch: s.read<bool>('onlineFoodSearch') ?? false,
      usdaKey: s.read<String>('usdaKey') ?? '',
      onlinePhoto: s.read<bool>('onlinePhoto') ?? false,
      geminiKey: s.read<String>('geminiKey') ?? '',
      geminiPaidKey: s.read<bool>('geminiPaidKey') ?? false,
      useLb: s.read<bool>('useLb') ?? false,
    );
  }

  Future<void> update(Settings next) async {
    state = next;
    final s = ref.read(storageProvider);
    await s.write('darkMode', next.darkMode);
    await s.write('largeText', next.largeText);
    await s.write('voiceCues', next.voiceCues);
    await s.write('noCamera', next.noCamera);
    await s.write('remindersOn', next.remindersOn);
    await s.write('reminderMinutes', next.reminderMinutes);
    await s.write('healthProfileId', next.healthProfileId);
    await s.write('readAloud', next.readAloud);
    await s.write('fullMacros', next.fullMacros);
    await s.write('textScale', next.textScale);
    await s.write('highContrast', next.highContrast);
    await s.write('onlineFoodSearch', next.onlineFoodSearch);
    await s.write('usdaKey', next.usdaKey);
    await s.write('onlinePhoto', next.onlinePhoto);
    await s.write('geminiKey', next.geminiKey);
    await s.write('geminiPaidKey', next.geminiPaidKey);
    await s.write('useLb', next.useLb);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

/// The phone's region (two-letter country code from the system locale), e.g. 'US', 'GB', 'IN'.
/// Used only on this phone, to apply rules that differ by country. Overridden in tests.
final regionCodeProvider = Provider<String?>((ref) => WidgetsBinding.instance.platformDispatcher.locale.countryCode);

class BodyScanNotifier extends ProfileListNotifier<BodyScanResult> {
  @override
  String get prefix => 'scans';
  @override
  BodyScanResult fromJson(Map<dynamic, dynamic> j) => BodyScanResult.fromJson(j);
  @override
  Map<String, dynamic> toJson(BodyScanResult item) => item.toJson();
  @override
  String idOf(BodyScanResult item) => item.date.toIso8601String();
}

final bodyScanProvider = NotifierProvider<BodyScanNotifier, List<BodyScanResult>>(BodyScanNotifier.new);

class PainNotifier extends ProfileListNotifier<PainCheck> {
  @override
  String get prefix => 'pain';
  @override
  PainCheck fromJson(Map<dynamic, dynamic> j) => PainCheck.fromJson(j);
  @override
  Map<String, dynamic> toJson(PainCheck item) => item.toJson();
  @override
  String idOf(PainCheck item) => item.date.toIso8601String();
}

final painProvider = NotifierProvider<PainNotifier, List<PainCheck>>(PainNotifier.new);

class SymptomNotifier extends ProfileListNotifier<SymptomNote> {
  @override
  String get prefix => 'symptoms';
  @override
  SymptomNote fromJson(Map<dynamic, dynamic> j) => SymptomNote.fromJson(j);
  @override
  Map<String, dynamic> toJson(SymptomNote item) => item.toJson();
  @override
  String idOf(SymptomNote item) => item.id;
}

/// Period, menopause and other symptom notes (kept on this phone, encrypted, never in coach reports).
final symptomProvider = NotifierProvider<SymptomNotifier, List<SymptomNote>>(SymptomNotifier.new);

class OtherActivityNotifier extends ProfileListNotifier<OtherActivity> {
  @override
  String get prefix => 'other';
  @override
  OtherActivity fromJson(Map<dynamic, dynamic> j) => OtherActivity.fromJson(j);
  @override
  Map<String, dynamic> toJson(OtherActivity item) => item.toJson();
  @override
  String idOf(OtherActivity item) => item.id;
}

final otherActivityProvider = NotifierProvider<OtherActivityNotifier, List<OtherActivity>>(OtherActivityNotifier.new);

class WinsNotifier extends ProfileListNotifier<RealWin> {
  @override
  String get prefix => 'wins';
  @override
  RealWin fromJson(Map<dynamic, dynamic> j) => RealWin.fromJson(j);
  @override
  Map<String, dynamic> toJson(RealWin item) => item.toJson();
  @override
  String idOf(RealWin item) => item.id;
}

final winsProvider = NotifierProvider<WinsNotifier, List<RealWin>>(WinsNotifier.new);

class MeasurementsNotifier extends ProfileListNotifier<Measurement> {
  @override
  String get prefix => 'measures';
  @override
  Measurement fromJson(Map<dynamic, dynamic> j) => Measurement.fromJson(j);
  @override
  Map<String, dynamic> toJson(Measurement item) => item.toJson();
  @override
  String idOf(Measurement item) => item.id;
}

final measurementsProvider = NotifierProvider<MeasurementsNotifier, List<Measurement>>(MeasurementsNotifier.new);

/// Recent mood check-ins (most recent last), per profile.
class MoodNotifier extends Notifier<List<Mood>> {
  String? get _pid => ref.watch(activeProfileProvider)?.id;
  String get _key => 'mood:$_pid';

  /// Stored as "mood|date"; older entries have no date.
  List<String> get _raw => (ref.read(storageProvider).read<List<dynamic>>(_key) ?? const []).cast<String>();

  @override
  List<Mood> build() {
    if (_pid == null) return const [];
    return _raw.map((e) => Mood.values.byName(e.split('|').first)).toList();
  }

  /// Dated mood check-ins, for reports.
  List<(DateTime, Mood)> get dated => [
    for (final e in _raw)
      if (e.split('|') case [final m, final d] when DateTime.tryParse(d) != null)
        (DateTime.parse(d), Mood.values.byName(m)),
  ];

  Future<void> add(Mood m) async {
    var next = [..._raw, '${m.name}|${DateTime.now().toIso8601String()}'];
    if (next.length > 120) next = next.sublist(next.length - 120);
    await ref.read(storageProvider).write(_key, next);
    state = next.map((e) => Mood.values.byName(e.split('|').first)).toList();
  }
}

final moodProvider = NotifierProvider<MoodNotifier, List<Mood>>(MoodNotifier.new);

/// Exercise swaps chosen by the person: original id -> replacement id.
class SwapsNotifier extends Notifier<Map<String, String>> {
  String? get _pid => ref.watch(activeProfileProvider)?.id;
  String get _key => 'swaps:$_pid';

  @override
  Map<String, String> build() {
    if (_pid == null) return const {};
    return Map<String, String>.from(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key) ?? const {});
  }

  Future<void> swap(String from, String to) async {
    // If "from" is itself a replacement, map the original instead.
    final original = state.entries.where((e) => e.value == from).map((e) => e.key).firstOrNull ?? from;
    state = {...state, original: to};
    await ref.read(storageProvider).write(_key, state);
  }

  Future<void> reset() async {
    state = const {};
    await ref.read(storageProvider).write(_key, state);
  }
}

final swapsProvider = NotifierProvider<SwapsNotifier, Map<String, String>>(SwapsNotifier.new);

/// Workouts plus activities logged outside the app, for streaks and weekly counts.
/// Latest Health Connect reading. Kept in memory only and refreshed when the
/// app opens; health data is never copied into the app's own storage.
/// Health Connect is never read or written for anyone under 18 (Google Play's health-permission rules
/// and children's privacy codes). Enforced here, not only by hiding the switch.
const healthConnectMinAge = 18;

/// Whether this phone's Health Connect may be used for [p] right now.
bool healthConnectAllowed(Profile? p, String? healthProfileId) =>
    p != null && healthProfileId == p.id && p.age >= healthConnectMinAge;

class HealthNotifier extends Notifier<HealthSnapshot> {
  @override
  HealthSnapshot build() {
    ref.watch(activeProfileIdProvider); // switching person clears watch data
    return const HealthSnapshot();
  }

  Future<void> refresh() async {
    final id = ref.read(settingsProvider).healthProfileId;
    if (!healthConnectAllowed(ref.read(activeProfileProvider), id)) {
      state = const HealthSnapshot();
      return;
    }
    final snapshot = await HealthService.instance.read();
    // The person may have switched profile while the read was running.
    if (ref.read(activeProfileProvider)?.id != id || ref.read(settingsProvider).healthProfileId != id) return;
    state = snapshot;
  }

  void clear() => state = const HealthSnapshot();
}

final healthProvider = NotifierProvider<HealthNotifier, HealthSnapshot>(HealthNotifier.new);

final allActivityProvider = Provider<List<WorkoutLog>>(
  (ref) => [
    ...ref.watch(workoutLogProvider),
    ...ref.watch(healthProvider).workouts,
    for (final o in ref.watch(otherActivityProvider))
      WorkoutLog(id: o.id, date: o.date, exerciseIds: const [], minutes: o.minutes),
  ],
);

/// Glasses of water today for the active person. Only today's count is kept.
class WaterNotifier extends Notifier<int> {
  String get _key {
    final n = DateTime.now();
    return 'water:${ref.watch(activeProfileProvider)?.id}:${n.year}-${n.month}-${n.day}';
  }

  @override
  int build() => ref.read(storageProvider).read<int>(_key) ?? 0;

  Future<void> set(int glasses) async {
    state = glasses;
    await ref.read(storageProvider).write(_key, glasses);
  }
}

final waterProvider = NotifierProvider<WaterNotifier, int>(WaterNotifier.new);

/// One-tap "Flare-up" or "Travel" day that lasts 24 hours, then switches off.
class DayModeNotifier extends Notifier<DayMode> {
  String get _key => 'dayMode:${ref.watch(activeProfileProvider)?.id}';

  @override
  DayMode build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null) return DayMode.normal;
    final until = DateTime.tryParse(raw['until'] as String? ?? '');
    if (until == null || DateTime.now().isAfter(until)) return DayMode.normal;
    return DayMode.values.byName(raw['mode'] as String);
  }

  /// The end of the current mode, or null when normal.
  DateTime? get until {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    return raw == null ? null : DateTime.tryParse(raw['until'] as String? ?? '');
  }

  /// Turns a mode on for [length] (a day by default; a travel week is 7 days).
  Future<void> set(DayMode mode, {Duration length = const Duration(hours: 24)}) async {
    state = mode;
    await ref
        .read(storageProvider)
        .write(
          _key,
          mode == DayMode.normal ? null : {'mode': mode.name, 'until': DateTime.now().add(length).toIso8601String()},
        );
  }
}

final dayModeProvider = NotifierProvider<DayModeNotifier, DayMode>(DayModeNotifier.new);

/// Fasting mode (for example Ramadan), per profile.
class FastingNotifier extends Notifier<FastingMode> {
  String get _key => 'fasting:${ref.watch(activeProfileProvider)?.id}';

  @override
  FastingMode build() => FastingMode.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));

  Future<void> set(FastingMode m) async {
    state = m;
    await ref.read(storageProvider).write(_key, m.toJson());
  }
}

final fastingProvider = NotifierProvider<FastingNotifier, FastingMode>(FastingNotifier.new);

/// Lessons read, per profile.
class LessonsReadNotifier extends Notifier<Set<String>> {
  String get _key => 'lessonsRead:${ref.watch(activeProfileProvider)?.id}';

  @override
  Set<String> build() => {...?ref.read(storageProvider).read<List<dynamic>>(_key)?.cast<String>()};

  Future<void> markRead(String id) async {
    if (state.contains(id)) return;
    state = {...state, id};
    await ref.read(storageProvider).write(_key, state.toList());
  }
}

final lessonsReadProvider = NotifierProvider<LessonsReadNotifier, Set<String>>(LessonsReadNotifier.new);

/// The family team challenge on this phone (shared by every profile here).
class FamilyChallengeNotifier extends Notifier<FamilyChallenge?> {
  static const _key = 'familyChallenge';

  @override
  FamilyChallenge? build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    return raw == null ? null : FamilyChallenge.fromJson(raw);
  }

  Future<void> set(FamilyChallenge? c) async {
    state = c;
    final s = ref.read(storageProvider);
    c == null ? await s.delete(_key) : await s.write(_key, c.toJson());
  }
}

final familyChallengeProvider = NotifierProvider<FamilyChallengeNotifier, FamilyChallenge?>(
  FamilyChallengeNotifier.new,
);

/// Active minutes from every profile on this phone during the challenge.
/// Re-reads when the active person's logs change.
final phoneTeamMinutesProvider = Provider<int>((ref) {
  final c = ref.watch(familyChallengeProvider);
  if (c == null) return 0;
  ref.watch(workoutLogProvider);
  ref.watch(otherActivityProvider);
  final s = ref.read(storageProvider);
  final sessions = <(DateTime, int)>[];
  for (final p in ref.watch(profilesProvider)) {
    for (final j in s.read<List<dynamic>>('workouts:${p.id}') ?? const []) {
      final w = WorkoutLog.fromJson(j as Map);
      sessions.add((w.date, w.minutes));
    }
    for (final j in s.read<List<dynamic>>('other:${p.id}') ?? const []) {
      final o = OtherActivity.fromJson(j as Map);
      sessions.add((o.date, o.minutes));
    }
  }
  return minutesIn(c, sessions);
});

/// Diet choice for meal plans, per profile. Null until the person picks one.
class DietNotifier extends Notifier<Diet?> {
  String get _key => 'diet:${ref.watch(activeProfileProvider)?.id}';

  @override
  Diet? build() {
    final raw = ref.read(storageProvider).read<String>(_key);
    return raw == null ? null : Diet.values.byName(raw);
  }

  Future<void> set(Diet d) async {
    state = d;
    await ref.read(storageProvider).write(_key, d.name);
  }
}

final dietProvider = NotifierProvider<DietNotifier, Diet?>(DietNotifier.new);

/// Favourite cuisines for meal plans, per profile. Empty set means "all".
class CuisinesNotifier extends Notifier<Set<Cuisine>> {
  String get _key => 'cuisines:${ref.watch(activeProfileProvider)?.id}';

  @override
  Set<Cuisine> build() {
    final raw = ref.read(storageProvider).read<String>(_key);
    if (raw == null || raw.isEmpty) return {};
    return {
      for (final n in raw.split(','))
        if (Cuisine.values.any((c) => c.name == n)) Cuisine.values.byName(n),
    };
  }

  Future<void> toggle(Cuisine c) async {
    final next = state.isEmpty ? {...Cuisine.values} : {...state};
    if (!next.remove(c)) next.add(c);
    if (next.isEmpty) return; // keep at least one
    if (next.length == Cuisine.values.length) next.clear();
    state = next;
    await ref.read(storageProvider).write(_key, next.map((c) => c.name).join(','));
  }
}

final cuisinesProvider = NotifierProvider<CuisinesNotifier, Set<Cuisine>>(CuisinesNotifier.new);

/// A saved list of exercises the person likes to do together.
class Favourite {
  const Favourite(this.name, this.ids);
  final String name;
  final List<String> ids;
}

String _favKey(WidgetRef ref) => 'favourites:${ref.read(activeProfileProvider)?.id}';

List<Favourite> readFavourites(WidgetRef ref) => [
  for (final f in (ref.read(storageProvider).read<List<dynamic>>(_favKey(ref)) ?? const []).whereType<Map>())
    Favourite('${f['name']}', [for (final i in (f['ids'] as List?) ?? const []) '$i']),
];

Future<void> saveFavourite(WidgetRef ref, Favourite f) => ref.read(storageProvider).write(_favKey(ref), [
  for (final x in [...readFavourites(ref), f]) {'name': x.name, 'ids': x.ids},
]);

Future<void> removeFavourite(WidgetRef ref, int index) {
  final all = readFavourites(ref)..removeAt(index);
  return ref.read(storageProvider).write(_favKey(ref), [
    for (final x in all) {'name': x.name, 'ids': x.ids},
  ]);
}

/// The person's own note on an exercise ("seat height 4").
String exerciseNote(WidgetRef ref, String id) =>
    '${(ref.read(storageProvider).read<Map<dynamic, dynamic>>('exNotes:${ref.read(activeProfileProvider)?.id}') ?? const {})[id] ?? ''}';

Future<void> setExerciseNote(WidgetRef ref, String id, String note) {
  final key = 'exNotes:${ref.read(activeProfileProvider)?.id}';
  final all = Map<String, String>.from(
    (ref.read(storageProvider).read<Map<dynamic, dynamic>>(key) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
  );
  note.isEmpty ? all.remove(id) : all[id] = note;
  return ref.read(storageProvider).write(key, all);
}

/// Gym settings for the active person: gym tools in workouts, easy-week rhythm and rest time per exercise.
typedef GymPrefs = ({bool? tools, int? easyWeekEvery, Map<String, int> rest, String grouping});

class GymPrefsNotifier extends Notifier<GymPrefs> {
  String get _key => 'gym:${ref.watch(activeProfileProvider)?.id}';

  @override
  GymPrefs build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    return (
      tools: raw?['tools'] as bool?,
      easyWeekEvery: (raw?['easyWeekEvery'] as num?)?.toInt(),
      rest: {for (final e in ((raw?['rest'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
      grouping: raw?['grouping'] as String? ?? Grouping.oneAtATime.name,
    );
  }

  Future<void> _save(GymPrefs s) async {
    state = s;
    await ref.read(storageProvider).write(_key, {
      'tools': ?s.tools,
      'easyWeekEvery': ?s.easyWeekEvery,
      'rest': s.rest,
      'grouping': s.grouping,
    });
  }

  Future<void> setTools(bool on) =>
      _save((tools: on, easyWeekEvery: state.easyWeekEvery, rest: state.rest, grouping: state.grouping));
  Future<void> setEasyWeekEvery(int every) =>
      _save((tools: state.tools, easyWeekEvery: every, rest: state.rest, grouping: state.grouping));
  Future<void> setRest(String exerciseId, int seconds) => _save((
    tools: state.tools,
    easyWeekEvery: state.easyWeekEvery,
    rest: {...state.rest, exerciseId: clampRest(seconds)},
    grouping: state.grouping,
  ));
  Future<void> setGrouping(Grouping g) =>
      _save((tools: state.tools, easyWeekEvery: state.easyWeekEvery, rest: state.rest, grouping: g.name));
}

final gymPrefsProvider = NotifierProvider<GymPrefsNotifier, GymPrefs>(GymPrefsNotifier.new);

/// Gym tools (reps in reserve, warm-up and drop sets, supersets) are on by default for 13+ people who have
/// dumbbells or a kettlebell, or whose goal is strength. Never for children.
bool gymToolsOn(Profile? p, GymPrefs prefs) {
  if (p == null || !gymToolsAllowed(p)) return false;
  return prefs.tools ??
      (p.goal == Goal.buildStrength ||
          p.equipment.contains(Equipment.dumbbells) ||
          p.equipment.contains(Equipment.kettlebell));
}

/// Exercises the people on this phone made themselves. Shared by everyone on the phone.
class MyExercisesNotifier extends Notifier<List<MyExercise>> {
  static const _key = 'myExercises';

  @override
  List<MyExercise> build() {
    final list = [
      for (final j in ref.read(storageProvider).read<List<dynamic>>(_key) ?? const []) ?MyExercise.fromJson(j),
    ];
    registerMyExercises(list);
    return list;
  }

  Future<void> _save(List<MyExercise> next) async {
    registerMyExercises(next);
    state = next;
    await ref.read(storageProvider).write(_key, [for (final m in next) m.toJson()]);
  }

  Future<void> upsert(MyExercise m) => _save([
    for (final x in state)
      if (x.id != m.id) x,
    m,
  ]);

  Future<void> remove(String id) => _save([
    for (final x in state)
      if (x.id != id) x,
  ]);
}

final myExercisesProvider = NotifierProvider<MyExercisesNotifier, List<MyExercise>>(MyExercisesNotifier.new);

/// The first weeks back after a break, or null (lib/domain/comeback.dart).
final comebackProvider = Provider<Comeback?>((ref) {
  if (ref.watch(activeProfileProvider) == null) return null;
  final now = DateTime.now();
  if (ref.watch(illnessProvider)?.stageAt(now) == IllnessStage.rebuilding) return null;
  return comebackAt(ref.watch(workoutLogProvider), now);
});

/// True this week when the active person is in a planned easy week (never during a comeback).
final easyWeekProvider = Provider<bool>((ref) {
  final p = ref.watch(activeProfileProvider);
  if (p == null) return false;
  if (ref.watch(comebackProvider) != null) return false;
  final every = ref.watch(gymPrefsProvider).easyWeekEvery ?? defaultEasyWeekEvery(p);
  return isEasyWeek(ref.watch(workoutLogProvider), DateTime.now(), every);
});

/// The walking, running or cycling plan the active person follows, and which sessions are done.
class CardioProgressNotifier extends Notifier<CardioProgress?> {
  String get _key => 'cardio:${ref.watch(activeProfileProvider)?.id}';

  @override
  CardioProgress? build() => CardioProgress.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));

  Future<void> set(CardioProgress? p) async {
    state = p;
    if (p == null) {
      await ref.read(storageProvider).delete(_key);
    } else {
      await ref.read(storageProvider).write(_key, p.toJson());
    }
  }
}

final cardioProgressProvider = NotifierProvider<CardioProgressNotifier, CardioProgress?>(CardioProgressNotifier.new);

/// GPS distance for walks, runs and rides: off until the person turns it on (13+ only).
class GpsOnNotifier extends Notifier<bool> {
  String get _key => 'gps:${ref.watch(activeProfileProvider)?.id}';

  @override
  bool build() => ref.read(storageProvider).read<bool>(_key) ?? false;

  Future<void> set(bool on) async {
    state = on;
    await ref.read(storageProvider).write(_key, on);
  }
}

final gpsOnProvider = NotifierProvider<GpsOnNotifier, bool>(GpsOnNotifier.new);

/// Allergens the active person avoids. Used to flag foods and leave meals out of the meal plan.
class AllergiesNotifier extends Notifier<Set<Allergen>> {
  String get _key => 'allergies:${ref.watch(activeProfileProvider)?.id}';

  @override
  Set<Allergen> build() => {
    for (final n in ref.read(storageProvider).read<List<dynamic>>(_key) ?? const [])
      ?Allergen.values.where((a) => a.name == n).firstOrNull,
  };

  Future<void> toggle(Allergen a) async {
    final next = {...state};
    if (!next.remove(a)) next.add(a);
    state = next;
    await ref.read(storageProvider).write(_key, [for (final x in next) x.name]);
  }
}

final allergiesProvider = NotifierProvider<AllergiesNotifier, Set<Allergen>>(AllergiesNotifier.new);

/// Let the calorie target learn from the weight trend (adults, off until turned on).
class AdaptiveCaloriesNotifier extends Notifier<bool> {
  String get _key => 'adaptiveKcal:${ref.watch(activeProfileProvider)?.id}';

  @override
  bool build() => ref.read(storageProvider).read<bool>(_key) ?? false;

  Future<void> set(bool on) async {
    state = on;
    await ref.read(storageProvider).write(_key, on);
  }
}

final adaptiveCaloriesProvider = NotifierProvider<AdaptiveCaloriesNotifier, bool>(AdaptiveCaloriesNotifier.new);

/// The active person's own camera ranges, per form-check rule, oldest first, so range can be seen improving.
class RangesNotifier extends Notifier<Map<String, List<RangeCalibration>>> {
  String get _key => 'ranges:${ref.watch(activeProfileProvider)?.id}';

  @override
  Map<String, List<RangeCalibration>> build() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key) ?? const {};
    return {
      for (final e in raw.entries)
        if (e.value is List) '${e.key}': [for (final j in e.value as List) ?RangeCalibration.fromJson(j)],
    };
  }

  Future<void> add(String ruleId, RangeCalibration c) async {
    final list = [...?state[ruleId], c];
    // Keep the first one (the starting point) and the latest 11.
    final kept = list.length <= 12 ? list : [list.first, ...list.sublist(list.length - 11)];
    state = {...state, ruleId: kept};
    await _save();
  }

  Future<void> clear(String ruleId) async {
    state = {...state}..remove(ruleId);
    await _save();
  }

  Future<void> _save() => ref.read(storageProvider).write(_key, {
    for (final e in state.entries) e.key: [for (final c in e.value) c.toJson()],
  });
}

final rangesProvider = NotifierProvider<RangesNotifier, Map<String, List<RangeCalibration>>>(RangesNotifier.new);

/// How strict the camera is about rep speed, for the active person.
class TempoNotifier extends Notifier<Tempo> {
  String get _key => 'tempo:${ref.watch(activeProfileProvider)?.id}';

  @override
  Tempo build() =>
      Tempo.values.where((t) => t.name == ref.read(storageProvider).read<String>(_key)).firstOrNull ?? Tempo.steady;

  Future<void> set(Tempo t) async {
    state = t;
    await ref.read(storageProvider).write(_key, t.name);
  }
}

final tempoProvider = NotifierProvider<TempoNotifier, Tempo>(TempoNotifier.new);

final watchLinkProvider = Provider<WatchLink>((ref) => WatchLink());

/// Today's session as the Pixel Watch app shows it: what the phone would run, with each exercise's rest.
WatchSession? watchSessionFor(Profile? profile, WeeklyPlan? plan, GymPrefs prefs, DateTime now) {
  if (profile == null || plan == null) return null;
  if (plan.blocked) {
    return WatchSession(day: dayKey(now), title: 'On hold: see your phone', person: profile.id, items: const []);
  }
  final day = plan.forWeekday(now.weekday);
  return WatchSession(
    day: dayKey(now),
    title: day.title,
    person: profile.id,
    items: [
      for (final p in day.all)
        WatchItem(
          id: p.exercise.id,
          name: p.exercise.name,
          sets: p.sets ?? p.exercise.sets,
          reps: (p.seconds ?? p.exercise.seconds) == null ? (p.reps ?? p.exercise.reps) : null,
          seconds: p.seconds ?? p.exercise.seconds,
          restSeconds: clampRest(prefs.rest[p.exercise.id] ?? defaultRestSeconds(p.exercise)),
          tip: p.exercise.steps.isEmpty ? '' : p.exercise.steps.last,
        ),
    ],
  );
}

/// Keeps the watch up to date with today's session and logs sessions finished on the watch. Watched by the app.
final watchSyncProvider = Provider<void>((ref) {
  if (!WatchLink.supported) return;
  final link = ref.watch(watchLinkProvider);
  final s = watchSessionFor(
    ref.watch(activeProfileProvider),
    ref.watch(planProvider),
    ref.watch(gymPrefsProvider),
    DateTime.now(),
  );
  if (s != null) unawaited(link.sendSession(s));
});

/// Logs sessions finished on the watch, once each, to the family member they were for.
final watchInboxProvider = Provider<void>((ref) {
  if (!WatchLink.supported) return;
  final sub = ref.watch(watchLinkProvider).finished().listen((list) => logWatchSessions(ref, list));
  ref.onDispose(sub.cancel);
});

Future<void> logWatchSessions(Ref ref, List<WatchFinished> list) async {
  final storage = ref.read(storageProvider);
  final seen = {...?storage.read<List<dynamic>>('watchSeen')?.map((e) => '$e')};
  final profiles = {for (final p in ref.read(profilesProvider)) p.id};
  var changed = false;
  for (final f in list) {
    if (seen.contains(f.id) || !profiles.contains(f.person) || f.setsDone.isEmpty) continue;
    seen.add(f.id);
    changed = true;
    final log = WorkoutLog(
      id: 'watch-${f.id}',
      date: f.date,
      exerciseIds: f.setsDone.keys.toList(),
      minutes: f.minutes,
      heartAvg: f.heartAvg,
      heartMax: f.heartMax,
    );
    if (ref.read(activeProfileProvider)?.id == f.person) {
      await ref.read(workoutLogProvider.notifier).add(log);
    } else {
      final key = 'workouts:${f.person}';
      final existing = storage.read<List<dynamic>>(key) ?? const [];
      await storage.write(key, [...existing, log.toJson()]);
    }
  }
  if (changed) {
    final keep = seen.toList();
    await storage.write('watchSeen', keep.length > 200 ? keep.sublist(keep.length - 200) : keep);
  }
}

/// Foods found online that the person logged, kept for offline use (lib/domain/saved_lookups.dart).
class SavedLookupsNotifier extends Notifier<List<SavedLookup>> {
  @override
  List<SavedLookup> build() => savedLookupsFrom(ref.read(storageProvider).read<List<dynamic>>(savedLookupsKey));

  Future<void> remember(LibraryFood food, {String? barcode}) async {
    state = rememberLookup(state, food, barcode: barcode);
    await ref.read(storageProvider).write(savedLookupsKey, savedLookupsToJson(state));
  }
}

final savedLookupsProvider = NotifierProvider<SavedLookupsNotifier, List<SavedLookup>>(SavedLookupsNotifier.new);

/// The active person's camera-against-physio comparisons (lib/domain/camera_check.dart).
class CameraChecksNotifier extends Notifier<List<CameraCheck>> {
  String get _key => 'cameraChecks:${ref.watch(activeProfileProvider)?.id}';

  @override
  List<CameraCheck> build() => [
    for (final j in ref.read(storageProvider).read<List<dynamic>>(_key) ?? const []) ?CameraCheck.fromJson(j),
  ];

  Future<void> add(CameraCheck c) async {
    state = [...state, c];
    await ref.read(storageProvider).write(_key, [for (final x in state) x.toJson()]);
  }
}

final cameraChecksProvider = NotifierProvider<CameraChecksNotifier, List<CameraCheck>>(CameraChecksNotifier.new);
