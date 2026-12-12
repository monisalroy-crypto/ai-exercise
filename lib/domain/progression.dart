import 'conditions.dart';
import 'models.dart';

/// Step for next week's plan, from how hard recent sessions felt.
enum Progress { easier, same, harder }

/// Looks at app sessions from the last 14 days. Moves up only when at least
/// 3 sessions felt easy (rated 1-2, or "could do 2 more" on most moves) and
/// none felt too hard; moves down when the last 2 rated sessions were 5.
/// Small steps (about 15% more reps) follow the 10-20% rule in the plan.
Progress progressFor(List<WorkoutLog> logs, {DateTime? now}) {
  final since = (now ?? DateTime.now()).subtract(const Duration(days: 14));
  final recent = logs.where((l) => l.date.isAfter(since) && l.exerciseIds.isNotEmpty).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final rated = recent.where((l) => l.rpe != null).toList();
  if (rated.length >= 2 && rated.reversed.take(2).every((l) => l.rpe == 5)) return Progress.easier;
  if (rated.any((l) => l.rpe! >= 5)) return Progress.same;
  bool easy(WorkoutLog l) {
    if (l.rpe != null) return l.rpe! <= 2;
    final votes = l.effort.values.toList();
    return votes.isNotEmpty && votes.where((v) => v == 'easy').length * 2 > votes.length;
  }

  return recent.where(easy).length >= 3 && !recent.any((l) => l.lighter) ? Progress.harder : Progress.same;
}

const rpeLabels = ['Very easy', 'Easy', 'Just right', 'Hard', 'Too hard'];

/// ACSM 2026 resistance training update: for power, use moderate loads and lift as fast as you can in the lifting
/// phase. Adults only, never in safe mode or with conditions that call for gentle or steady moves.
const powerCue = 'Power: lift up fast but controlled, then lower slowly over 2 to 3 seconds.';

const _noPowerConditions = {'heart', 'high_bp', 'osteoporosis', 'spine_fracture', 'pregnancy'};

bool powerAllowedFor(Profile p) =>
    p.age >= 18 &&
    !p.safeMode &&
    !p.conditionIds.any(_noPowerConditions.contains) &&
    !p.conditionIds.any((id) => conditionById(id)?.gentleOnly ?? false);

/// Strength moves done for reps that suit a fast lifting phase.
bool powerSuits(Exercise e) =>
    e.category == ExerciseCategory.strength && e.reps != null && !e.traits.contains(Trait.highImpact);
