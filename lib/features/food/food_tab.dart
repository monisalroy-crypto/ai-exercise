import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/allergens.dart';
import '../../domain/micros.dart';
import 'nutrients_screen.dart';

import '../../domain/models.dart';
import '../../domain/nutrition.dart';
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
            if (targets.calories != null && profile != null && profile.age >= 18)
              Builder(
                builder: (context) {
                  final (eaten, budget) = weeklyCalories(entries, targets.calories!);
                  return Text(
                    'This week so far: $eaten of $budget kcal. A big day can be balanced by lighter ones.',
                    style: Theme.of(context).textTheme.bodySmall,
                  );
                },
              ),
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
            if (today.isNotEmpty && profile != null)
              Builder(
                builder: (context) {
                  final byMeal = proteinByMeal(today);
                  final aim = proteinPerMealFor(profile);
                  final training =
                      isToday && (ref.watch(planProvider)?.forWeekday(DateTime.now().weekday).main.isNotEmpty ?? false);
                  final low = [
                    for (final e in byMeal.entries)
                      if (e.key != 'Snack' && e.value > 0 && e.value < aim) e.key.toLowerCase(),
                  ];
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Protein by meal: ${byMeal.entries.map((e) => '${e.key} ${e.value.round()} g').join(' · ')}'
                      '${low.isEmpty ? '' : '. Try adding some protein to ${low.join(' and ')} (about $aim g a meal helps muscles).'}'
                      '${training ? ' Workout today: a meal with protein within a few hours after it helps.' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                },
              ),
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
            Builder(
              builder: (context) {
                final sodium = today.fold<double>(0, (s, e) => s + (e.micros['sodium'] ?? 0));
                final avoid = ref.watch(allergiesProvider);
                return Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.eco_outlined),
                        title: const Text('Vitamins, minerals and salt'),
                        subtitle: Text(
                          today.isEmpty
                              ? 'Log food to see them.'
                              : 'Salt so far: ${saltGramsFromSodium(sodium).toStringAsFixed(1)} g '
                                    '(guide: under ${saltGramsFromSodium(2300).toStringAsFixed(1)} g a day)',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => NutrientsScreen(day: day))),
                      ),
                      ListTile(
                        leading: const Icon(Icons.no_food_outlined),
                        title: const Text('Allergies and foods to avoid'),
                        subtitle: Text(avoid.isEmpty ? 'None set' : avoid.map(allergenLabel).join(', ')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.of(context)
                                .push(MaterialPageRoute<void>(builder: (_) => const AllergiesScreen())),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (targets.calories != null && profile != null && profile.age >= 18)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Learn my calorie target from my weight'),
                subtitle: Text(switch (ref.watch(adaptiveResultProvider)) {
                  final a? =>
                    ref.watch(adaptiveCaloriesProvider)
                        ? 'On: ${a.target} kcal a day.'
                        : 'Ready: it would suggest ${a.target} kcal a day. ${a.reason}',
                  null =>
                    'Needs 2 weeks of full days of food logging and 3 weigh-ins (Progress > Trends) over 2 weeks. '
                        'Until then the target is a formula estimate.',
                }),
                value: ref.watch(adaptiveCaloriesProvider),
                onChanged: (v) => ref.read(adaptiveCaloriesProvider.notifier).set(v),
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
          const _RecipesCard(),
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
            child: SingleChildScrollView(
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

/// Saved recipes: log a portion in one tap, or save today's foods as a new recipe.
class _RecipesCard extends ConsumerStatefulWidget {
  const _RecipesCard();

  @override
  ConsumerState<_RecipesCard> createState() => _RecipesCardState();
}

class _RecipesCardState extends ConsumerState<_RecipesCard> {
  String get _key => 'recipes:${ref.read(activeProfileProvider)?.id}';

  List<Recipe> _read() => [
    for (final r in (ref.read(storageProvider).read<List<dynamic>>(_key) ?? const []).whereType<Map>())
      ?Recipe.fromJson(r),
  ];

  Future<void> _write(List<Recipe> all) => ref.read(storageProvider).write(_key, [for (final r in all) r.toJson()]);

  Future<void> _create(List<FoodEntry> dayFoods) async {
    final picked = <String>{};
    final name = TextEditingController();
    var portions = 4.0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Save as a recipe'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Recipe name'),
                ),
                const SizedBox(height: 8),
                const Text('Tick the ingredients you logged for the whole pot or tray:'),
                for (final e in dayFoods)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.name),
                    subtitle: Text('${e.calories} kcal'),
                    value: picked.contains(e.id),
                    onChanged: (v) => set(() => v == true ? picked.add(e.id) : picked.remove(e.id)),
                  ),
                Text('It makes ${portions.round()} portions'),
                Slider(
                  value: portions,
                  min: 1,
                  max: 12,
                  divisions: 11,
                  label: '${portions.round()}',
                  onChanged: (v) => set(() => portions = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    final parts = dayFoods.where((e) => picked.contains(e.id)).toList();
    if (ok != true || parts.isEmpty || name.text.trim().isEmpty) return;
    await _write([..._read(), Recipe.fromEntries(name.text.trim(), portions.round(), parts)]);
    if (!mounted) return;
    final remove = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recipe saved'),
        content: const Text('Remove those ingredients from today\'s log, so you only log the portion you ate?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep them')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (remove == true) {
      for (final e in parts) {
        await ref.read(foodProvider.notifier).remove(e.id);
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final recipes = _read();
    final day = ref.watch(foodDayProvider);
    final dayFoods = ref.watch(foodProvider).where((e) => sameDay(e.date, day)).toList();
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.menu_book_outlined),
        title: const Text('My recipes'),
        subtitle: Text(
          recipes.isEmpty ? 'Save home cooking once, log a portion in one tap' : '${recipes.length} saved',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
        children: [
          for (final (i, r) in recipes.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.name),
              subtitle: Text(
                '${(r.total.calories / r.portions).round()} kcal and '
                '${(r.total.proteinG / r.portions).round()} g protein a portion',
              ),
              onTap: () async {
                final meal = await showDialog<String>(
                  context: context,
                  builder: (ctx) => SimpleDialog(
                    title: Text('Log a portion of ${r.name}'),
                    children: [
                      for (final m in const ['Breakfast', 'Lunch', 'Dinner', 'Snack'])
                        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, m), child: Text(m)),
                    ],
                  ),
                );
                if (meal == null) return;
                await ref
                    .read(foodProvider.notifier)
                    .add(r.portion(id: uuid.v4(), date: foodTimeFor(ref.read(foodDayProvider), meal), meal: meal));
              },
              trailing: IconButton(
                tooltip: 'Delete ${r.name}',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await _write(_read()..removeAt(i));
                  setState(() {});
                },
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Save foods from this day as a recipe'),
              onPressed: dayFoods.isEmpty ? null : () => _create(dayFoods),
            ),
          ),
        ],
      ),
    );
  }
}
