import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';
import 'food_picker.dart';
import 'kid_food_tab.dart';

class FoodTab extends ConsumerWidget {
  const FoodTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targets = ref.watch(nutritionTargetsProvider);
    final entries = ref.watch(foodProvider);
    final day = ref.watch(foodDayProvider);
    final isToday = sameDay(day, DateTime.now());
    final today = entries.where((e) => sameDay(e.date, day)).toList()..sort((a, b) => a.date.compareTo(b.date));
    final week = averageLogged(dailyFood(entries, days: 7));
    final cals = today.fold<int>(0, (s, e) => s + e.calories);
    final protein = today.fold<double>(0, (s, e) => s + e.proteinG);
    final carbs = today.fold<double>(0, (s, e) => s + e.carbsG);
    final fat = today.fold<double>(0, (s, e) => s + e.fatG);
    final fibre = today.fold<double>(0, (s, e) => s + e.fibreG);
    final sugar = today.fold<double>(0, (s, e) => s + e.sugarG);
    final profile = ref.watch(activeProfileProvider);
    if (profile != null && profile.noNumbers) return const KidFoodTab(adult: true);
    final settings = ref.watch(settingsProvider);
    final full = settings.fullMacros;
    final water = ref.watch(waterProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(isToday ? 'Add food' : 'Add food to ${DateFormat.MMMd().format(day)}'),
        onPressed: () => _addFood(context, ref),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _DayPicker(day: day),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.restaurant_menu),
              title: const Text('Meal plan and shopping list'),
              subtitle: const Text('A week of simple Indian meals that fit your targets'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/meal-plan'),
            ),
          ),
          if (targets != null) ...[
            if (targets.calories != null)
              _Meter(label: 'Calories', value: cals.toDouble(), target: targets.calories!.toDouble(), unit: 'kcal'),
            if (!full)
              _Meter(label: 'Protein', value: protein, target: targets.proteinG.toDouble(), unit: 'g')
            else ...[
              Row(
                spacing: 8,
                children: [
                  Expanded(child: _Macro('Protein', protein, targets.proteinG)),
                  Expanded(child: _Macro('Carbs', carbs, targets.carbsG)),
                  Expanded(child: _Macro('Fat', fat, targets.fatG)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                spacing: 8,
                children: [
                  Expanded(child: _Macro('Fibre', fibre, targets.fibreG)),
                  Expanded(child: _Macro('Sugar', sugar, null)),
                  const Expanded(child: SizedBox()),
                ],
              ),
            ],
            const SizedBox(height: 8),
            if (isToday) ...[
              Text('Water today', style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                children: [
                  for (var i = 0; i < 8; i++)
                    IconButton(
                      tooltip: 'Glass ${i + 1}',
                      iconSize: 32,
                      icon: Icon(
                        i < water ? Icons.local_drink : Icons.local_drink_outlined,
                        color: i < water
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outline,
                      ),
                      onPressed: () => ref.read(waterProvider.notifier).set(i < water ? i : i + 1),
                    ),
                ],
              ),
            ],
            Card(
              child: ListTile(
                leading: const Icon(Icons.insights_outlined),
                title: const Text('Last 7 days'),
                subtitle: Text(
                  week.days == 0
                      ? 'Nothing logged yet. Your daily averages will show here.'
                      : 'Average ${week.kcal} kcal and ${week.protein} g protein a day, '
                            'over ${week.days} ${week.days == 1 ? 'day' : 'days'} logged',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/trends'),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show carbs, fat, fibre and sugar'),
              subtitle: const Text('Adds carbs, fat, fibre and sugar.'),
              value: full,
              onChanged: (v) => ref.read(settingsProvider.notifier).update(settings.copyWith(fullMacros: v)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(targets.note, style: Theme.of(context).textTheme.bodySmall),
            ),
            if (profile != null && profile.age >= 18 && profile.goal == Goal.loseWeight)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Life happened'),
                subtitle: const Text('Unwell, pregnant or breastfeeding? Pause weight loss and eat to maintain.'),
                value: profile.pauseDeficit,
                onChanged: (v) => ref.read(profilesProvider.notifier).upsert(profile.copyWith(pauseDeficit: v)),
              ),
          ],
          const Divider(),
          if (today.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Nothing logged on this day yet.')),
            ),
          for (final e in today)
            Dismissible(
              key: ValueKey(e.id),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                color: Theme.of(context).colorScheme.errorContainer,
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) => ref.read(foodProvider.notifier).remove(e.id),
              child: ListTile(
                title: Text(e.name),
                subtitle: Text(
                  full
                      ? '${e.meal} · P ${e.proteinG.toStringAsFixed(0)} g · C ${e.carbsG.toStringAsFixed(0)} g · '
                            'F ${e.fatG.toStringAsFixed(0)} g'
                      : '${e.meal} · ${e.proteinG.toStringAsFixed(0)} g protein',
                ),
                trailing: Text('${e.calories} kcal'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addFood(BuildContext context, WidgetRef ref) async {
    if (!await pickLibraryFood(context, ref) || !context.mounted) return;
    final name = TextEditingController();
    final cals = TextEditingController();
    final protein = TextEditingController();
    final carbs = TextEditingController();
    final fat = TextEditingController();
    final fibre = TextEditingController();
    final sugar = TextEditingController();
    var meal = 'Breakfast';
    final full = ref.read(settingsProvider).fullMacros;
    final formKey = GlobalKey<FormState>();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text('Add food', style: Theme.of(ctx).textTheme.titleLarge),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Breakfast', label: Text('Breakfast')),
                    ButtonSegment(value: 'Lunch', label: Text('Lunch')),
                    ButtonSegment(value: 'Dinner', label: Text('Dinner')),
                    ButtonSegment(value: 'Snack', label: Text('Snack')),
                  ],
                  selected: {meal},
                  onSelectionChanged: (s) => setState(() => meal = s.first),
                ),
                TextFormField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'What did you eat?'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a food' : null,
                ),
                TextFormField(
                  controller: cals,
                  decoration: const InputDecoration(labelText: 'Calories (kcal)'),
                  keyboardType: TextInputType.number,
                  validator: (v) => int.tryParse(v ?? '') == null ? 'Enter a number' : null,
                ),
                Text('Optional: grams from the food label', style: Theme.of(ctx).textTheme.bodyMedium),
                if (!full) _gramsField(protein, 'Protein'),
                if (full)
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(child: _gramsField(protein, 'Protein')),
                      Expanded(child: _gramsField(carbs, 'Carbs')),
                      Expanded(child: _gramsField(fat, 'Fat')),
                    ],
                  ),
                if (full)
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(child: _gramsField(fibre, 'Fibre')),
                      Expanded(child: _gramsField(sugar, 'Sugar')),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                    },
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) {
      await ref
          .read(foodProvider.notifier)
          .add(
            FoodEntry(
              id: uuid.v4(),
              date: foodTimeFor(ref.read(foodDayProvider), meal),
              name: name.text.trim(),
              calories: int.parse(cals.text),
              proteinG: double.tryParse(protein.text) ?? 0,
              carbsG: double.tryParse(carbs.text) ?? 0,
              fatG: double.tryParse(fat.text) ?? 0,
              fibreG: double.tryParse(fibre.text) ?? 0,
              sugarG: double.tryParse(sugar.text) ?? 0,
              meal: meal,
            ),
          );
    }
  }
}

