import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';

/// Food for children (under 13): a colour game and water cups. No calories,
/// no weights, and only today is kept, so there is no food history.
class KidFoodTab extends ConsumerStatefulWidget {
  const KidFoodTab({super.key, this.adult = false});

  /// Adult "no numbers" version: a balanced plate instead of a rainbow game.
  final bool adult;

  @override
  ConsumerState<KidFoodTab> createState() => _KidFoodTabState();
}

const _plate = [
  ('Vegetables or fruit', 'about half your plate', Color(0xFF81C784)),
  ('Protein', 'fish, eggs, beans, chicken, tofu, yoghurt', Color(0xFFE57373)),
  ('Wholegrains or starch', 'about a quarter: rice, bread, potatoes, oats', Color(0xFFFFB74D)),
  ('Healthy fats', 'nuts, olive oil, avocado, seeds', Color(0xFF9575CD)),
  ('Ate when hungry', 'and stopped when comfortable', Color(0xFFBCAAA4)),
];

const _colours = [
  ('Red', 'strawberries, tomatoes, apples', Color(0xFFE57373)),
  ('Orange and yellow', 'carrots, bananas, sweetcorn', Color(0xFFFFB74D)),
  ('Green', 'peas, broccoli, cucumber', Color(0xFF81C784)),
  ('Blue and purple', 'blueberries, grapes, plums', Color(0xFF9575CD)),
  ('White and brown', 'beans, wholegrain bread, cauliflower', Color(0xFFBCAAA4)),
];

class _KidFoodTabState extends ConsumerState<KidFoodTab> {
  String get _key {
    return 'kidfood:${ref.read(activeProfileProvider)?.id}';
  }

  String get _today {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Map<String, dynamic> _load() {
    final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key);
    if (raw == null || raw['day'] != _today) return {'day': _today, 'colours': <String>[], 'water': 0};
    return {'day': raw['day'], 'colours': List<String>.from(raw['colours'] as List), 'water': raw['water'] as int};
  }

  Future<void> _save(Map<String, dynamic> d) async {
    await ref.read(storageProvider).write(_key, d);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(activeProfileProvider);
    final d = _load();
    final picked = d['colours'] as List<String>;
    final water = d['water'] as int;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(widget.adult ? 'Balanced plate' : 'Eat the rainbow', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          widget.adult
              ? 'Tick what you had today. No numbers, just a gentle guide.'
              : 'Tap each colour you ate today. Can you get all five?',
          style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final (name, examples, colour) in widget.adult ? _plate : _colours)
          Card(
            child: CheckboxListTile(
              value: picked.contains(name),
              secondary: CircleAvatar(backgroundColor: colour),
              title: Text(name, style: text.titleMedium),
              subtitle: Text(examples),
              onChanged: (v) {
                final next = [...picked];
                v == true ? next.add(name) : next.remove(name);
                _save({...d, 'colours': next});
              },
            ),
          ),
        if (!widget.adult && picked.length == _colours.length)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Full rainbow! Amazing!', style: text.titleLarge?.copyWith(color: scheme.primary)),
          ),
        const SizedBox(height: 20),
        Text(widget.adult ? 'Water' : 'Water cups', style: text.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          children: [
            for (var i = 0; i < 6; i++)
              IconButton(
                iconSize: 40,
                tooltip: 'Cup ${i + 1}',
                icon: Icon(
                  i < water ? Icons.local_drink : Icons.local_drink_outlined,
                  color: i < water ? scheme.primary : scheme.outline,
                ),
                onPressed: () => _save({...d, 'water': i < water ? i : i + 1}),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('This resets every day. Nothing is counted or kept.', style: text.bodySmall),
      ],
    );
  }
}
