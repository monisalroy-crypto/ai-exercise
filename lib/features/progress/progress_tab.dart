import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/streaks.dart';
import '../../state/providers.dart';

class ProgressTab extends ConsumerWidget {
  const ProgressTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = [...ref.watch(workoutLogProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final profile = ref.watch(activeProfileProvider);
    final streak = currentStreak(logs);
    final week = workoutsThisWeek(logs);
    final goal = profile?.daysPerWeek ?? 3;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(child: _Stat(label: 'Day streak', value: '$streak')),
            Expanded(child: _Stat(label: 'This week', value: '$week / $goal')),
            Expanded(child: _Stat(label: 'Total', value: '${logs.length}')),
          ],
        ),
        if ((profile?.age ?? 0) >= 18)
          Card(
            child: ListTile(
              leading: const Icon(Icons.accessibility_new),
              title: const Text('Body progress'),
              subtitle: const Text('Scans, before and after, measurements'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/body-progress'),
            ),
          ),
        const SizedBox(height: 16),
        Text('Badges', style: text.titleMedium),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in badgesFor(logs))
              Chip(
                avatar: Icon(b.earned ? Icons.emoji_events : Icons.lock_outline),
                label: Text(b.title),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Recent workouts', style: text.titleMedium),
        if (logs.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No workouts yet.')),
        for (final l in logs.take(20))
          ListTile(
            title: Text(DateFormat.yMMMEd().format(l.date)),
            subtitle: Text(
              [
                '${l.exerciseIds.length} exercises',
                for (final e in l.formScores.entries)
                  '${exercisesById[e.key]?.name ?? e.key}: form ${e.value}%',
              ].join(' · '),
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(label, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}
