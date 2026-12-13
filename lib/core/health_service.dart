import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../domain/models.dart';

/// What the app reads from Health Connect (where the Pixel Watch syncs
/// through the Google Health / Fitbit app). Read on the phone, never uploaded.
class HealthSnapshot {
  const HealthSnapshot({
    this.stepsToday,
    this.restingHeartRate,
    this.workouts = const [],
    this.fetched,
    this.sleepMinutes,
    this.weightKg,
    this.weightDate,
    this.waterLitresToday,
    this.heartRates = const [],
  });
  final int? stepsToday;
  final int? restingHeartRate;

  /// Sleep recorded for last night (sessions ending since yesterday noon), in minutes.
  final int? sleepMinutes;

  /// Latest body weight from a scale or another app, and when it was taken.
  final double? weightKg;
  final DateTime? weightDate;

  /// Drinks logged in other apps today.
  final double? waterLitresToday;

  /// Heart rate samples from the last 3 days (time, beats per minute), oldest first.
  final List<(DateTime, int)> heartRates;

  /// Workouts recorded by other apps or the watch in the last 14 days.
  final List<WorkoutLog> workouts;
  final DateTime? fetched;
}

enum HealthAvailability { available, needsInstall, unavailable }

/// Thin wrapper around the health plugin. Every call fails quietly so a
/// Health Connect problem never stops the app.
class HealthService {
  HealthService._();
  static final instance = HealthService._();

  static const ownPackage = 'com.alroy.ai_exercise';
  final _health = Health();
  bool _configured = false;

  static const _types = [
    HealthDataType.STEPS,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.WORKOUT,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.WEIGHT,
    HealthDataType.WATER,
    HealthDataType.HEART_RATE,
    HealthDataType.MINDFULNESS,
  ];
  static const _access = [
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ_WRITE,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.WRITE,
  ];

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  Future<HealthAvailability> availability() async {
    if (!_supported) return HealthAvailability.unavailable;
    try {
      await _configure();
      return switch (await _health.getHealthConnectSdkStatus()) {
        HealthConnectSdkStatus.sdkAvailable => HealthAvailability.available,
        HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired => HealthAvailability.needsInstall,
        _ => HealthAvailability.unavailable,
      };
    } catch (e) {
      debugPrint('Health Connect status failed: $e');
      return HealthAvailability.unavailable;
    }
  }

  Future<void> install() async {
    try {
      await _health.installHealthConnect();
    } catch (_) {}
  }

  /// Shows the Health Connect permission screen. True if at least one
  /// permission was granted.
  Future<bool> connect() async {
    if (!_supported) return false;
    try {
      await _configure();
    } catch (_) {
      return false;
    }
    // Older Health Connect versions may not know every type (mindfulness is newer), so fall back to fewer.
    for (final n in [_types.length, _types.length - 1, 3]) {
      try {
        return await _health.requestAuthorization(_types.sublist(0, n), permissions: _access.sublist(0, n));
      } catch (e) {
        debugPrint('Health Connect permission failed for $n types: $e');
      }
    }
    return false;
  }

