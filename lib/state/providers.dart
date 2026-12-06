import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/storage.dart';
import '../domain/models.dart';
import '../domain/nutrition.dart';
import '../domain/plan_builder.dart';
import '../pose/body_scan.dart';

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

  Future<void> _save() =>
      ref.read(storageProvider).write(_key, state.map((p) => p.toJson()).toList());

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

  Future<void> remove(String id) async {
    state = state.where((p) => p.id != id).toList();
    await _save();
  }
}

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
  return p == null ? null : PlanBuilder().build(p);
});

final nutritionTargetsProvider = Provider<NutritionTargets?>((ref) {
  final p = ref.watch(activeProfileProvider);
  return p == null ? null : targetsFor(p);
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

  Future<void> _save() =>
      ref.read(storageProvider).write(_key, state.map(toJson).toList());

  Future<void> add(T item) async {
    state = [...state, item];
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

final workoutLogProvider =
    NotifierProvider<WorkoutLogNotifier, List<WorkoutLog>>(WorkoutLogNotifier.new);

/// App-wide display settings.
class Settings {
  const Settings({this.darkMode, this.largeText = false, this.voiceCues = true});
  final bool? darkMode; // null = follow the phone
  final bool largeText;
  final bool voiceCues;

  Settings copyWith({bool? Function()? darkMode, bool? largeText, bool? voiceCues}) => Settings(
    darkMode: darkMode != null ? darkMode() : this.darkMode,
    largeText: largeText ?? this.largeText,
    voiceCues: voiceCues ?? this.voiceCues,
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
    );
  }

  Future<void> update(Settings next) async {
    state = next;
    final s = ref.read(storageProvider);
    await s.write('darkMode', next.darkMode);
    await s.write('largeText', next.largeText);
    await s.write('voiceCues', next.voiceCues);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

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

final bodyScanProvider =
    NotifierProvider<BodyScanNotifier, List<BodyScanResult>>(BodyScanNotifier.new);
