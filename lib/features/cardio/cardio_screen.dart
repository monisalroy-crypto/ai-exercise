import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cardio.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

IconData cardioIcon(CardioKind k) => switch (k) {
  CardioKind.walk => Icons.directions_walk,
  CardioKind.run => Icons.directions_run,
  CardioKind.cycle => Icons.directions_bike,
  CardioKind.indoor => Icons.home_outlined,
};

/// Walking, running, cycling and indoor cardio: the plan you follow, other plans, and "just track".
class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  Future<void> _startPlan(BuildContext context, WidgetRef ref, CardioPlan plan) async {
    final current = ref.read(cardioProgressProvider);
    if (current != null && current.planId != plan.id && current.done.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Switch to ${plan.name}?'),
          content: Text(
            'You\'re partway through ${cardioPlanById(current.planId)?.name ?? 'another plan'}. '
            'Switching starts the new plan at week 1. Your past sessions stay in your history.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Switch')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref.read(cardioProgressProvider.notifier).set(CardioProgress(planId: plan.id, started: DateTime.now()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(activeProfileProvider);
    final progress = ref.watch(cardioProgressProvider);
    final pacing = ref.watch(pacingProvider).on;
    final text = Theme.of(context).textTheme;
    if (p == null) return const Scaffold();
    final active = progress == null ? null : cardioPlanById(progress.planId);
    final next = active == null ? null : progress!.next(active);
    final suitable = [
      for (final c in cardioPlans)
        if (cardioPlanSuits(c, p, pacing: pacing)) c,
    ];
    final notNow = [
      for (final c in cardioPlans)
        if (!cardioPlanSuits(c, p, pacing: pacing)) c,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Walk, run and ride')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (active != null) ...[
            Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Icon(cardioIcon(active.kind)),
                        Expanded(child: Text(active.name, style: text.titleLarge)),
                      ],
                    ),
                    LinearProgressIndicator(value: progress!.done.length / active.sessionCount),
                    Text('${progress.done.length} of ${active.sessionCount} sessions done'),
                    if (next == null)
                      Text('You finished the plan. Well done!', style: text.titleMedium)
                    else ...[
                      Text(
                        'Next: week ${next.$1}, session ${next.$2}. '
                        '${active.weeks[next.$1 - 1][next.$2 - 1].title} '
                        '(${active.weeks[next.$1 - 1][next.$2 - 1].minutes} min)',
                        style: text.bodyLarge,
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Start this session'),
                          onPressed: () => context.push('/cardio/session?plan=${active.id}&w=${next.$1}&s=${next.$2}'),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (next.$1 > 1)
                            TextButton(
                              onPressed: () =>
                                  ref.read(cardioProgressProvider.notifier).set(progress.repeatWeek(next.$1 - 1)),
                              child: Text('Repeat week ${next.$1 - 1}'),
                            ),
                          TextButton(
                            onPressed: () => ref.read(cardioProgressProvider.notifier).set(null),
                            child: const Text('Stop this plan'),
                          ),
                        ],
                      ),
                    ],
                    if (active.outdoor)
                      Text(
                        'Hot day? Go early or late, take water, and stop if you feel dizzy, sick or confused.',
                        style: text.bodyMedium,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text('Just go', style: text.titleMedium),
          const Text('A timer, voice cues and (if you turn it on) distance. No plan needed.'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.directions_walk),
                label: const Text('Walk'),
                onPressed: () => context.push('/cardio/session?free=walk'),
              ),
              if (cardioPlanSuits(cardioPlanById('run_5k')!, p, pacing: pacing))
                ActionChip(
                  avatar: const Icon(Icons.directions_run),
                  label: const Text('Run'),
                  onPressed: () => context.push('/cardio/session?free=run'),
                ),
              if (!p.sitsOnly && !pacing)
                ActionChip(
                  avatar: const Icon(Icons.directions_bike),
                  label: const Text('Ride'),
                  onPressed: () => context.push('/cardio/session?free=cycle'),
                ),
            ],
          ),
          if (p.age >= 13)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Count distance with GPS'),
              subtitle: const Text(
                'For walks, runs and rides outside. Uses your phone\'s location only while a session is going. '
                'Only the total distance is kept; your route isn\'t saved or sent anywhere.',
              ),
              value: ref.watch(gpsOnProvider),
              onChanged: (v) => ref.read(gpsOnProvider.notifier).set(v),
            ),
          const SizedBox(height: 16),
          Text(active == null ? 'Pick a plan' : 'Other plans', style: text.titleMedium),
          for (final c in suitable)
            if (c.id != active?.id)
              Card(
                child: ListTile(
                  leading: Icon(cardioIcon(c.kind)),
                  title: Text(c.name),
                  subtitle: Text('${c.blurb}${c.before == null ? '' : '\nBefore you start: ${c.before}'}'),
                  isThreeLine: true,
                  trailing: TextButton(onPressed: () => _startPlan(context, ref, c), child: const Text('Start')),
                ),
              ),
          if (notNow.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Not for you right now', style: text.titleMedium),
            for (final c in notNow)
              ListTile(
                leading: Icon(cardioIcon(c.kind)),
                title: Text(c.name),
                subtitle: Text(
                  pacing ? 'Pacing mode is on: walking and gentle indoor cardio only.' : cardioWhyNot(c, p),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
