import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/allergens.dart';
import '../../domain/micros.dart';
import '../../state/providers.dart';

/// Salt, saturated fat, vitamins and minerals for one day, against a rough daily guide.
class NutrientsScreen extends ConsumerWidget {
  const NutrientsScreen({super.key, required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(foodProvider).where((e) => sameDay(e.date, day)).toList();
    final totals = microTotals(entries.map((e) => e.micros));
    final text = Theme.of(context).textTheme;
    final withData = entries.where((e) => e.micros.isNotEmpty).length;
    return Scaffold(
      appBar: AppBar(title: Text('Vitamins, minerals and salt · ${DateFormat.MMMd().format(day)}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            entries.isEmpty
                ? 'Nothing logged on this day yet.'
                : '$withData of ${entries.length} foods have this information. Foods you typed in yourself, and '
                      'some recipes, don\'t, so real totals are often higher.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 8),
          for (final n in nutrients)
            Builder(
              builder: (context) {
                final v = totals.totals[n.key] ?? 0;
                final share = totals.share(n);
                final over = n.limit && share > 1;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(n.key == 'sodium' ? 'Salt' : n.label),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      LinearProgressIndicator(value: share.clamp(0, 1).toDouble()),
                      Text(
                        n.key == 'sodium'
                            ? '${saltGramsFromSodium(v).toStringAsFixed(1)} g salt (${microAmount(v, 'mg')} sodium). '
                                  'Keep under ${saltGramsFromSodium(n.daily).toStringAsFixed(1)} g a day'
                                  '${over ? ': over today' : ''}.'
                            : '${microAmount(v, n.unit)} · ${(share * 100).round()}% of a day\'s guide'
                                  '${n.limit ? ' (keep under)' : ''}'
                                  '${totals.partial(n) ? ' · missing for many foods' : ''}',
                      ),
                    ],
                  ),
                  trailing: over
                      ? Tooltip(
                          message: 'Over the guide',
                          child: Icon(Icons.info_outline, color: Theme.of(context).colorScheme.error),
                        )
                      : null,
                );
              },
            ),
          const SizedBox(height: 8),
          Text(
            'Guides are US Daily Values for adults and children 4 and over. Needs differ with age, pregnancy and '
            'health, so ask a doctor or dietitian before taking supplements. Sources: USDA (public domain), '
            'Indian Food Composition Tables 2017, Open Food Facts for scanned packets.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Allergens to avoid: flags foods and keeps them out of meal plans.
class AllergiesScreen extends ConsumerWidget {
  const AllergiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(allergiesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Allergies and foods to avoid')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Tick what you avoid. Foods that may contain it get a warning, and meal plans leave them out.'),
          const SizedBox(height: 12),
          for (final a in Allergen.values)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: picked.contains(a),
              title: Text(allergenLabel(a)),
              onChanged: (_) => ref.read(allergiesProvider.notifier).toggle(a),
            ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: const Padding(padding: EdgeInsets.all(16), child: Text(allergyNote)),
          ),
        ],
      ),
    );
  }
}
