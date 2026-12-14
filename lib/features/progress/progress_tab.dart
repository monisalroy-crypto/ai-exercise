import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cardio.dart' show distanceText;

import '../../domain/exercise_library.dart';
import '../../domain/guidelines.dart';
import '../../domain/insights.dart';
import '../../domain/models.dart';
import '../../domain/streaks.dart';
import '../../state/providers.dart';
import 'exercise_log_screen.dart';
import 'muscle_map.dart';

class ProgressTab extends ConsumerWidget {
  const ProgressTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = [...ref.watch(workoutLogProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final all = ref.watch(allActivityProvider);
    final others = [...ref.watch(otherActivityProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final profile = ref.watch(activeProfileProvider);
    final weeksOn = weeksOnTarget(all, profile?.daysPerWeek ?? 3);
    ref.watch(moodProvider);
    final insights = insightsFor(
      logs: logs,
      pains: ref.watch(painProvider),
      moods: ref.read(moodProvider.notifier).dated,
    );
    final wins = [...ref.watch(winsProvider)]..sort((a, b) => b.date.compareTo(a.date));
    final week = workoutsThisWeek(all);
    final goal = profile?.daysPerWeek ?? 3;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: _Stat(label: weeksOn == 1 ? 'Week on goal' : 'Weeks on goal', value: '$weeksOn'),
            ),
            Expanded(
              child: _Stat(label: 'This week', value: '$week / $goal'),
            ),
            Expanded(
              child: _Stat(label: 'Total', value: '${logs.length}'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Any movement counts toward your week: walks, stretching, physio visits. Rest days are part of the plan.',
            style: text.bodySmall,
          ),
        ),
        if (profile != null) _GuidelineCard(age: profile.age, all: all),
        const MuscleMapCard(),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.stairs_outlined),
            title: const Text('Skill paths'),
            subtitle: const Text('Master a move, then unlock the next one.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/skills'),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.calculate_outlined),
            title: const Text('Tools'),
            subtitle: const Text('Heart rate zones, water, one-rep max and more.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/tools'),
          ),
        ),
        if (insights.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Text('Patterns in your check-ins', style: text.titleMedium),
                  for (final i in insights)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Icon(i.good ? Icons.trending_up : Icons.info_outline, size: 20),
                        Expanded(child: Text(i.text)),
                      ],
                    ),
                  Text('Patterns, not proof. Based only on what you logged.', style: text.bodySmall),
                ],
              ),
            ),
          ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text('Real-life wins', style: text.titleMedium),
                if (wins.isEmpty)
                  const Text(
                    'Noticed something easier in daily life? Stairs, shopping, playing with the kids? Note it here.',
                  ),
                for (final w in wins.take(3)) Text('${DateFormat.MMMd().format(w.date)}: ${w.text}'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Add a win'),
                    onPressed: () => _addWin(context, ref),
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.sports_outlined),
            title: const Text('My coach or physio'),
            subtitle: Text(
              ref.watch(coachPlanProvider) == null
                  ? 'Get a plan from them and send your progress back'
                  : 'Following a plan from ${ref.watch(coachPlanProvider)!.coachName.isEmpty ? 'your coach' : ref.watch(coachPlanProvider)!.coachName}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/my-coach'),
          ),
        ),
        if (healthConnectAllowed(ref.watch(activeProfileProvider), ref.watch(settingsProvider).healthProfileId))
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: const Icon(Icons.watch_outlined),
              title: const Text('From your watch'),
              subtitle: const Text('Sleep, weight, water and heart rate in your sessions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/watch-data'),
            ),
          ),
        if ((ref.watch(activeProfileProvider)?.age ?? 18) >= 13)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Understand your pain'),
              subtitle: const Text('Short reads on pain, flare-ups and why moving helps'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/lessons'),
            ),
          ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: const Text('Your week in plain words'),
            subtitle: const Text('A short recap, reworded by the phone\'s own AI where it has one'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/week-story'),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.bubble_chart_outlined),
            title: const Text('Camera games'),
            subtitle: const Text('Pop bubbles, freeze dance and copy the shape. Great with children'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/kids-games'),
          ),
        ),
        if ((ref.watch(activeProfileProvider)?.age ?? 18) >= 18)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: const Text('Fitness check'),
              subtitle: const Text('Six simple tests every 3 months, plus a balance sway test'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/fitness-check'),
            ),
          ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: const Text('Trends and charts'),
            subtitle: const Text('Food, workouts, body weight and weights lifted over time'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/trends'),
          ),
        ),
        if ((ref.watch(activeProfileProvider)?.age ?? 18) >= 12)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: const Icon(Icons.edit_calendar_outlined),
              title: const Text('Symptom notes'),
              subtitle: const Text('Periods, menopause or anything else. Private to this phone'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/symptoms'),
            ),
          ),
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
            leading: const Icon(Icons.timeline),
            title: const Text('Your timeline'),
            subtitle: const Text('Everything so far, month by month: firsts, bests, scans and wins'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/timeline'),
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
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.diversity_3_outlined),
            title: const Text('Family team challenge'),
            subtitle: Text(
              ref.watch(familyChallengeProvider)?.title ?? 'Add up everyone\'s minutes toward one goal. No rankings.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/family'),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: ListTile(
            leading: const Icon(Icons.healing_outlined),
            title: const Text('Physio mode'),
            subtitle: Text(
              (profile?.physioProgramme.isEmpty ?? true)
                  ? 'Add your physio\'s exercises, a rehab goal and measurements'
                  : '${profile!.physioProgramme.length} exercises from your physio',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/physio'),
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
            title: Text(
              '${o.name} · ${o.minutes} min'
              '${o.meters == null ? '' : ' · ${distanceText(o.meters!, miles: ref.watch(settingsProvider).useLb)}'}',
            ),
            subtitle: Text(DateFormat.yMMMEd().format(o.date)),
          ),
        const SizedBox(height: 16),
        Text('Badges', style: text.titleMedium),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in badgesFor(logs, child: (ref.watch(activeProfileProvider)?.age ?? 18) < 13))
              Chip(avatar: Icon(b.earned ? Icons.emoji_events : Icons.lock_outline), label: Text(b.title)),
          ],
        ),
        const SizedBox(height: 16),
        Text('Recent workouts', style: text.titleMedium),
        if (logs.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No workouts yet.')),
        for (final l in logs.take(20))
          ListTile(
            onTap: () => _showWorkout(context, ref, l),
            trailing: const Icon(Icons.chevron_right),
            title: Text(DateFormat.yMMMEd().format(l.date)),
            subtitle: Text(
              [
                '${l.exerciseIds.length} exercises',
                for (final e in l.formScores.entries) '${exercisesById[e.key]?.name ?? e.key}: form ${e.value}%',
              ].join(' · '),
            ),
          ),
      ],
    );
  }
}

