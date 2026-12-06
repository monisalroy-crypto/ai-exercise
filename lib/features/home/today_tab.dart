import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/streaks.dart';
import '../../state/providers.dart';
import 'exercise_tile.dart';

const _encouragement = [
  'Every rep counts. Let\'s go!',
  'Small steps add up to big changes.',
  'Showing up is the hardest part, and you\'re here.',
  'Move a little today, feel better tomorrow.',
  'Consistency beats intensity.',
  'Your future self will thank you.',
  'Strong is built one day at a time.',
];

class TodayTab extends ConsumerWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final plan = ref.watch(planProvider);
    final logs = ref.watch(workoutLogProvider);
    if (profile == null || plan == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final today = plan.forWeekday(now.weekday);
    final streak = currentStreak(logs, now: now);
    final doneToday = logs.any(
      (l) => l.date.year == now.year && l.date.month == now.month && l.date.day == now.day,
    );
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text('Hi ${profile.name}', style: Theme.of(context).textTheme.headlineMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(_encouragement[now.day % _encouragement.length]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            child: ListTile(
              leading: Icon(Icons.local_fire_department, color: scheme.tertiary, size: 36),
              title: Text('$streak-day streak'),
              subtitle: Text(doneToday ? 'Done for today. Great work!' : 'Do today\'s session to keep it going.'),
            ),
          ),
        ),
        for (final note in plan.notes.take(2))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              color: plan.gentleOnly ? scheme.errorContainer : scheme.secondaryContainer,
              child: Padding(padding: const EdgeInsets.all(12), child: Text(note)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(today.title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ...dayContent(today),
        if (today.type != DayType.rest || today.coolDown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: Text(today.type == DayType.workout ? 'Start workout' : 'Start session'),
              onPressed: () => context.push('/workout'),
            ),
          ),
      ],
    );
  }
}
