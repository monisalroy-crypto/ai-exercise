import 'models.dart';

/// The "more ways to move" cards on Today, which the person's goal puts in order.
enum HomeCard { quickMoves, cardio, stretch, camera, bodyProgress }

/// Most useful first for each goal. Every card still shows; only the order changes.
List<HomeCard> homeOrder(Goal g) => switch (g) {
  Goal.loseWeight => const [
    HomeCard.cardio,
    HomeCard.quickMoves,
    HomeCard.bodyProgress,
    HomeCard.camera,
    HomeCard.stretch,
  ],
  Goal.buildStrength => const [
    HomeCard.camera,
    HomeCard.bodyProgress,
    HomeCard.quickMoves,
    HomeCard.cardio,
    HomeCard.stretch,
  ],
  Goal.mobilityAndPain => const [
    HomeCard.stretch,
    HomeCard.camera,
    HomeCard.quickMoves,
    HomeCard.cardio,
    HomeCard.bodyProgress,
  ],
  Goal.stayActiveSenior => const [
    HomeCard.quickMoves,
    HomeCard.stretch,
    HomeCard.cardio,
    HomeCard.camera,
    HomeCard.bodyProgress,
  ],
  Goal.generalFitness => const [
    HomeCard.quickMoves,
    HomeCard.cardio,
    HomeCard.stretch,
    HomeCard.camera,
    HomeCard.bodyProgress,
  ],
};

/// What the goal card says: a heading, one or two plain lines of progress, and one next step.
class GoalFocus {
  const GoalFocus({required this.title, required this.lines, required this.action, required this.route});
  final String title;
  final List<String> lines;
  final String action;
  final String route;
}

String goalName(Goal g) => switch (g) {
  Goal.generalFitness => 'Get fitter',
  Goal.loseWeight => 'Lose weight',
  Goal.buildStrength => 'Get stronger',
  Goal.mobilityAndPain => 'Move with less pain',
  Goal.stayActiveSenior => 'Stay active and steady',
};

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Days with any logged activity in the 7 days up to [now].
int activeDaysLast7(List<WorkoutLog> logs, DateTime now) {
  final from = _day(now).subtract(const Duration(days: 6));
  return logs.where((l) => !l.date.isBefore(from)).map((l) => _day(l.date)).toSet().length;
}

/// Change in body weight over about 4 weeks: latest weigh-in minus the earliest one 21 to 35 days before it.
/// Null without enough weigh-ins.
double? weightChange4Weeks(List<WeightEntry> weights) {
  if (weights.length < 2) return null;
  final sorted = [...weights]..sort((a, b) => a.date.compareTo(b.date));
  final last = sorted.last;
  final earlier = sorted.where((w) {
    final days = last.date.difference(w.date).inDays;
    return days >= 21 && days <= 35;
  }).firstOrNull;
  return earlier == null ? null : last.kg - earlier.kg;
}

/// Best change in top working weight per exercise between the first and last session of the past 8 weeks.
/// Returns the exercise id and the change in kg, or null if nothing has gone up.
(String, double)? bestLiftGain(List<WorkoutLog> logs, DateTime now) {
  final from = now.subtract(const Duration(days: 56));
  final first = <String, double>{}, last = <String, double>{};
  for (final l in [...logs.where((l) => l.date.isAfter(from))]..sort((a, b) => a.date.compareTo(b.date))) {
    for (final e in l.loadsKg.entries) {
      if (e.value.isEmpty) continue;
      final top = e.value.reduce((a, b) => a > b ? a : b);
      if (top <= 0) continue;
      first.putIfAbsent(e.key, () => top);
      last[e.key] = top;
    }
  }
  (String, double)? best;
  for (final id in last.keys) {
    final gain = last[id]! - first[id]!;
    if (gain > 0 && (best == null || gain > best.$2)) best = (id, gain);
  }
  return best;
}

/// Average pain-check level for the 7 days up to [now], and for the 7 before that. Nulls when there are none.
(double?, double?) painAverages(List<PainCheck> checks, DateTime now) {
  final end = _day(now).add(const Duration(days: 1));
  double? avg(DateTime from, DateTime to) {
    final xs = checks.where((c) => !c.date.isBefore(from) && c.date.isBefore(to)).map((c) => c.level).toList();
    return xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
  }

  final weekAgo = end.subtract(const Duration(days: 7));
  return (avg(weekAgo, end), avg(weekAgo.subtract(const Duration(days: 7)), weekAgo));
}

