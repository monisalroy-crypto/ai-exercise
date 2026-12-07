import 'exercise_library.dart';
import 'models.dart';

enum PathKind { strength, gentle, physio }

class SkillPath {
  const SkillPath(this.id, this.title, this.blurb, this.kind, this.steps, {this.area});
  final String id;
  final String title;
  final String blurb;
  final PathKind kind;

  /// Exercise ids, easiest first.
  final List<String> steps;
  final BodyArea? area;
}

/// Step-by-step ladders: master one move, then the next one opens.
const skillPaths = <SkillPath>[
  SkillPath('push', 'Push-up ladder', 'From the wall to the floor.', PathKind.strength, [
    'wall_pushup',
    'knee_pushup',
    'pushup',
  ]),
  SkillPath('legs', 'Leg strength ladder', 'From standing up out of a chair to full lunges.', PathKind.strength, [
    'sit_to_stand',
    'squat',
    'split_squat',
    'reverse_lunge',
    'lunge',
  ]),
  SkillPath('core', 'Core ladder', 'From a gentle tummy brace to a side plank.', PathKind.strength, [
    'core_brace',
    'bird_dog',
    'brace_march',
    'dead_bug',
    'plank',
    'side_plank',
  ]),
  SkillPath('pull', 'Pull-up ladder', 'Needs a pull-up bar.', PathKind.strength, ['dead_hang', 'pull_up']),
  SkillPath('glutes', 'Hips and glutes ladder', 'Stronger hips for walking, stairs and sport.', PathKind.strength, [
    'clamshell',
    'glute_bridge',
    'glute_kickback',
  ]),
  SkillPath('seated', 'Chair to standing', 'Builds leg strength from a chair.', PathKind.gentle, [
    'seated_march',
    'seated_knee_extension',
    'sit_to_stand',
  ]),
  SkillPath('balance', 'Steady on your feet', 'Balance steps that help prevent falls.', PathKind.gentle, [
    'seated_heel_toe_raise',
    'calf_raise',
    'single_leg_stand',
    'heel_toe_walk',
  ]),
  SkillPath('knee', 'Knee rehab ladder', 'General knee steps. Follow your physio if you have one.', PathKind.physio, [
    'quad_set',
    'straight_leg_raise',
    'mini_squat',
    'step_up',
  ], area: BodyArea.knee),
  SkillPath('shoulder', 'Shoulder rehab ladder', 'From gentle swings to lifting your arms overhead.', PathKind.physio, [
    'pendulum',
    'wall_finger_walk',
    'wall_slide',
    'band_external_rotation',
    'prone_t_raise',
    'prone_y_raise',
  ], area: BodyArea.shoulder),
  SkillPath('back', 'Back care ladder', 'Gentle core control for a happier lower back.', PathKind.physio, [
    'pelvic_tilt',
    'core_brace',
    'bird_dog',
    'brace_march',
  ], area: BodyArea.lowerBack),
  SkillPath('ankle', 'Ankle rehab ladder', 'After a sprain or for weak ankles.', PathKind.physio, [
    'ankle_circles',
    'calf_raise',
    'single_leg_stand',
    'heel_drop',
  ], area: BodyArea.ankle),
];

List<Exercise> exercisesFor(SkillPath p) => [for (final id in p.steps) exercisesById[id]!];

/// Sessions needed with a step before the next one opens.
const sessionsToUnlock = 3;

enum RungState { done, current, locked, notForYou }

class StepStatus {
  const StepStatus(this.exercise, this.state, this.sessions);
  final Exercise exercise;
  final RungState state;

  /// Separate days this move was done.
  final int sessions;
}

/// Separate days each exercise was done, from the workout log.
Map<String, int> sessionsPerExercise(List<WorkoutLog> logs) {
  final days = <String, Set<DateTime>>{};
  for (final l in logs) {
    final d = DateTime(l.date.year, l.date.month, l.date.day);
    for (final id in l.exerciseIds) {
      (days[id] ??= {}).add(d);
    }
  }
  return {for (final e in days.entries) e.key: e.value.length};
}

/// Where the person is on a path. A step is done after [sessionsToUnlock]
/// sessions. The step after the last done one is current. Steps that don't
/// suit the person (age, conditions, equipment, safety) are never unlocked,
/// and while [paused] (recent pain) no new step opens.
List<StepStatus> pathProgress(
  SkillPath path,
  Map<String, int> sessions,
  bool Function(Exercise) suits, {
  bool paused = false,
}) {
  final out = <StepStatus>[];
  var open = true; // the next suitable step that isn't done yet is current
  for (final (i, id) in path.steps.indexed) {
    final e = exercisesById[id]!;
    final n = sessions[id] ?? 0;
    if (!suits(e)) {
      out.add(StepStatus(e, RungState.notForYou, n));
      open = false;
      continue;
    }
    if (n >= sessionsToUnlock && open) {
      out.add(StepStatus(e, RungState.done, n));
      continue;
    }
    if (open && (i == 0 || !paused || n > 0)) {
      out.add(StepStatus(e, RungState.current, n));
    } else {
      out.add(StepStatus(e, RungState.locked, n));
    }
    open = false;
  }
  return out;
}
