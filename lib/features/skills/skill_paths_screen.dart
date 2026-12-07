import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/plan_builder.dart';
import '../../domain/safety.dart';
import '../../domain/skill_paths.dart';
import '../../state/providers.dart';

String pathKindLabel(PathKind k) => switch (k) {
  PathKind.strength => 'Strength',
  PathKind.gentle => 'Gentle',
  PathKind.physio => 'Physio',
};

/// Skill paths: ladders of moves. Do a move on 3 different days and the next
/// one opens. Moves that don't suit the person stay closed.
class SkillPathsScreen extends ConsumerWidget {
  const SkillPathsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final sessions = sessionsPerExercise(ref.watch(workoutLogProvider));
    final suits = suitsPerson(profile);
    final paused = recentPainNeedsEasier(ref.watch(painProvider));
    final text = Theme.of(context).textTheme;

    // Paths that start with a move the person can do come first.
    final ordered = [
      ...skillPaths.where((p) => suits(exercisesFor(p).first)),
      ...skillPaths.where((p) => !suits(exercisesFor(p).first)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Skill paths')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Do a move on $sessionsToUnlock different days and the next step opens. '
            'Moves that don\'t suit your body, age or equipment stay closed.',
            style: text.bodyMedium,
          ),
          if (paused)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(
                leading: const Icon(Icons.pause_circle_outline),
                title: const Text('New steps are paused'),
                subtitle: const Text('You reported pain recently. Keep to moves you know until it settles.'),
              ),
            ),
          for (final p in ordered)
            _PathCard(
              path: p,
              steps: pathProgress(p, sessions, suits, paused: paused),
            ),
        ],
      ),
    );
  }
}

class _PathCard extends ConsumerWidget {
  const _PathCard({required this.path, required this.steps});
  final SkillPath path;
  final List<StepStatus> steps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final done = steps.where((s) => s.state == RungState.done).length;
    final current = steps.where((s) => s.state == RungState.current).firstOrNull;
    final ci = current == null ? -1 : steps.indexOf(current);
    final prev = ci > 0 ? steps[ci - 1] : null;
    final plan = ref.watch(planProvider);
    final inPlan = <String>{for (final d in plan?.days ?? const <PlanDay>[]) ...d.all.map((x) => x.exercise.id)};

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Expanded(child: Text(path.title, style: text.titleMedium)),
                Text(pathKindLabel(path.kind), style: text.labelMedium),
              ],
            ),
            Text(path.blurb, style: text.bodySmall),
            Semantics(
              label: '$done of ${steps.length} steps done',
              child: LinearProgressIndicator(value: done / steps.length, borderRadius: BorderRadius.circular(4)),
            ),
            for (final (i, s) in steps.indexed)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(switch (s.state) {
                  RungState.done => Icons.check_circle,
                  RungState.current => Icons.radio_button_checked,
                  RungState.locked => Icons.lock_outline,
                  RungState.notForYou => Icons.block,
                }, color: s.state == RungState.done || s.state == RungState.current ? scheme.primary : scheme.outline),
                title: Text('${i + 1}. ${s.exercise.name}'),
                subtitle: Text(switch (s.state) {
                  RungState.done => 'Mastered',
                  RungState.current => 'Now: ${s.sessions.clamp(0, sessionsToUnlock)} of $sessionsToUnlock days',
                  RungState.locked => 'Opens after the step before',
                  RungState.notForYou => 'Not for you right now (age, condition, equipment or safety answers)',
                }),
                onTap: () => context.push('/exercise/${s.exercise.id}'),
              ),
            if (current != null &&
                prev != null &&
                inPlan.contains(prev.exercise.id) &&
                !inPlan.contains(current.exercise.id))
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: () async {
                    await ref.read(swapsProvider.notifier).swap(prev.exercise.id, current.exercise.id);
                    final now = <String>{
                      for (final d in ref.read(planProvider)?.days ?? const <PlanDay>[])
                        ...d.all.map((x) => x.exercise.id),
                    };
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          now.contains(current.exercise.id)
                              ? '${current.exercise.name} is now in your plan instead of ${prev.exercise.name}.'
                              : 'Saved. It joins your plan once your plan\'s difficulty allows it.',
                        ),
                      ),
                    );
                  },
                  child: Text('Use ${current.exercise.name} in my plan'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
