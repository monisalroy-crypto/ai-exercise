import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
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
    return Scaffold(
      appBar: AppBar(title: const Text('History and personal bests')),
      body: history.isEmpty
          ? const Center(
              child: Padding(padding: EdgeInsets.all(24), child: Text('Finish a workout to see your history here.')),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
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
