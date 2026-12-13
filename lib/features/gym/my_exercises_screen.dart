import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/gym.dart';
import '../../domain/models.dart';
import '../../domain/plan_builder.dart' show suitsPerson;
import '../../state/providers.dart';
import '../onboarding/labels.dart';

/// The person's own exercises: make, change, delete, and start a workout with some of them.
class MyExercisesScreen extends ConsumerStatefulWidget {
  const MyExercisesScreen({super.key});

  @override
  ConsumerState<MyExercisesScreen> createState() => _MyExercisesScreenState();
}

class _MyExercisesScreenState extends ConsumerState<MyExercisesScreen> {
  final _picked = <String>{};

  Future<void> _start() async {
    final ids = [
      for (final m in ref.read(myExercisesProvider))
        if (_picked.contains(m.id)) m.id,
    ];
    await saveFavourite(ref, Favourite('My exercises', ids));
    if (!mounted) return;
    context.push('/workout?fav=${readFavourites(ref).length - 1}');
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myExercisesProvider);
    final p = ref.watch(activeProfileProvider);
    final suits = p == null ? null : suitsPerson(p);
    final text = Theme.of(context).textTheme;
    final kid = p != null && p.age < 13;
    return Scaffold(
      appBar: AppBar(title: const Text('My exercises')),
      floatingActionButton: kid
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Make an exercise'),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MyExerciseEditor())),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (kid)
            const Text('Making your own exercises is for ages 13 and up. Try the ones in the library!')
          else if (mine.isEmpty)
            const Text(
              'Add a move the app doesn\'t have, like a machine at your gym. It goes through the same safety '
              'checks as the app\'s own moves, using your answers.',
            )
          else ...[
            Text('Tick the ones you want, then start.', style: text.bodyLarge),
            for (final m in mine)
              Builder(
                builder: (context) {
                  final e = m.toExercise();
                  final ok = suits?.call(e) ?? true;
                  return CheckboxListTile(
                    value: _picked.contains(m.id),
                    onChanged: ok ? (v) => setState(() => v == true ? _picked.add(m.id) : _picked.remove(m.id)) : null,
                    title: Text(m.name),
                    subtitle: Text(
                      [
                        e.dose,
                        categoryLabel(m.category),
                        if (m.equipment != Equipment.none) equipmentLabel(m.equipment),
                        if (!ok) 'Doesn\'t suit your safety answers right now',
                      ].join(' · '),
                    ),
                    secondary: IconButton(
                      tooltip: 'Change ${m.name}',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () =>
                          Navigator.of(context)
                              .push(MaterialPageRoute<void>(builder: (_) => MyExerciseEditor(existing: m))),
                    ),
                  );
                },
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(_picked.isEmpty ? 'Tick exercises to start' : 'Start with ${_picked.length}'),
              onPressed: _picked.isEmpty ? null : _start,
            ),
          ],
        ],
      ),
    );
  }
}

/// Make or change one of the person's own exercises.
class MyExerciseEditor extends ConsumerStatefulWidget {
  const MyExerciseEditor({super.key, this.existing});
  final MyExercise? existing;

  @override
  ConsumerState<MyExerciseEditor> createState() => _MyExerciseEditorState();
}

