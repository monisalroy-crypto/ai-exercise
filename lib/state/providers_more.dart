part of 'providers.dart';

// Mood, swaps, Health Connect, water, day modes, fasting, lessons, family and diet.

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
