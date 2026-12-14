import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/gym.dart';
import '../../domain/history.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';

/// Every exercise you've done, how often, and your personal bests.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = historyFrom(ref.watch(workoutLogProvider));
    final fmt = DateFormat.MMMd();
    final lb = ref.watch(settingsProvider).useLb;
    final stuck = plateauedExercises(ref.watch(workoutLogProvider));
    final hearts = [
      for (final l in ref.watch(workoutLogProvider))
        if (l.heartAvg != null) l,
    ]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(title: const Text('History and personal bests')),
      body: history.isEmpty
          ? const Center(
              child: Padding(padding: EdgeInsets.all(24), child: Text('Finish a workout to see your history here.')),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (hearts.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.favorite_outline),
                    title: const Text('Heart rate in watch sessions'),
                    subtitle: Text(
                      [
                        for (final l in hearts.take(5))
                          '${fmt.format(l.date)}: average ${l.heartAvg}'
                              '${l.heartMax != null ? ', highest ${l.heartMax}' : ''} beats a minute',
                      ].join('\n'),
                    ),
                  ),
                for (final id in stuck.take(3))
                  if (exercisesById[id] case final e?) PlateauCard(exercise: e),
                for (final h in history)
                  if (exercisesById[h.exerciseId] case final e?)
                    ListTile(
                      title: Text(e.name),
                      subtitle: Text(
                        [
                          'Done ${h.dates.length} ${h.dates.length == 1 ? 'time' : 'times'}, last ${fmt.format(h.last!)}',
                          if (h.bestAmount != null)
                            'Best: ${h.bestAmount} ${e.reps != null ? 'reps per set' : 'seconds'} (${fmt.format(h.bestAmountDate!)})',
                          if (h.heaviestKg != null)
                            'Heaviest: ${formatWeight(h.heaviestKg!, lb: lb)} (${fmt.format(h.heaviestDate!)})',
                          if (h.bestForm != null) 'Best form: ${h.bestForm}%',
                        ].join('\n'),
                      ),
                      isThreeLine: h.bestAmount != null || h.heaviestKg != null,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/history/${e.id}'),
                    ),
              ],
            ),
    );
  }
}

/// "Stuck on an exercise?" with a few ideas to get moving again.
class PlateauCard extends StatelessWidget {
  const PlateauCard({super.key, required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 8,
              children: [
                const Icon(Icons.trending_flat),
                Expanded(child: Text('${exercise.name}: no progress for 3 weeks', style: text.titleMedium)),
              ],
            ),
            const Text('That\'s normal now and then. Some ideas:'),
            for (final t in plateauTips(exercise)) Text('•  $t'),
          ],
        ),
      ),
    );
  }
}
