import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/muscles.dart';
import '../../domain/plan_builder.dart';
import '../../state/providers.dart';
import '../onboarding/labels.dart';
import '../progress/muscle_map.dart';

String levelLabel(int level) => switch (level) {
  1 => 'Gentle',
  2 => 'Moderate',
  _ => 'Hard',
};

/// Equipment choices in the library filter. "No equipment" includes moves
/// that only need a chair or a mat.
enum GearFilter { any, none, dumbbells, band, kettlebell, pullUpBar, step, rope }

String gearLabel(GearFilter g) => switch (g) {
  GearFilter.any => 'Any equipment',
  GearFilter.none => 'No equipment',
  GearFilter.dumbbells => 'Dumbbells',
  GearFilter.band => 'Band',
  GearFilter.kettlebell => 'Kettlebell',
  GearFilter.pullUpBar => 'Pull-up bar',
  GearFilter.step => 'Step or stairs',
  GearFilter.rope => 'Skipping rope',
};

bool gearMatches(GearFilter g, Equipment e) => switch (g) {
  GearFilter.any => true,
  GearFilter.none => e == Equipment.none || e == Equipment.chair || e == Equipment.mat,
  GearFilter.dumbbells => e == Equipment.dumbbells,
  GearFilter.band => e == Equipment.resistanceBand,
  GearFilter.kettlebell => e == Equipment.kettlebell,
  GearFilter.pullUpBar => e == Equipment.pullUpBar,
  GearFilter.step => e == Equipment.stairs,
  GearFilter.rope => e == Equipment.jumpRope,
};

/// Library filters, pure so they can be tested.
List<Exercise> filterLibrary({
  MuscleGroup? muscle,
  ExerciseCategory? category,
  GearFilter gear = GearFilter.any,
  int? level,
  bool Function(Exercise)? suits,
  List<Exercise>? library,
}) => [
  for (final e in library ?? exerciseLibrary)
    if ((muscle == null || (musclesFor[e.id]?.contains(muscle) ?? false)) &&
        (category == null || e.category == category) &&
        gearMatches(gear, e.equipment) &&
        (level == null || e.level == level) &&
        (suits == null || suits(e)))
      e,
];

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  MuscleGroup? _muscle;
  ExerciseCategory? _category;
  GearFilter _gear = GearFilter.any;
  int? _level;
  bool _onlySafe = true;
  bool _showBody = true;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(activeProfileProvider);
    final text = Theme.of(context).textTheme;
    final suits = profile == null ? null : suitsPerson(profile);
    final results = filterLibrary(
      muscle: _muscle,
      category: _category,
      gear: _gear,
      level: _level,
      suits: _onlySafe ? suits : null,
    );
    final anyFilter = _muscle != null || _category != null || _gear != GearFilter.any || _level != null;

    Widget chips<T>(List<T> values, T selected, String Function(T) label, void Function(T) pick) =>
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final v in values)
                ChoiceChip(label: Text(label(v)), selected: v == selected, onSelected: (_) => pick(v)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise library'),
        actions: [
          IconButton(
            tooltip: 'Skill paths',
            icon: const Icon(Icons.stairs_outlined),
            onPressed: () => context.push('/skills'),
          ),
          if (anyFilter)
            TextButton(
              onPressed: () => setState(() {
                _muscle = null;
                _category = null;
                _gear = GearFilter.any;
                _level = null;
              }),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            title: Text('Find by muscle', style: text.titleMedium),
            subtitle: Text(
              _muscle == null ? 'Tap a part of the body' : 'Showing: ${muscleLabel(_muscle!)}. Tap it again to clear.',
            ),
            trailing: IconButton(
              tooltip: _showBody ? 'Hide body' : 'Show body',
              icon: Icon(_showBody ? Icons.expand_less : Icons.expand_more),
              onPressed: () => setState(() => _showBody = !_showBody),
            ),
          ),
          if (_showBody)
            MuscleBodyPicker(selected: _muscle, onTap: (m) => setState(() => _muscle = _muscle == m ? null : m)),
          const SizedBox(height: 8),
          chips<MuscleGroup?>(
            [null, ...MuscleGroup.values],
            _muscle,
            (m) => m == null ? 'All muscles' : muscleLabel(m),
            (m) => setState(() => _muscle = m),
          ),
          const SizedBox(height: 8),
          chips<ExerciseCategory?>(
            [null, ...ExerciseCategory.values],
            _category,
            (c) => c == null ? 'All types' : categoryLabel(c),
            (c) => setState(() => _category = c),
          ),
          const SizedBox(height: 8),
          chips<GearFilter>(GearFilter.values, _gear, gearLabel, (g) => setState(() => _gear = g)),
          const SizedBox(height: 8),
          chips<int?>(
            [null, 1, 2, 3],
            _level,
            (l) => l == null ? 'Any difficulty' : levelLabel(l),
            (l) => setState(() => _level = l),
          ),
          if (profile != null)
            SwitchListTile(
              title: const Text('Only moves that suit me'),
              subtitle: const Text('Checks your age, conditions, safety answers, equipment and seated setting.'),
              value: _onlySafe,
              onChanged: (v) => setState(() => _onlySafe = v),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('${results.length} ${results.length == 1 ? 'exercise' : 'exercises'}', style: text.labelLarge),
          ),
          if (results.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Nothing matches these filters. Try clearing one.')),
          for (final e in results)
            ListTile(
              title: Text(e.name),
              subtitle: Text(
                [
                  e.dose,
                  levelLabel(e.level),
                  if (e.equipment != Equipment.none) equipmentLabel(e.equipment),
                  if (e.areas.isNotEmpty) e.areas.map(areaLabel).join(', '),
                  if (suits != null && !suits(e)) 'May not suit you',
                ].join(' · '),
              ),
              trailing: e.formCheck != null
                  ? const Tooltip(message: 'Camera form check', child: Icon(Icons.videocam_outlined))
                  : null,
              onTap: () => context.push('/exercise/${e.id}'),
            ),
        ],
      ),
    );
  }
}
