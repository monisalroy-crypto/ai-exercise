import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../domain/models.dart';

/// What the app reads from Health Connect (where the Pixel Watch syncs
/// through the Google Health / Fitbit app). Read on the phone, never uploaded.
class HealthSnapshot {
  const HealthSnapshot({this.stepsToday, this.restingHeartRate, this.workouts = const [], this.fetched});
  final int? stepsToday;
  final int? restingHeartRate;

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
  ];
  static const _access = [HealthDataAccess.READ, HealthDataAccess.READ, HealthDataAccess.READ_WRITE];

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
      return await _health.requestAuthorization(_types, permissions: _access);
    } catch (e) {
      debugPrint('Health Connect permission failed: $e');
      return false;
    }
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
    return HealthSnapshot(stepsToday: steps, restingHeartRate: resting, workouts: workouts, fetched: now);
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