/// "< Today >" with arrows to look back at earlier days; tap the date to pick one.
class _DayPicker extends ConsumerWidget {
  const _DayPicker({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = dayOf(DateTime.now());
    final diff = today.difference(day).inDays;
    final label = diff == 0
        ? 'Today'
        : diff == 1
        ? 'Yesterday'
        : DateFormat('EEE d MMM').format(day);
    final n = ref.read(foodDayProvider.notifier);
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous day',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => n.show(DateTime(day.year, day.month, day.day - 1)),
        ),
        Expanded(
          child: TextButton.icon(
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(label, style: Theme.of(context).textTheme.titleMedium),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: DateTime(today.year - 2),
                lastDate: today,
              );
              if (picked != null) n.show(picked);
            },
          ),
        ),
        IconButton(
          tooltip: 'Next day',
          icon: const Icon(Icons.chevron_right),
          onPressed: diff == 0 ? null : () => n.show(DateTime(day.year, day.month, day.day + 1)),
        ),
      ],
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.value, required this.target, required this.unit});
  final String label;
  final double value;
  final double target;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final pct = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label: ${value.round()} of ${target.round()} $unit', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: pct, minHeight: 10, borderRadius: BorderRadius.circular(5)),
        ],
      ),
    );
  }
}

Widget _gramsField(TextEditingController c, String label) => TextFormField(
  controller: c,
  decoration: InputDecoration(labelText: label, suffixText: 'g'),
  keyboardType: const TextInputType.numberWithOptions(decimal: true),
);

/// One macro: grams eaten today, against a target when there is one.
class _Macro extends StatelessWidget {
  const _Macro(this.label, this.value, this.target);
  final String label;
  final double value;
  final int? target;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
          Text('${value.round()} g', style: text.titleLarge),
          if (target != null) ...[
            Text('of $target g', style: text.bodySmall),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: target! <= 0 ? 0 : (value / target!).clamp(0.0, 1.0),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ],
        ],
      ),
    );
  }
}
