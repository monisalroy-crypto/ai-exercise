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
    final scans = ref.watch(bodyScanProvider);
    final lastScan = scans.isEmpty ? null : (scans.toList()..sort((a, b) => a.date.compareTo(b.date))).last;
    final scanDue = lastScan == null || now.difference(lastScan.date).inDays >= 28;
    final cameraMoves = {
      for (final d in plan.days)
        for (final p in d.all)
          if (p.exercise.formCheck != null) p.exercise.id: p.exercise,
    }.values.toList();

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
        if (profile.age >= 18)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: ListTile(
                leading: Icon(Icons.accessibility_new, color: scheme.primary, size: 36),
                title: Text(lastScan == null ? 'Body scan' : 'Body progress'),
                subtitle: Text(
                  lastScan == null
                      ? 'Check your proportions and posture so you can see your progress.'
                      : scanDue
                      ? 'Time for your 4-weekly scan to see your progress.'
                      : 'See your before and after.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(lastScan == null ? '/body-scan' : '/body-progress'),
              ),
            ),
          ),
        if (cameraMoves.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.videocam, color: scheme.primary),
                        const SizedBox(width: 8),
                        Text('Camera form check', style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('Prop your phone up 2 to 3 metres away and the camera will count reps and check your form.'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in cameraMoves)
                          ActionChip(
                            avatar: const Icon(Icons.videocam_outlined, size: 18),
                            label: Text(e.name),
                            onPressed: () => context.push('/form-check/${e.id}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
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
