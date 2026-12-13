import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';
import 'charts.dart';

/// Charts over time: food, workouts, body weight and weights lifted.
class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  int _days = 7;
  String? _lift;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final settings = ref.watch(settingsProvider);
    final lb = settings.useLb;
    final t = Theme.of(context).textTheme;
    // Body-positive: no calorie or weight charts for children or "no numbers" profiles.
    final numbers = profile != null && !profile.noNumbers && profile.age >= 13;
    final targets = ref.watch(nutritionTargetsProvider);
    final food = dailyFood(ref.watch(foodProvider), days: _days);
    final avg = averageLogged(food);
    final dayLabel = _days == 7 ? DateFormat.E() : DateFormat.d();
    final logs = ref.watch(workoutLogProvider);
    final weeks = weeklyActivity(logs, ref.watch(otherActivityProvider));
    final weekLabel = DateFormat.MMMd();
    final weights = [...ref.watch(weightLogProvider)]..sort((a, b) => a.date.compareTo(b.date));
    final lifts = weightedExercises(logs);
    final lift = lifts.contains(_lift) ? _lift : lifts.firstOrNull;
    final liftPoints = lift == null ? const <(DateTime, double)>[] : heaviestOverTime(logs, lift);

    return Scaffold(
      appBar: AppBar(title: const Text('Trends and charts')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (numbers) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text('Food', style: t.titleLarge),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 days')),
                    ButtonSegment(value: 30, label: Text('30 days')),
                  ],
                  selected: {_days},
                  onSelectionChanged: (s) => setState(() => _days = s.first),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              avg.days == 0
                  ? 'No food logged in the last $_days days.'
                  : 'Average on the ${avg.days} ${avg.days == 1 ? 'day' : 'days'} you logged: '
                        '${avg.kcal} kcal and ${avg.protein} g protein'
                        '${targets?.calories != null ? ' (targets ${targets!.calories} kcal, ${targets.proteinG} g)' : ''}.',
            ),
            const SizedBox(height: 12),
            Text('Calories each day', style: t.titleMedium),
            BarChart(
              values: [for (final d in food) d.kcal.toDouble()],
              labels: [for (final d in food) dayLabel.format(d.day)],
              target: targets?.calories?.toDouble(),
              semantics: 'Calories each day for the last $_days days. Average ${avg.kcal}.',
            ),
            const SizedBox(height: 12),
            Text('Protein each day (g)', style: t.titleMedium),
            BarChart(
              values: [for (final d in food) d.protein],
              labels: [for (final d in food) dayLabel.format(d.day)],
              target: targets?.proteinG.toDouble(),
              semantics: 'Protein each day for the last $_days days. Average ${avg.protein} grams.',
            ),
            Text('Dashed line: your daily target.', style: t.bodySmall),
            const Divider(height: 32),
          ],
          Text('Workouts', style: t.titleLarge),
          const SizedBox(height: 8),
          Text('Sessions each week', style: t.titleMedium),
          BarChart(
            values: [for (final w in weeks) w.sessions.toDouble()],
            labels: [for (final w in weeks) weekLabel.format(w.start)],
            semantics: 'Sessions each week for 8 weeks. This week ${weeks.last.sessions}.',
          ),
          const SizedBox(height: 12),
          Text('Active minutes each week', style: t.titleMedium),
          BarChart(
            values: [for (final w in weeks) w.minutes.toDouble()],
            labels: [for (final w in weeks) weekLabel.format(w.start)],
            semantics: 'Active minutes each week for 8 weeks. This week ${weeks.last.minutes}.',
          ),
          Text('Includes other activity you logged, like walks.', style: t.bodySmall),
          const Divider(height: 32),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text('Weights lifted', style: t.titleLarge),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('kg')),
                  ButtonSegment(value: true, label: Text('lb')),
                ],
                selected: {lb},
                onSelectionChanged: (s) =>
                    ref.read(settingsProvider.notifier).update(settings.copyWith(useLb: s.first)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (lift == null)
            const Text(
              'No weights logged yet. During a dumbbell or kettlebell exercise, set the weight and reps for each set.',
            )
          else ...[
            DropdownButton<String>(
              value: lift,
              isExpanded: true,
              items: [for (final id in lifts) DropdownMenuItem(value: id, child: Text(exercisesById[id]?.name ?? id))],
              onChanged: (v) => setState(() => _lift = v),
            ),
            if (liftPoints.length < 2)
              Text('Heaviest so far: ${formatWeight(liftPoints.single.$2, lb: lb)}. Do it again to see a trend.')
            else
              LineChart(
                points: liftPoints,
                format: (kg) => formatWeight(kg, lb: lb),
                semantics:
                    'Heaviest set went from ${formatWeight(liftPoints.first.$2, lb: lb)} '
                    'to ${formatWeight(liftPoints.last.$2, lb: lb)}',
              ),
            TextButton(onPressed: () => context.push('/history/$lift'), child: const Text('See every set')),
          ],
          if (numbers) ...[
            const Divider(height: 32),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text('Body weight', style: t.titleLarge),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.add),
                  label: const Text('Log weight'),
                  onPressed: () => logBodyWeight(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (weights.isEmpty)
              const Text('Log your weight now and then (once a week is plenty) to see the trend.')
            else if (weights.length == 1)
              Text(
                'Logged ${formatWeight(weights.single.kg, lb: lb)} on ${DateFormat.MMMd().format(weights.single.date)}.',
              )
            else
              LineChart(
                points: [for (final w in weights) (w.date, w.kg)],
                format: (kg) => formatWeight(kg, lb: lb),
                semantics:
                    'Body weight went from ${formatWeight(weights.first.kg, lb: lb)} '
                    'to ${formatWeight(weights.last.kg, lb: lb)}',
              ),
            Text(
              'Weight goes up and down day to day with water and food. Look at the trend over weeks.',
              style: t.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks for today's body weight, saves it, and updates the profile so food targets use it.
Future<void> logBodyWeight(BuildContext context, WidgetRef ref) async {
  final lb = ref.read(settingsProvider).useLb;
  final c = TextEditingController();
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Your weight today'),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(suffixText: lb ? 'lb' : 'kg'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
      ],
    ),
  );
  final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
  if (n == null) return;
  final kg = lb ? n * kgPerLb : n;
  if (kg < 10 || kg > 400) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That doesn\'t look right. Not saved.')));
    }
    return;
  }
  await ref.read(weightLogProvider.notifier).add(WeightEntry(id: uuid.v4(), date: DateTime.now(), kg: kg));
  final p = ref.read(activeProfileProvider);
  if (p != null) await ref.read(profilesProvider.notifier).upsert(p.copyWith(weightKg: (kg * 10).round() / 10));
}
