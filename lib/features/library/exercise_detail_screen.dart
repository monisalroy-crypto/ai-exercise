import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../onboarding/labels.dart';
import 'exercise_demo.dart';

class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key, required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    final text = Theme.of(context).textTheme;
    final easier = e.easierId == null ? null : exercisesById[e.easierId];
    final harder = e.harderId == null ? null : exercisesById[e.harderId];
    return Scaffold(
      appBar: AppBar(title: Text(e.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (hasDemo(e.id)) ...[
            ExerciseDemo(exerciseId: e.id),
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
          const SizedBox(height: 16),
          Text('How to do it', style: text.titleMedium),
          for (final (i, step) in e.steps.indexed)
            ListTile(
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(step),
            ),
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
          if (e.formCheck != null) ...[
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
