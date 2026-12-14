part of 'workout_session_screen.dart';

// Small widgets used by the workout screen.

/// Weight used for the current set, with - and + buttons. Tapping the number lets you type it.
class _WeightRow extends StatelessWidget {
  const _WeightRow({required this.kg, required this.lb, required this.onChanged});
  final double? kg;
  final bool lb;
  final ValueChanged<double?> onChanged;

  double get _step => lb ? 2.5 * kgPerLb : 1;

  Future<void> _type(BuildContext context) async {
    final c = TextEditingController(text: kg == null ? '' : formatWeight(kg!, lb: lb).split(' ').first);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Weight used'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: lb ? 'lb' : 'kg', helperText: 'For one dumbbell or kettlebell'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    final n = double.tryParse(v.trim().replaceAll(',', '.'));
    if (n == null || n <= 0 || n > 500) return;
    onChanged(lb ? n * kgPerLb : n);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (kg == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.fitness_center),
          label: const Text('Add the weight you\'re using'),
          onPressed: () => _type(context),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Text('Weight', style: text.titleMedium),
          const Spacer(),
          IconButton.outlined(
            tooltip: 'Lighter',
            icon: const Icon(Icons.remove),
            onPressed: kg! - _step <= 0 ? null : () => onChanged(kg! - _step),
          ),
          TextButton(
            onPressed: () => _type(context),
            child: Text(formatWeight(kg!, lb: lb), style: text.titleLarge),
          ),
          IconButton.outlined(tooltip: 'Heavier', icon: const Icon(Icons.add), onPressed: () => onChanged(kg! + _step)),
        ],
      ),
    );
  }
}

/// Reps done in this set, with - and + buttons.
class _RepsRow extends StatelessWidget {
  const _RepsRow({required this.reps, required this.onChanged, this.label = 'Reps this set'});
  final String label;
  final int reps;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        const Spacer(),
        IconButton.outlined(
          tooltip: 'Fewer reps',
          icon: const Icon(Icons.remove),
          onPressed: reps <= 1 ? null : () => onChanged(reps - 1),
        ),
        SizedBox(
          width: 56,
          child: Text('$reps', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        ),
        IconButton.outlined(
          tooltip: 'More reps',
          icon: const Icon(Icons.add),
          onPressed: reps >= 200 ? null : () => onChanged(reps + 1),
        ),
      ],
    ),
  );
}

/// Shown during a warm-up or drop set, with a way to cancel it.
class _ExtraBanner extends StatelessWidget {
  const _ExtraBanner({required this.text, required this.onCancel});
  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onCancel, child: const Text('Skip this extra set')),
          ),
        ],
      ),
    ),
  );
}
