import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/rotation.dart';
import '../../domain/week_changes.dart';
import '../../state/providers.dart';
import '../onboarding/labels.dart';

const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// "Move a workout" and "Where I train" buttons on Today.
class WeekToolsRow extends ConsumerWidget {
  const WeekToolsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moved = ref.watch(weekMovesProvider).isNotEmpty;
    final setups = ref.watch(equipmentSetupsProvider);
    final eq = ref.watch(activeProfileProvider)?.equipment ?? const {};
    final current = setups.where((s) => setEquals(s.equipment, eq)).firstOrNull;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.event_repeat_outlined),
            label: Text(moved ? 'Week changed' : 'Move a workout'),
            onPressed: () => showMoveWorkout(context),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.place_outlined),
            label: Text(current == null ? 'Where I train' : 'Training at: ${current.name}'),
            onPressed: () => showEquipmentSetups(context),
          ),
        ],
      ),
    );
  }
}

/// Shown in the first week of a new 4-week block: suggests a short re-check to see progress.
class BlockCheckCard extends ConsumerWidget {
  const BlockCheckCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(workoutLogProvider);
    if (!blockCheckDue(logs, DateTime.now())) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(Icons.flag_outlined, color: scheme.onSecondaryContainer),
        title: Text('New 4-week block', style: TextStyle(color: scheme.onSecondaryContainer)),
        subtitle: Text(
          'A good week for a quick check to see how far you have come.',
          style: TextStyle(color: scheme.onSecondaryContainer),
        ),
        trailing: Icon(Icons.chevron_right, color: scheme.onSecondaryContainer),
        onTap: () => context.push('/fitness-check'),
      ),
    );
  }
}

Future<void> showMoveWorkout(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) => const _MoveSheet(),
);

class _MoveSheet extends ConsumerStatefulWidget {
  const _MoveSheet();
  @override
  ConsumerState<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends ConsumerState<_MoveSheet> {
  int? _from;

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(planProvider);
    final moves = ref.watch(weekMovesProvider);
    final now = DateTime.now();
    final text = Theme.of(context).textTheme;
    if (plan == null) return const SizedBox.shrink();
    final workouts = [
      for (final d in plan.days)
        if (d.type == DayType.workout && d.weekday >= now.weekday) d,
    ];
    final targets = _from == null ? const <int>[] : moveTargets(plan, _from!, now);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Move a workout this week', style: text.titleLarge),
            const SizedBox(height: 4),
            const Text('Only this week changes. Next week goes back to your usual days.'),
            const SizedBox(height: 12),
            if (workouts.isEmpty)
              const Text('No workouts left to move this week.')
            else if (_from == null) ...[
              Text('Which workout?', style: text.titleMedium),
              for (final d in workouts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_dayNames[d.weekday - 1]),
                  subtitle: Text(d.title),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => _from = d.weekday),
                ),
            ] else ...[
              Text('Move ${_dayNames[_from! - 1]}\'s workout to:', style: text.titleMedium),
              if (targets.isEmpty) const Text('No free day left this week. Try a shorter session instead.'),
              for (final wd in targets)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(wd == now.weekday ? 'Today (${_dayNames[wd - 1]})' : _dayNames[wd - 1]),
                  subtitle:
                      (plan.days.any((d) => d.weekday == wd - 1 && d.type == DayType.workout) ||
                          plan.days.any((d) => d.weekday == wd + 1 && d.type == DayType.workout))
                      ? const Text('Next to another workout day, so go a little easier')
                      : null,
                  onTap: () async {
                    final from = _from!;
                    await ref.read(weekMovesProvider.notifier).move(from, wd);
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              TextButton(onPressed: () => setState(() => _from = null), child: const Text('Back')),
            ],
            if (moves.isNotEmpty) ...[
              const Divider(height: 24),
              TextButton.icon(
                icon: const Icon(Icons.undo),
                label: const Text('Put this week back to normal'),
                onPressed: () async {
                  await ref.read(weekMovesProvider.notifier).undo();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showEquipmentSetups(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) => const _SetupsSheet(),
);

class _SetupsSheet extends ConsumerStatefulWidget {
  const _SetupsSheet();
  @override
  ConsumerState<_SetupsSheet> createState() => _SetupsSheetState();
}

class _SetupsSheetState extends ConsumerState<_SetupsSheet> {
  bool _adding = false;
  final _name = TextEditingController();
  Set<Equipment> _picked = {};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final setups = ref.watch(equipmentSetupsProvider);
    final text = Theme.of(context).textTheme;
    if (profile == null) return const SizedBox.shrink();
    String describe(Set<Equipment> eq) {
      final names = [for (final e in eq.where((e) => e != Equipment.none)) equipmentLabel(e)];
      return names.isEmpty ? 'No equipment' : names.join(', ');
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Where I train', style: text.titleLarge),
            const SizedBox(height: 4),
            const Text('Save the equipment you have in each place, then pick one and your plan uses only that.'),
            const SizedBox(height: 8),
            Text('Now: ${describe(profile.equipment)}', style: text.bodyMedium),
            const SizedBox(height: 8),
            for (final s in setups)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  setEquals(s.equipment, profile.equipment) ? Icons.radio_button_checked : Icons.radio_button_off,
                ),
                title: Text(s.name),
                subtitle: Text(describe(s.equipment)),
                trailing: IconButton(
                  tooltip: 'Delete ${s.name}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => ref.read(equipmentSetupsProvider.notifier).remove(s.name),
                ),
                onTap: () async {
                  await ref.read(profilesProvider.notifier).upsert(profile.copyWith(equipment: s.equipment));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            if (!_adding && setups.length < maxEquipmentSetups)
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add a place, like Home, Gym or Hotel'),
                onPressed: () => setState(() {
                  _adding = true;
                  _picked = {...profile.equipment}..remove(Equipment.none);
                }),
              ),
            if (_adding) ...[
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name of the place'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text('Equipment there', style: text.titleSmall),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in Equipment.values.where((e) => e != Equipment.none))
                    FilterChip(
                      label: Text(equipmentLabel(e)),
                      selected: _picked.contains(e),
                      onSelected: (on) => setState(() => on ? _picked.add(e) : _picked.remove(e)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _name.text.trim().isEmpty
                    ? null
                    : () async {
                        final eq = _picked.isEmpty ? {Equipment.none} : {..._picked};
                        await ref.read(equipmentSetupsProvider.notifier).save(EquipmentSetup(_name.text.trim(), eq));
                        setState(() {
                          _adding = false;
                          _name.clear();
                        });
                      },
                child: const Text('Save place'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
