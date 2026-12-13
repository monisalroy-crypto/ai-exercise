import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/food_library.dart';
import '../../domain/meal_plan.dart';
import '../../domain/micros.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

/// A week of simple home-style meals from the cuisines you like, near your
/// targets, with a shopping list. Suggestions only: swap anything you like.
class MealPlanScreen extends ConsumerStatefulWidget {
  const MealPlanScreen({super.key});

  @override
  ConsumerState<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends ConsumerState<MealPlanScreen> {
  int _day = 0;

  @override
  void initState() {
    super.initState();
    if (!worldFoodsLoaded) loadWorldFoods().then((_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final targets = ref.watch(nutritionTargetsProvider);
    final diet = ref.watch(dietProvider);
    final text = Theme.of(context).textTheme;
    if (profile == null || targets == null) return const SizedBox.shrink();
    final showNumbers = !profile.noNumbers;

    if (diet == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meal plan')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('What do you eat?', style: text.titleLarge),
            const SizedBox(height: 12),
            for (final d in Diet.values)
              Card(
                child: ListTile(
                  title: Text(dietLabel(d)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => ref.read(dietProvider.notifier).set(d),
                ),
              ),
          ],
        ),
      );
    }

    if (!worldFoodsLoaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meal plan')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final cuisines = ref.watch(cuisinesProvider);
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final plan = weekPlan(
      start: monday,
      calories: targets.calories ?? 2000,
      proteinG: targets.proteinG,
      diet: diet,
      cuisines: cuisines,
      avoid: ref.watch(allergiesProvider),
    );
    if (plan.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meal plan')),
        body: const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'No ready-made meals fit your diet, cuisines and allergies together. Try adding a cuisine, or '
            'log your own meals and save them as recipes.',
          ),
        ),
      );
    }
    final day = plan[_day];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meal plan'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.shopping_basket_outlined),
            label: const Text('Shopping list'),
            onPressed: () => _shopping(context, plan),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (var i = 0; i < 7; i++)
                  ChoiceChip(
                    label: Text(DateFormat.E().format(plan[i].date)),
                    selected: _day == i,
                    onSelected: (_) => setState(() => _day = i),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('Cuisines you like', style: text.labelLarge),
          Wrap(
            spacing: 8,
            children: [
              for (final c in Cuisine.values)
                FilterChip(
                  label: Text(cuisineLabel(c)),
                  selected: cuisines.isEmpty || cuisines.contains(c),
                  onSelected: (_) => ref.read(cuisinesProvider.notifier).toggle(c),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (showNumbers)
            Text(
              'About ${day.kcal} kcal and ${day.protein.round()} g protein'
              '${targets.calories == null ? '' : ' (your targets: ${targets.calories} kcal, ${targets.proteinG} g)'}',
              style: text.titleMedium,
            ),
          for (final m in day.meals)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(m.name, style: text.titleMedium)),
                        if (showNumbers) Text('${m.kcal} kcal'),
                      ],
                    ),
                    for (final it in m.items) Text('•  ${it.label}'),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.add_task),
                        label: const Text('I ate this'),
                        onPressed: () => _log(m),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text('Eating style: ${dietLabel(diet)}')),
              TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  isScrollControlled: true,
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final d in Diet.values)
                            ListTile(
                              title: Text(dietLabel(d)),
                              onTap: () {
                                ref.read(dietProvider.notifier).set(d);
                                Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: const Text('Change'),
              ),
            ],
          ),
          Text(
            'Suggestions to make eating well easier, not a prescription. Portions are estimates from the food list; '
            'swap dishes freely. If you have diabetes, kidney disease or are pregnant, check with your doctor or dietitian.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _log(PlannedMeal m) async {
    for (final it in m.items) {
      await ref
          .read(foodProvider.notifier)
          .add(
            FoodEntry(
              id: uuid.v4(),
              date: DateTime.now(),
              name: it.label,
              calories: it.kcal,
              proteinG: (it.protein * 10).round() / 10,
              carbsG: (it.food.carbsG * it.servings * 10).round() / 10,
              fatG: (it.food.fatG * it.servings * 10).round() / 10,
              fibreG: ((it.food.fibreG ?? 0) * it.servings * 10).round() / 10,
              sugarG: ((it.food.sugarG ?? 0) * it.servings * 10).round() / 10,
              meal: m.name,
              micros: {for (final e in microsPerServing(it.food).entries) e.key: e.value * it.servings},
            ),
          );
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${m.name} added to today\'s food.')));
    }
  }

  Future<void> _shopping(BuildContext context, List<DayMeals> plan) async {
    final list = groceryList(plan);
    final have = <String>{};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          builder: (ctx, scroll) => ListView(
            controller: scroll,
            children: [
              ListTile(
                title: Text('Shopping list for the week', style: Theme.of(ctx).textTheme.titleLarge),
                subtitle: const Text('Main ingredients only. Tick what you already have.'),
                trailing: IconButton(
                  tooltip: 'Share list',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => SharePlus.instance.share(
                    ShareParams(
                      text: 'Shopping list\n${list.keys.where((k) => !have.contains(k)).map((k) => '- $k').join('\n')}',
                    ),
                  ),
                ),
              ),
              for (final e in list.entries)
                CheckboxListTile(
                  value: have.contains(e.key),
                  title: Text(e.key),
                  subtitle: Text('For ${e.value.join(', ')}'),
                  onChanged: (v) => setState(() => v == true ? have.add(e.key) : have.remove(e.key)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
