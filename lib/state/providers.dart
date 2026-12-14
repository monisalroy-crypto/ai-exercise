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

part 'providers_daily.dart';
part 'providers_logs.dart';
part 'providers_more.dart';
part 'providers_gym_watch.dart';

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
