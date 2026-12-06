import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/guidelines.dart';
import '../../domain/models.dart';
import '../../domain/streaks.dart';
import '../../state/providers.dart';

class ProgressTab extends ConsumerWidget {
  const ProgressTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = [...ref.watch(workoutLogProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final all = ref.watch(allActivityProvider);
    final others = [...ref.watch(otherActivityProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final profile = ref.watch(activeProfileProvider);
    final streak = currentStreak(all);
    final week = workoutsThisWeek(all);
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
        if (profile != null) _GuidelineCard(age: profile.age, all: all),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.emoji_events_outlined),
            title: const Text('History and personal bests'),
            subtitle: const Text('Every exercise you\'ve done and your best results'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/history'),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.summarize_outlined),
            title: const Text('Weekly and monthly reports'),
            subtitle: const Text('Including a PDF for your doctor or physio'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/reports'),
          ),
        ),
        if ((profile?.age ?? 0) >= 18 && !(profile?.noNumbers ?? false))
          Card(
            child: ListTile(
              leading: const Icon(Icons.accessibility_new),
              title: const Text('Body progress'),
              subtitle: const Text('Scans, before and after, measurements'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/body-progress'),
            ),
          ),
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Log other activity'),
          onPressed: () => _logOther(context, ref),
        ),
        for (final o in others.take(5))
          ListTile(
            dense: true,
            leading: const Icon(Icons.directions_walk),
            title: Text('${o.name} · ${o.minutes} min'),
            subtitle: Text(DateFormat.yMMMEd().format(o.date)),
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

Future<void> _logOther(BuildContext context, WidgetRef ref) async {
  const kinds = ['Walk', 'Gardening', 'Sport', 'Swimming', 'Cycling', 'Dancing', 'Physio visit', 'Housework'];
  var name = kinds.first;
  var minutes = 30.0;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Log other activity', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in kinds)
                    ChoiceChip(label: Text(k), selected: name == k, onSelected: (_) => setState(() => name = k)),
                ],
              ),
              const SizedBox(height: 12),
              Text('${minutes.round()} minutes', style: Theme.of(ctx).textTheme.titleMedium),
              Slider(value: minutes, min: 5, max: 180, divisions: 35, onChanged: (v) => setState(() => minutes = v)),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok == true) {
    await ref.read(otherActivityProvider.notifier).add(
      OtherActivity(id: uuid.v4(), date: DateTime.now(), name: name, minutes: minutes.round()),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved. It counts toward your week.')));
    }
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

/// Weekly guideline meter: active minutes and strength days against the WHO
/// targets for this person's age. Counts app sessions, other activities and
/// watch workouts.
class _GuidelineCard extends StatelessWidget {
  const _GuidelineCard({required this.age, required this.all});
  final int age;
  final List<WorkoutLog> all;

  @override
  Widget build(BuildContext context) {
    final g = guidelineFor(age);
    final minutes = activeMinutesThisWeek(all);
    final strengthIds = {
      for (final e in exerciseLibrary)
        if (e.category == ExerciseCategory.strength) e.id,
    };
    final strength = strengthDaysThisWeek(all, strengthIds);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    Widget bar(String label, int value, int target, String unit) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: text.titleSmall)),
              Text('$value of $target $unit', style: text.labelLarge),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (value / target).clamp(0, 1).toDouble(),
              minHeight: 10,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weekly health guideline', style: text.titleMedium),
            bar('Active minutes', minutes, g.minutes, 'min'),
            bar('Strength days', strength, g.strengthDays, 'days'),
            const SizedBox(height: 10),
            Text(g.source, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