class _MyExerciseEditorState extends ConsumerState<MyExerciseEditor> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _steps = TextEditingController(text: widget.existing?.steps.join('\n') ?? '');
  late ExerciseCategory _category = widget.existing?.category ?? ExerciseCategory.strength;
  late bool _timed = widget.existing != null && widget.existing!.reps == null;
  late int _sets = widget.existing?.sets ?? 3;
  late int _amount = widget.existing?.reps ?? widget.existing?.seconds ?? 10;
  late Equipment _equipment = widget.existing?.equipment ?? Equipment.none;
  late bool _seated = widget.existing?.seated ?? false;
  late int _level = widget.existing?.level ?? 2;
  late int _rest = widget.existing?.restSeconds ?? 60;
  late final Set<Trait> _traits = {...?widget.existing?.traits};
  late final Set<BodyArea> _areas = {...?widget.existing?.areas};

  /// Plain questions that set the safety traits.
  static const _questions = <(Trait, String)>[
    (Trait.highImpact, 'Jumping or hopping'),
    (Trait.deepKneeBend, 'Deep knee bend (like a low squat)'),
    (Trait.kneeLoad, 'A lot of weight on the knees'),
    (Trait.overhead, 'Arms or weight above your head'),
    (Trait.spinalFlexion, 'Rounding or curling the back'),
    (Trait.spinalExtension, 'Arching the back'),
    (Trait.wristLoad, 'Weight on your hands or wrists'),
    (Trait.floorWork, 'Getting down on the floor'),
    (Trait.lyingOnBack, 'Lying on your back'),
    (Trait.lyingOnFront, 'Lying on your front'),
    (Trait.balanceChallenge, 'Standing on one leg or balancing'),
    (Trait.breathHoldRisk, 'Very heavy, makes you hold your breath'),
  ];

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Give it a name first.')));
      return;
    }
    final m = MyExercise(
      id: widget.existing?.id ?? '$myExercisePrefix${uuid.v4()}',
      name: name,
      category: _category,
      steps: [
        for (final l in _steps.text.split('\n'))
          if (l.trim().isNotEmpty) l.trim(),
      ],
      sets: _sets,
      reps: _timed ? null : _amount,
      seconds: _timed ? _amount : null,
      equipment: _equipment,
      seated: _seated,
      traits: {..._traits, if (_level == 3) Trait.highIntensity},
      areas: _category == ExerciseCategory.physio ? _areas : const {},
      level: _level,
      restSeconds: _rest,
    );
    await ref.read(myExercisesProvider.notifier).upsert(m);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final m = widget.existing!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${m.name}?'),
        content: const Text('It goes from your exercises. Past workouts keep their record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(myExercisesProvider.notifier).remove(m.id);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _stepper(String label, int value, int min, int max, int step, ValueChanged<int> onChanged) => Row(
    children: [
      Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
      IconButton.outlined(
        tooltip: 'Less',
        icon: const Icon(Icons.remove),
        onPressed: value - step < min ? null : () => onChanged(value - step),
      ),
      SizedBox(width: 56, child: Text('$value', textAlign: TextAlign.center)),
      IconButton.outlined(
        tooltip: 'More',
        icon: const Icon(Icons.add),
        onPressed: value + step > max ? null : () => onChanged(value + step),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Make an exercise' : 'Change exercise'),
        actions: [
          if (widget.existing != null)
            IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name', hintText: 'For example: Leg press machine'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _steps,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'How to do it (one step per line, optional)'),
          ),
          const SizedBox(height: 16),
          Text('Type', style: text.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final c in ExerciseCategory.values)
                ChoiceChip(
                  label: Text(categoryLabel(c)),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Count reps')),
              ButtonSegment(value: true, label: Text('Time it')),
            ],
            selected: {_timed},
            onSelectionChanged: (v) => setState(() {
              _timed = v.first;
              _amount = _timed ? 30 : 10;
            }),
          ),
          const SizedBox(height: 8),
          _stepper('Sets', _sets, 1, 10, 1, (v) => setState(() => _sets = v)),
          _stepper(
            _timed ? 'Seconds' : 'Reps',
            _amount,
            _timed ? 5 : 1,
            _timed ? 600 : 100,
            _timed ? 5 : 1,
            (v) => setState(() => _amount = v),
          ),
          _stepper('Rest between sets (seconds)', _rest, 15, 300, 15, (v) => setState(() => _rest = v)),
          const SizedBox(height: 16),
          Text('How hard', style: text.titleMedium),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('Gentle')),
              ButtonSegment(value: 2, label: Text('Moderate')),
              ButtonSegment(value: 3, label: Text('Hard')),
            ],
            selected: {_level},
            onSelectionChanged: (v) => setState(() => _level = v.first),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<Equipment>(
            initialValue: _equipment,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Equipment'),
            items: [for (final e in Equipment.values) DropdownMenuItem(value: e, child: Text(equipmentLabel(e)))],
            onChanged: (v) => setState(() => _equipment = v ?? Equipment.none),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Done sitting on a chair'),
            value: _seated,
            onChanged: (v) => setState(() => _seated = v),
          ),
          const SizedBox(height: 8),
          Text('Does it involve any of these?', style: text.titleMedium),
          const Text('Your answers let the app keep it away from you on days or conditions where it may not suit you.'),
          for (final (t, label) in _questions)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _traits.contains(t),
              title: Text(label),
              onChanged: (v) => setState(() => v == true ? _traits.add(t) : _traits.remove(t)),
            ),
          if (_category == ExerciseCategory.physio) ...[
            const SizedBox(height: 8),
            Text('Which area is this physio move for?', style: text.titleMedium),
            Wrap(
              spacing: 8,
              children: [
                for (final a in BodyArea.values)
                  FilterChip(
                    label: Text(areaLabel(a)),
                    selected: _areas.contains(a),
                    onSelected: (v) => setState(() => v ? _areas.add(a) : _areas.remove(a)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }
}