/// Builds the goal card. [noNumbers] hides weight and calories (eating-disorder safeguard), [kcalToday] and
/// [kcalTarget] are today's food and target if the person tracks food, [nameOf] turns exercise ids into names.
GoalFocus goalFocus({
  required Profile profile,
  required DateTime now,
  required List<WorkoutLog> logs,
  required List<WeightEntry> weights,
  required List<PainCheck> pains,
  required int activeMinutesWeek,
  required int guidelineMinutes,
  int? kcalToday,
  int? kcalTarget,
  int? stepsToday,
  String Function(String id)? nameOf,
  String? stretchRoutineId,
}) {
  final days = activeDaysLast7(logs, now);
  final daysLine = 'Active on $days of the last 7 days.';
  final hide = profile.noNumbers;
  switch (profile.goal) {
    case Goal.loseWeight:
      final change = hide || profile.age < 18 ? null : weightChange4Weeks(weights);
      return GoalFocus(
        title: goalName(profile.goal),
        lines: [
          if (!hide && kcalToday != null && kcalTarget != null) 'Food today: $kcalToday of about $kcalTarget kcal.',
          if (change != null)
            change < 0
                ? 'Down ${(-change).toStringAsFixed(1)} kg over about 4 weeks. Steady and kind is the way.'
                : 'Weight is about the same or up over 4 weeks. That\'s normal; keep the habits going.',
          '$activeMinutesWeek of $guidelineMinutes active minutes this week.',
        ],
        action: 'Go for a walk',
        route: '/cardio',
      );
    case Goal.buildStrength:
      final gain = hide ? null : bestLiftGain(logs, now);
      return GoalFocus(
        title: goalName(profile.goal),
        lines: [
          daysLine,
          if (gain != null)
            'Most progress: ${nameOf?.call(gain.$1) ?? gain.$1}, up ${gain.$2.toStringAsFixed(gain.$2 % 1 == 0 ? 0 : 1)} kg in 8 weeks.'
          else
            'Log the weights you lift and your progress shows here.',
        ],
        action: 'See my lifts',
        route: '/history',
      );
    case Goal.mobilityAndPain:
      final (thisWeek, lastWeek) = painAverages(pains, now);
      return GoalFocus(
        title: goalName(profile.goal),
        lines: [
          if (thisWeek == null)
            'No pain checks this week. Rate your pain after a session to see how it changes.'
          else if (lastWeek == null)
            'Pain after sessions this week: about ${thisWeek.toStringAsFixed(1)} out of 10.'
          else
            'Pain after sessions: about ${thisWeek.toStringAsFixed(1)} out of 10, '
                '${thisWeek < lastWeek - 0.5
                    ? 'lower than last week (${lastWeek.toStringAsFixed(1)}).'
                    : thisWeek > lastWeek + 0.5
                    ? 'higher than last week (${lastWeek.toStringAsFixed(1)}). Go gently.'
                    : 'about the same as last week.'}',
          daysLine,
        ],
        action: stretchRoutineId == null ? 'Find gentle exercises' : 'Stretch and loosen up',
        route: stretchRoutineId == null ? '/library' : '/workout?stretch=$stretchRoutineId',
      );
    case Goal.stayActiveSenior:
      return GoalFocus(
        title: goalName(profile.goal),
        lines: [
          daysLine,
          if (stepsToday != null) '$stepsToday steps today.',
          'Balance and leg strength help prevent falls. A little every day is best.',
        ],
        action: profile.seatedOnly ? 'Do a seated workout' : 'Do 1 minute of sit-to-stands',
        route: profile.seatedOnly ? '/workout?min=10' : '/snack/sts',
      );
    case Goal.generalFitness:
      return GoalFocus(
        title: goalName(profile.goal),
        lines: ['$activeMinutesWeek of $guidelineMinutes active minutes this week.', daysLine],
        action: 'Walk, run or ride',
        route: '/cardio',
      );
  }
}
