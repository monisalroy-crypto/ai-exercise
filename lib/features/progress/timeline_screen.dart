import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/timeline.dart';
import '../../state/providers.dart';

/// Progress > Your timeline: everything so far, month by month.
class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = buildTimeline(
      logs: ref.watch(workoutLogProvider),
      scans: [for (final s in ref.watch(bodyScanProvider)) s.date],
      measurements: ref.watch(measurementsProvider),
      wins: ref.watch(winsProvider),
      activities: ref.watch(otherActivityProvider),
    );
    final text = Theme.of(context).textTheme;
    final fmt = DateFormat.yMMMM();
    return Scaffold(
      appBar: AppBar(title: const Text('Your timeline')),
      body: months.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Your timeline starts with your first workout.', textAlign: TextAlign.center),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Everything you have done in the app, newest first. It stays on this phone and in your backups.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 8),
                for (final m in months)
                  Card(
                    margin: const EdgeInsets.only(top: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(fmt.format(m.month), style: text.titleMedium),
                          Text(
                            '${m.workouts} ${m.workouts == 1 ? 'workout' : 'workouts'} · ${m.minutes} active minutes',
                          ),
                          for (final e in m.events.take(12)) Text('• $e', style: text.bodyMedium),
                          if (m.events.length > 12) Text('and ${m.events.length - 12} more', style: text.bodySmall),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
