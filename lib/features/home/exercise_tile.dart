import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';

class ExerciseTile extends StatelessWidget {
  const ExerciseTile(this.item, {super.key});
  final PlannedExercise item;

  @override
  Widget build(BuildContext context) {
    final e = item.exercise;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: scheme.surfaceContainerHighest,
        foregroundColor: scheme.primary,
        child: Icon(categoryIcon(e.category), size: 20),
      ),
      title: Text(e.name),
      subtitle: Text(item.dose, style: TextStyle(color: scheme.onSurfaceVariant)),
      trailing: e.formCheck != null
          ? Tooltip(
              message: 'Camera form check available',
              child: Icon(Icons.videocam_outlined, color: scheme.onSurfaceVariant),
            )
          : null,
      onTap: () => context.push('/exercise/${e.id}'),
    );
  }
}

IconData categoryIcon(ExerciseCategory c) => switch (c) {
  ExerciseCategory.strength => Icons.fitness_center,
  ExerciseCategory.cardio => Icons.directions_run,
  ExerciseCategory.balance => Icons.self_improvement,
  ExerciseCategory.physio => Icons.healing_outlined,
  ExerciseCategory.mobility => Icons.spa_outlined,
};

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        letterSpacing: 1.2,
      ),
    ),
  );
}

List<Widget> dayContent(PlanDay day) => [
  if (day.warmUp.isNotEmpty) ...[const SectionHeader('Warm up'), ...day.warmUp.map(ExerciseTile.new)],
  if (day.main.isNotEmpty) ...[const SectionHeader('Main'), ...day.main.map(ExerciseTile.new)],
  if (day.physio.isNotEmpty) ...[const SectionHeader('Physio'), ...day.physio.map(ExerciseTile.new)],
  if (day.coolDown.isNotEmpty) ...[
    SectionHeader(day.type == DayType.rest ? 'Recovery stretches' : 'Cool down'),
    ...day.coolDown.map(ExerciseTile.new),
  ],
];
