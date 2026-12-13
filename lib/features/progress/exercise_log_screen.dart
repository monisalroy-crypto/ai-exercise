import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/history.dart';
import '../../domain/models.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';
import 'charts.dart';

/// One exercise: every session set by set, best and heaviest, and a progress chart.
class ExerciseLogScreen extends ConsumerWidget {
  const ExerciseLogScreen({super.key, required this.exerciseId});
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = exercisesById[exerciseId];
    final lb = ref.watch(settingsProvider).useLb;
    final logs = ref.watch(workoutLogProvider).where((l) => l.exerciseIds.contains(exerciseId)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final h = historyFrom(logs).where((x) => x.exerciseId == exerciseId).firstOrNull;
    final weights = heaviestOverTime(logs, exerciseId);
    final reps = [
      for (final l in logs.reversed)
        if (l.amounts[exerciseId] case final a?) (l.date, a.toDouble()),
    ];
    final t = Theme.of(context).textTheme;
    final fmt = DateFormat('EEE d MMM');
    final unit = e?.reps != null ? 'reps' : 's';
    return Scaffold(
      appBar: AppBar(title: Text(e?.name ?? exerciseId)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (h != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('Done ${h.dates.length}×')),
                if (h.bestAmount != null) Chip(label: Text('Best set: ${h.bestAmount} $unit')),
                if (h.heaviestKg != null) Chip(label: Text('Heaviest: ${formatWeight(h.heaviestKg!, lb: lb)}')),
              ],
            ),
          if (weights.length >= 2) ...[
            const SizedBox(height: 16),
            Text('Heaviest weight each session', style: t.titleMedium),
            LineChart(
              points: weights,
              format: (kg) => formatWeight(kg, lb: lb),
              semantics:
                  'Heaviest weight went from ${formatWeight(weights.first.$2, lb: lb)} '
                  'to ${formatWeight(weights.last.$2, lb: lb)}',
            ),
          ] else if (reps.length >= 2) ...[
            const SizedBox(height: 16),
            Text(
              e?.reps != null ? 'Best set each session (reps)' : 'Hold each session (seconds)',
              style: t.titleMedium,
            ),
            LineChart(
              points: reps,
              format: (v) => '${v.round()} $unit',
              semantics: 'Went from ${reps.first.$2.round()} to ${reps.last.$2.round()} $unit',
            ),
          ],
          const SizedBox(height: 16),
          Text('Sessions', style: t.titleMedium),
          if (logs.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Not done yet.')),
          for (final l in logs)
            Card(
              child: ListTile(
                title: Text(fmt.format(l.date)),
                subtitle: Text(setsText(l, exerciseId, lb: lb, unit: unit)),
              ),
            ),
          const SizedBox(height: 8),
          if (e != null)
            OutlinedButton(onPressed: () => context.push('/exercise/${e.id}'), child: const Text('How to do it')),
        ],
      ),
    );
  }
}

/// "Set 1: 10 reps × 8 kg" lines for one exercise in one session.
String setsText(WorkoutLog l, String id, {required bool lb, String unit = 'reps'}) {
  final reps = l.setReps[id] ?? const <int>[];
  final loads = l.loadsKg[id] ?? const <double>[];
  final n = reps.length > loads.length ? reps.length : loads.length;
  if (n == 0) {
    final a = l.amounts[id];
    return a == null ? 'Done' : 'Done: $a $unit per set';
  }
  final left = l.sideReps[id]?['left'] ?? const <int>[];
  final right = l.sideReps[id]?['right'] ?? const <int>[];
  return [
    for (var i = 0; i < n; i++)
      'Set ${i + 1}: ${[if (i < left.length && i < right.length) 'left ${left[i]}, right ${right[i]} reps' else if (i < reps.length) '${reps[i]} reps', if (i < loads.length) formatWeight(loads[i], lb: lb)].join(' × ')}',
  ].join('\n');
}