  Future<HealthSnapshot> read() async {
    if (!_supported) return const HealthSnapshot();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    int? steps;
    int? resting;
    var workouts = <WorkoutLog>[];
    try {
      await _configure();
      steps = await _health.getTotalStepsInInterval(midnight, now);
    } catch (e) {
      debugPrint('Steps read failed: $e');
    }
    try {
      final hr = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.RESTING_HEART_RATE],
        startTime: now.subtract(const Duration(days: 7)),
        endTime: now,
      );
      hr.sort((a, b) => b.dateTo.compareTo(a.dateTo));
      final v = hr.firstOrNull?.value;
      if (v is NumericHealthValue) resting = v.numericValue.round();
    } catch (e) {
      debugPrint('Heart rate read failed: $e');
    }
    try {
      final points = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.WORKOUT],
        startTime: now.subtract(const Duration(days: 14)),
        endTime: now,
      );
      workouts = [
        for (final p in points)
          if (p.sourceId != ownPackage)
            WorkoutLog(
              id: 'hc:${p.uuid}',
              date: p.dateFrom,
              exerciseIds: const [],
              minutes: p.dateTo.difference(p.dateFrom).inMinutes,
            ),
      ];
    } catch (e) {
      debugPrint('Workout read failed: $e');
    }
    int? sleep;
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.SLEEP_SESSION],
        startTime: midnight.subtract(const Duration(hours: 12)),
        endTime: now,
      );
      if (pts.isNotEmpty) {
        sleep = pts.fold<int>(0, (a, p) => a + p.dateTo.difference(p.dateFrom).inMinutes);
      }
    } catch (e) {
      debugPrint('Sleep read failed: $e');
    }
    double? kg;
    DateTime? kgDate;
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.WEIGHT],
        startTime: now.subtract(const Duration(days: 30)),
        endTime: now,
      );
      pts.sort((a, b) => b.dateTo.compareTo(a.dateTo));
      if (pts.firstOrNull case final p? when p.value is NumericHealthValue) {
        kg = (p.value as NumericHealthValue).numericValue.toDouble();
        kgDate = p.dateTo;
      }
    } catch (e) {
      debugPrint('Weight read failed: $e');
    }
    double? water;
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.WATER],
        startTime: midnight,
        endTime: now,
      );
      if (pts.isNotEmpty) {
        water = pts.fold<double>(
          0,
          (a, p) => a + (p.value is NumericHealthValue ? (p.value as NumericHealthValue).numericValue.toDouble() : 0),
        );
      }
    } catch (e) {
      debugPrint('Water read failed: $e');
    }
    var rates = <(DateTime, int)>[];
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: const [HealthDataType.HEART_RATE],
        startTime: now.subtract(const Duration(days: 3)),
        endTime: now,
      );
      rates = [
        for (final p in pts)
          if (p.value is NumericHealthValue) (p.dateFrom, (p.value as NumericHealthValue).numericValue.round()),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
    } catch (e) {
      debugPrint('Heart rate samples read failed: $e');
    }
    return HealthSnapshot(
      stepsToday: steps,
      restingHeartRate: resting,
      workouts: workouts,
      fetched: now,
      sleepMinutes: sleep,
      weightKg: kg,
      weightDate: kgDate,
      waterLitresToday: water,
      heartRates: rates,
    );
  }

  /// Saves a breathing session to Health Connect as mindfulness.
  Future<void> writeMindfulness(DateTime start, DateTime end) async {
    if (!_supported || !end.isAfter(start)) return;
    try {
      await _configure();
      await _health.writeMindfulnessSession(
        startTime: start,
        endTime: end,
        sessionType: MindfulnessSessionType.BREATHING,
        title: 'AI Exercise breathing',
      );
    } catch (e) {
      debugPrint('Mindfulness write failed: $e');
    }
  }

  /// Saves an app session to Health Connect so it shows in Google Health and
  /// on the watch's activity history.
  Future<void> writeSession(DateTime start, DateTime end, {List<Exercise> exercises = const []}) async {
    if (!_supported || !end.isAfter(start)) return;
    try {
      await _configure();
      await _health.writeWorkoutData(
        activityType: activityTypeFor(exercises),
        start: start,
        end: end,
        title: 'AI Exercise session',
      );
    } catch (e) {
      debugPrint('Workout write failed: $e');
    }
  }
}

/// Health Connect workout type from what the session mostly contained.
/// Physio, stretching and balance sessions are saved as "other" because the
/// plugin has no stretching type on Android.
HealthWorkoutActivityType activityTypeFor(List<Exercise> exercises) {
  if (exercises.isEmpty) return HealthWorkoutActivityType.OTHER;
  final counts = <ExerciseCategory, int>{};
  for (final e in exercises) {
    counts[e.category] = (counts[e.category] ?? 0) + 1;
  }
  final top = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  return switch (top) {
    ExerciseCategory.strength => HealthWorkoutActivityType.STRENGTH_TRAINING,
    ExerciseCategory.cardio => HealthWorkoutActivityType.CALISTHENICS,
    _ => HealthWorkoutActivityType.OTHER,
  };
}

/// Average and highest heart rate between [start] and [end], or null with fewer than 3 samples.
(int, int)? heartRateDuring(List<(DateTime, int)> samples, DateTime start, DateTime end) {
  final inside = [
    for (final (t, bpm) in samples)
      if (!t.isBefore(start) && !t.isAfter(end)) bpm,
  ];
  if (inside.length < 3) return null;
  final avg = (inside.reduce((a, b) => a + b) / inside.length).round();
  return (avg, inside.reduce((a, b) => a > b ? a : b));
}

/// Sleep answer for the readiness check (0 poor, 1 okay, 2 good) from minutes slept and age:
/// at or above the age's minimum (AASM) is good, within an hour of it okay.
int sleepScoreFor(int minutes, int age) {
  final minHours = age <= 12 ? 9 : (age <= 17 ? 8 : 7);
  final h = minutes / 60;
  if (h >= minHours) return 2;
  if (h >= minHours - 1) return 1;
  return 0;
}