/// One finished workout, exercise by exercise and set by set.
Future<void> _showWorkout(BuildContext context, WidgetRef ref, WorkoutLog l) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    builder: (ctx, scroll) => ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Text(DateFormat.yMMMEd().format(l.date), style: Theme.of(ctx).textTheme.titleLarge),
        if (l.minutes > 0) Text('${l.minutes} minutes'),
        for (final id in l.exerciseIds.toSet())
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(exercisesById[id]?.name ?? id),
            subtitle: Text(
              setsText(
                l,
                id,
                lb: ref.read(settingsProvider).useLb,
                unit: exercisesById[id]?.reps != null ? 'reps' : 's',
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(ctx);
              context.push('/history/$id');
            },
          ),
      ],
    ),
  ),
);

Future<void> _addWin(BuildContext context, WidgetRef ref) async {
  final controller = TextEditingController();
  final text = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text('What got easier?', style: Theme.of(ctx).textTheme.titleLarge),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final idea in realWinIdeas)
                  ActionChip(label: Text(idea), onPressed: () => Navigator.pop(ctx, idea)),
              ],
            ),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: 'Or type your own'),
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (v) => Navigator.pop(ctx, v),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Save')),
            ),
          ],
        ),
      ),
    ),
  );
  if (text == null || text.trim().isEmpty) return;
  await ref.read(winsProvider.notifier).add(RealWin(id: uuid.v4(), date: DateTime.now(), text: text.trim()));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nice. That\'s what this is all for.')));
  }
}

Future<void> _logOther(BuildContext context, WidgetRef ref) async {
  const kinds = [
    'Walk',
    'Gardening',
    'Sport',
    'Swimming',
    'Cycling',
    'Dancing',
    'Physio visit',
    'Stretching or yoga',
    'Housework',
  ];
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
          child: SingleChildScrollView(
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
    ),
  );
  if (ok == true) {
    await ref
        .read(otherActivityProvider.notifier)
        .add(OtherActivity(id: uuid.v4(), date: DateTime.now(), name: name, minutes: minutes.round()));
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
class _GuidelineCard extends ConsumerWidget {
  const _GuidelineCard({required this.age, required this.all});
  final int age;
  final List<WorkoutLog> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = guidelineFor(age);
    final minutes = activeMinutesThisWeek(all);
    final strengthIds = {
      for (final e in exerciseLibrary)
        if (e.category == ExerciseCategory.strength) e.id,
    };
    final strength = strengthDaysThisWeek(all, strengthIds);
    final boneIds = {
      for (final e in exerciseLibrary)
        if (e.traits.contains(Trait.boneImpact)) e.id,
      'jump_rope',
      'jumping_jacks',
      'high_knees',
      'rope_high_knee',
    };
    final bone = boneDaysThisWeek(all, boneIds);
    final breakDays = moveBreakDaysThisWeek(ref.watch(moveBreaksProvider));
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
            if (age < 18) bar('Bone days (jumping, hopping, skipping)', bone, boneDaysTarget, 'days'),
            bar('Days with $moveBreaksPerDay breaks from sitting', breakDays, 7, 'days'),
            const SizedBox(height: 10),
            Text(g.source, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
