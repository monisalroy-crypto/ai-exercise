import 'models.dart';
import 'safety.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// A pattern spotted in the person's own check-ins. Patterns, not proof.
class Insight {
  const Insight(this.text, {this.good = true});
  final String text;

  /// False when the pattern is worth a closer look (for example, pain after hard sessions).
  final bool good;
}

int moodScore(Mood m) => switch (m) {
  Mood.great => 3,
  Mood.okay => 2,
  Mood.low => 1,
  Mood.veryLow => 0,
};

double _avg(Iterable<num> x) => x.fold<num>(0, (s, v) => s + v) / x.length;

/// Needs at least [minEach] days in each group before saying anything, and only
/// reports differences big enough to notice (1 point of pain, half a mood step).
List<Insight> insightsFor({
  required List<WorkoutLog> logs,
  required List<PainCheck> pains,
  required List<(DateTime, Mood)> moods,
  int minEach = 3,
}) {
  final out = <Insight>[];
  final workoutDays = {for (final l in logs) _day(l.date)};
  final hardDays = {
    for (final l in logs)
      if ((l.rpe ?? 0) >= 4) _day(l.date),
  };
  final easyDays = {
    for (final l in logs)
      if (l.rpe != null && l.rpe! <= 3) _day(l.date),
  };

  // Average pain per day.
  final painByDay = <DateTime, List<int>>{};
  for (final p in pains) {
    painByDay.putIfAbsent(_day(p.date), () => []).add(p.level);
  }
  final dayPain = {for (final e in painByDay.entries) e.key: _avg(e.value)};
  bool after(DateTime d, Set<DateTime> days) => days.contains(DateTime(d.year, d.month, d.day - 1));

  final afterWorkout = [
    for (final e in dayPain.entries)
      if (after(e.key, workoutDays)) e.value,
  ];
  final afterRest = [
    for (final e in dayPain.entries)
      if (!after(e.key, workoutDays)) e.value,
  ];
  if (afterWorkout.length >= minEach && afterRest.length >= minEach) {
    final d = _avg(afterWorkout) - _avg(afterRest);
    if (d <= -1) {
      out.add(Insight('Your pain is usually ${(-d).toStringAsFixed(1)} points lower the day after you exercise.'));
    } else if (d >= 1) {
      out.add(
        Insight(
          'Your pain is usually ${d.toStringAsFixed(1)} points higher the day after you exercise. '
          'Try easier versions, and mention it to your doctor or physio.',
          good: false,
        ),
      );
    }
  }

  final afterHard = [
    for (final e in dayPain.entries)
      if (after(e.key, hardDays)) e.value,
  ];
  final afterEasy = [
    for (final e in dayPain.entries)
      if (after(e.key, easyDays) && !after(e.key, hardDays)) e.value,
  ];
  if (afterHard.length >= minEach && afterEasy.length >= minEach) {
    final d = _avg(afterHard) - _avg(afterEasy);
    if (d >= 1) {
      out.add(
        Insight(
          'Pain is higher after sessions you rated hard. Easier sessions seem to suit you better right now.',
          good: false,
        ),
      );
    }
  }

  final moodOn = <double>[];
  final moodOff = <double>[];
  for (final (d, m) in moods) {
    (workoutDays.contains(_day(d)) ? moodOn : moodOff).add(moodScore(m).toDouble());
  }
  if (moodOn.length >= minEach && moodOff.length >= minEach && _avg(moodOn) - _avg(moodOff) >= 0.5) {
    out.add(const Insight('You tend to feel better on days you move.'));
  }

  final worseMornings = pains.where((p) => p.worseNextMorning).length;
  if (worseMornings >= 2) {
    out.add(
      Insight(
        'You\'ve noted pain worse the next morning $worseMornings times. '
        'If that keeps happening, check with your doctor or physio.',
        good: false,
      ),
    );
  }
  return out;
}

/// Weeks in a row (ending this week or last week) where the person hit their
/// weekly goal. Counts any activity, so a walk or a physio visit counts too.
int weeksOnTarget(List<WorkoutLog> all, int goal, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  DateTime monday(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));
  final daysByWeek = <DateTime, Set<DateTime>>{};
  for (final l in all) {
    daysByWeek.putIfAbsent(monday(l.date), () => {}).add(_day(l.date));
  }
  bool hit(DateTime w) => (daysByWeek[w]?.length ?? 0) >= goal;
  var w = monday(today);
  // The current week doesn't break the run until it's over.
  if (!hit(w)) w = DateTime(w.year, w.month, w.day - 7);
  var n = 0;
  while (hit(w) && n < 520) {
    n++;
    w = DateTime(w.year, w.month, w.day - 7);
  }
  return n;
}
