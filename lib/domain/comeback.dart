/// Coming back after a break from strength training.
///
/// A review of detraining studies (Encarnação et al. 2022, Physiologia 2:1) found no significant strength loss after
/// breaks of 4 weeks or less, and gains fading over months. So short breaks only get a gentler first week (fewer
/// sets, no step-up), because muscles and tendons get sore more easily after time off; longer breaks also start
/// lighter. The exact amounts are this app's judgement, not from a study.
library;

import 'dart:math' as math;

import 'models.dart';

/// Breaks shorter than this are normal life (a busy week, a holiday) and change nothing.
const comebackMinGapDays = 14;

class Comeback {
  const Comeback({required this.gapDays, required this.week, required this.setsFactor, required this.weightFactor});

  /// Days between the last session before the break and the return.
  final int gapDays;

  /// 1 or 2: which week back this is.
  final int week;

  /// Main strength sets are multiplied by this (at least 1 set stays).
  final double setsFactor;

  /// Weights are multiplied by this (1.0 = same as before the break).
  final double weightFactor;

  String get note {
    final weeks = (gapDays / 7).round();
    final lighter = weightFactor < 1 ? ' and weights about ${((1 - weightFactor) * 100).round()}% lighter' : '';
    return 'Welcome back after about $weeks weeks off. Week $week back: fewer sets$lighter, '
        'and no step-ups yet, so your body can get used to it again.';
  }
}

/// The ramp for a break of [gapDays] in its [week]th week back, or null when that week needs no change.
Comeback? _ramp(int gapDays, int week) {
  if (gapDays < comebackMinGapDays) return null;
  if (gapDays < 28) {
    return week == 1 ? Comeback(gapDays: gapDays, week: 1, setsFactor: 2 / 3, weightFactor: 1) : null;
  }
  if (gapDays < 84) {
    return switch (week) {
      1 => Comeback(gapDays: gapDays, week: 1, setsFactor: 0.5, weightFactor: 0.9),
      2 => Comeback(gapDays: gapDays, week: 2, setsFactor: 2 / 3, weightFactor: 1),
      _ => null,
    };
  }
  return switch (week) {
    1 => Comeback(gapDays: gapDays, week: 1, setsFactor: 0.5, weightFactor: 0.8),
    2 => Comeback(gapDays: gapDays, week: 2, setsFactor: 2 / 3, weightFactor: 0.9),
    _ => null,
  };
}

/// Whether [now] falls in the first weeks back after a break. Only app workouts with exercises count, and only
/// for someone who had trained at least 3 times before the break (beginners' plans already start easy).
Comeback? comebackAt(List<WorkoutLog> logs, DateTime now) {
  final dates = [
    for (final l in logs)
      if (l.exerciseIds.isNotEmpty && !l.date.isAfter(now)) DateTime(l.date.year, l.date.month, l.date.day),
  ]..sort();
  if (dates.length < 3) return null;
  final today = DateTime(now.year, now.month, now.day);

  // Still away: today would be the first day back.
  final sinceLast = today.difference(dates.last).inDays;
  if (sinceLast >= comebackMinGapDays) return _ramp(sinceLast, 1);

  // Back already: find the most recent break and how long ago the return was.
  for (var i = dates.length - 1; i >= 1; i--) {
    final gap = dates[i].difference(dates[i - 1]).inDays;
    if (gap < comebackMinGapDays) continue;
    if (i < 3) return null; // fewer than 3 sessions before the break
    final week = today.difference(dates[i]).inDays ~/ 7 + 1;
    return _ramp(gap, week);
  }
  return null;
}

/// Main strength sets for the comeback week. Warm-ups, physio, stretches and cardio stay the same.
WeeklyPlan applyComeback(WeeklyPlan plan, Comeback c) {
  PlannedExercise ease(PlannedExercise p) {
    if (p.exercise.category != ExerciseCategory.strength) return p;
    final s = p.sets ?? p.exercise.sets;
    return PlannedExercise(p.exercise, sets: math.max(1, (s * c.setsFactor).round()), reps: p.reps, seconds: p.seconds);
  }

  return WeeklyPlan(
    days: [
      for (final d in plan.days)
        PlanDay(
          weekday: d.weekday,
          type: d.type,
          title: d.title,
          warmUp: d.warmUp,
          main: d.main.map(ease).toList(),
          physio: d.physio,
          coolDown: d.coolDown,
        ),
    ],
    blocked: plan.blocked,
    maxLevel: plan.maxLevel,
    notes: [c.note, ...plan.notes],
    gentleOnly: plan.gentleOnly,
  );
}
