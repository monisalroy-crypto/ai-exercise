import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/plan_builder.dart';
import '../../state/providers.dart';
import '../onboarding/labels.dart';
import 'why_this.dart';
import 'exercise_media.dart';

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = exercise;
    final noCamera = ref.watch(settingsProvider).noCamera;
    final profile = ref.watch(activeProfileProvider);
    final plan = ref.watch(planProvider);
    final inPlan = plan != null && plan.days.any((d) => d.all.any((x) => x.exercise.id == e.id));
    final text = Theme.of(context).textTheme;
    final easier = e.easierId == null ? null : exercisesById[e.easierId];
    final harder = e.harderId == null ? null : exercisesById[e.harderId];
    return Scaffold(
      appBar: AppBar(title: Text(e.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasMedia(e.id)) ...[
            ExerciseMedia(exerciseId: e.id),
            const SizedBox(height: 4),
            Text('Tap the demo to pause', style: text.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(categoryLabel(e.category))),
              Chip(label: Text(e.dose)),
              Chip(label: Text(['Gentle', 'Moderate', 'Hard'][e.level - 1])),
            ],
          ),
          if (profile != null && inPlan) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Why this is in your plan', style: text.titleSmall),
                    const SizedBox(height: 6),
                    for (final r in whyThis(profile, e))
                      Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $r')),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text('How to do it', style: text.titleMedium),
          for (final (i, step) in e.steps.indexed)
            ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(step),
            ),
          if (noCamera || e.formCheck == null) ...[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Checking yourself without the camera', style: text.titleSmall),
                    const SizedBox(height: 4),
                    for (final tip in selfCheckTips(e.category)) Text('• $tip'),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('Stop if you feel sharp pain, dizziness or chest pain.'),
            ),
          ),
          if (easier != null)
            ListTile(
              leading: const Icon(Icons.south),
              title: Text('Easier: ${easier.name}'),
              onTap: () => context.push('/exercise/${easier.id}'),
            ),
          if (harder != null)
            ListTile(
              leading: const Icon(Icons.north),
              title: Text('Harder: ${harder.name}'),
              onTap: () => context.push('/exercise/${harder.id}'),
            ),
          if (inPlan && profile != null)
            ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: const Text('Swap for a different exercise'),
              subtitle: const Text('Pick something you enjoy more. Only safe options are shown.'),
              onTap: () async {
                final options = alternativesFor(profile, e);
                final picked = await showModalBottomSheet<Exercise>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: options.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('No other safe options for this one yet.'),
                          )
                        : ListView(
                            shrinkWrap: true,
                            children: [
                              for (final o in options)
                                ListTile(
                                  title: Text(o.name),
                                  subtitle: Text(o.dose),
                                  onTap: () => Navigator.pop(ctx, o),
                                ),
                            ],
                          ),
                  ),
                );
                if (picked != null) {
                  await ref.read(swapsProvider.notifier).swap(e.id, picked.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Swapped for ${picked.name}')));
                    context.pop();
                  }
                }
              },
            ),
          if (e.formCheck != null && !noCamera) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.videocam),
              label: const Text('Check my form with the camera'),
              onPressed: () => context.push('/form-check/${e.id}'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Simple ways to check form without the camera.
List<String> selfCheckTips(ExerciseCategory c) => [
  'Count each rep out loud. If you lose count, that set is done.',
  'Do it side-on to a mirror or window reflection the first few times.',
  ...switch (c) {
    ExerciseCategory.strength => [
      'Move slowly: about 2 seconds down and 2 seconds up.',
      'You should be able to talk. If you hold your breath, make it easier.',
    ],
    ExerciseCategory.cardio => ['You should be a little out of breath but still able to say a sentence.'],
    ExerciseCategory.balance => ['Keep a chair or wall within reach. Fix your eyes on one spot.'],
    ExerciseCategory.physio ||
    ExerciseCategory.mobility => ['Move only in a pain-free range. Mild stretch is fine; sharp pain is not.'],
  },
];
