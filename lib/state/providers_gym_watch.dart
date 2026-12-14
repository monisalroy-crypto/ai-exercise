part of 'providers.dart';

// Favourites, gym, cardio, allergies, camera ranges, the watch, saved lookups and camera checks.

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
