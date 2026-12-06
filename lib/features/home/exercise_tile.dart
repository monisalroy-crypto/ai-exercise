import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';

class ExerciseTile extends StatelessWidget {
  const ExerciseTile(this.item, {super.key});
  final PlannedExercise item;

  @override
  Widget build(BuildContext context) {
    final e = item.exercise;
    return ListTile(
      title: Text(e.name),
      subtitle: Text(item.dose),
      trailing: e.formCheck != null
          ? const Tooltip(message: 'Camera form check available', child: Icon(Icons.videocam_outlined))
          : null,
      onTap: () => context.push('/exercise/${e.id}'),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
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
