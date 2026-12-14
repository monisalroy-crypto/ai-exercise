import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/camera_check.dart';
import '../../domain/questionnaires.dart';
import '../onboarding/labels.dart' show areaLabel;

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

/// Physio mode: the person's own physio programme, a rehab goal and movement
/// measurements over time.
class PhysioScreen extends ConsumerWidget {
  const PhysioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(activeProfileProvider);
    if (p == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final measures = ref.watch(measurementsProvider);
    final byName = <String, List<Measurement>>{};
    for (final m in [...measures]..sort((a, b) => a.date.compareTo(b.date))) {
      byName.putIfAbsent(m.name, () => []).add(m);
    }
    Future<void> save(Profile next) => ref.read(profilesProvider.notifier).upsert(next);

    return Scaffold(
      appBar: AppBar(title: const Text('Physio mode')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Have a physiotherapist? Add the exercises they gave you. They replace the app\'s general physio '
            'moves and show up every day in your plan.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Rehab goal'),
              subtitle: Text(p.rehabGoal.isEmpty ? 'For example: walk to the shops without knee pain' : p.rehabGoal),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final g = await _askText(context, 'Rehab goal', p.rehabGoal);
                if (g != null) await save(p.copyWith(rehabGoal: g.trim()));
              },
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Understand your pain'),
              subtitle: const Text('Short reads: hurt and harm, flare-ups, pacing, when to get checked'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/lessons'),
            ),
          ),
          const SizedBox(height: 16),
          Text('My physio\'s exercises', style: text.titleMedium),
          if (p.physioProgramme.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('None yet. Your plan uses general physio moves for the areas you chose.'),
            ),
          for (final (i, x) in p.physioProgramme.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(exercisesById[x.exerciseId]?.name ?? x.exerciseId),
              subtitle: Text(
                [
                  _dose(x),
                  if (x.note.isNotEmpty) x.note,
                  if (p.pausedExercises.contains(x.exerciseId)) 'Paused after sharp pain',
                ].join(' · '),
              ),
              onTap: () async {
                final edited = await editPrescribed(context, x.exerciseId, x);
                if (edited != null) {
                  await save(p.copyWith(physioProgramme: [...p.physioProgramme]..[i] = edited));
                }
              },
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => save(p.copyWith(physioProgramme: [...p.physioProgramme]..removeAt(i))),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add an exercise'),
              onPressed: () async {
                final id = await _pickExercise(context, p.physioProgramme.map((x) => x.exerciseId).toSet());
                if (id == null || !context.mounted) return;
                final x = await editPrescribed(context, id, null);
                if (x != null) await save(p.copyWith(physioProgramme: [...p.physioProgramme, x]));
              },
            ),
          ),
          const SizedBox(height: 24),
          Text('Measurements', style: text.titleMedium),
          const Text('Track how far a joint moves or how long you can hold, so you and your physio can see change.'),
          for (final e in byName.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(e.key),
              subtitle: Text([_trend(e.value), ?measurementNote(e.key, e.value.last.value, sex: p.sex)].join('\n')),
              trailing: Text('${_num(e.value.last.value)} ${e.value.last.unit}', style: text.titleMedium),
            ),
          for (final g in _sideGaps(byName)) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(g)),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.straighten),
              label: const Text('Add a measurement'),
              onPressed: () => _addMeasurement(context, ref),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.checklist),
              label: const Text('Rate an activity you find hard'),
              onPressed: () => _rateActivity(context, ref),
            ),
          ),
          Text(
            'Pick up to 5 everyday things that are hard right now, like climbing stairs or lifting a grandchild. '
            'Rate each one every 2 weeks: 0 = can\'t do it, 10 = as well as before. Physios call this the '
            'Patient-Specific Functional Scale.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 24),
          Text('Questionnaires', style: text.titleMedium),
          const Text('Fill one in every 2 to 4 weeks to see change. Results go in your doctor or physio report.'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.airline_seat_recline_normal),
              title: const Text('Back: how much is your back getting in the way?'),
              subtitle: Text(switch (byName[rmdqName]) {
                final l? when l.length >= 2 =>
                  'Last: ${_num(l.last.value)} of 24. ${rmdqChange(l[l.length - 2].value, l.last.value)}',
                final l? => 'Last: ${_num(l.last.value)} of 24 (lower is better).',
                null => '24 yes or no sentences (Roland-Morris questionnaire). About 3 minutes.',
              }),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackQuestionnaireScreen())),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.percent),
              title: const Text('Knee, hip or other joint: rate it'),
              subtitle: const Text('One question: how is it today, as a percentage of normal? Left and right apart.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _rateJoint(context, ref),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.straighten),
              title: const Text('Check the camera against your physio'),
              subtitle: Text(
                [for (final id in cameraCheckMoves.keys) ?cameraCheckSummary(ref.watch(cameraChecksProvider), id)]
                    .join('\n')
                    .ifEmpty(
                      'At a physio visit, find your range on camera while they measure the same move. See how close '
                      'the camera is for you.',
                    ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _cameraCheck(context, ref),
            ),
          ),
          Text(
            'Physical tests that physios use for knees and hips are in "Add a measurement": 30-second chair stand, '
            '40 m fast walk and stair climb.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 24),
          Text(
            'Stop any exercise that causes sharp pain and tell your physio. Measurements are self-reported.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// "Left vs right" lines for measurements done on both sides.
List<String> _sideGaps(Map<String, List<Measurement>> byName) {
  final out = <String>[];
  final seen = <String>{};
  for (final name in byName.keys) {
    final (base, side) = splitSide(name);
    if (side == Side.both || !seen.add(base)) continue;
    final l = byName[withSide(base, Side.left)]?.last;
    final r = byName[withSide(base, Side.right)]?.last;
    if (l == null || r == null) continue;
    final lowerBetter = l.unit == 'seconds' && !base.contains('stand');
    if (sideGap(base, l.value, r.value, l.unit, higherIsBetter: !lowerBetter) case final g?) out.add('$base: $g');
  }
  return out;
}

Future<void> _rateJoint(BuildContext context, WidgetRef ref) async {
  var area = BodyArea.knee;
  var side = Side.left;
  var pct = 50.0;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text('Rate a joint', style: Theme.of(ctx).textTheme.titleLarge),
              Wrap(
                spacing: 8,
                children: [
                  for (final a in BodyArea.values)
                    ChoiceChip(
                      label: Text(areaLabel(a)),
                      selected: area == a,
                      onSelected: (_) => setState(() => area = a),
                    ),
                ],
              ),
              if (area != BodyArea.lowerBack && area != BodyArea.neck)
                SegmentedButton<Side>(
                  segments: const [
                    ButtonSegment(value: Side.left, label: Text('Left')),
                    ButtonSegment(value: Side.right, label: Text('Right')),
                  ],
                  selected: {side},
                  onSelectionChanged: (v) => setState(() => side = v.first),
                ),
              Text(saneQuestion(area)),
              Slider(
                value: pct,
                max: 100,
                divisions: 20,
                label: '${pct.round()}%',
                onChanged: (v) => setState(() => pct = v),
              ),
              Center(child: Text('${pct.round()}%', style: Theme.of(ctx).textTheme.headlineMedium)),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok != true) return;
  final s = area == BodyArea.lowerBack || area == BodyArea.neck ? Side.both : side;
  await ref
      .read(measurementsProvider.notifier)
      .add(
        Measurement(
          id: uuid.v4(),
          date: DateTime.now(),
          name: saneName(area, s),
          value: pct.roundToDouble(),
          unit: '%',
        ),
      );
}

/// Roland-Morris back questionnaire: tick what is true today.
class BackQuestionnaireScreen extends ConsumerStatefulWidget {
  const BackQuestionnaireScreen({super.key});

  @override
  ConsumerState<BackQuestionnaireScreen> createState() => _BackQuestionnaireScreenState();
}

class _BackQuestionnaireScreenState extends ConsumerState<BackQuestionnaireScreen> {
  final _ticked = List<bool>.filled(rmdqItems.length, false);

  @override
  Widget build(BuildContext context) {
    final score = rmdqScore(_ticked);
    return Scaffold(
      appBar: AppBar(title: const Text('Back questionnaire')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text(rmdqIntro),
          const SizedBox(height: 8),
          for (var i = 0; i < rmdqItems.length; i++)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _ticked[i],
              title: Text('${i + 1}. ${rmdqItems[i]}'),
              onChanged: (v) => setState(() => _ticked[i] = v ?? false),
            ),
          const SizedBox(height: 12),
          Text('Your score: $score of 24 (lower is better).', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              await ref
                  .read(measurementsProvider.notifier)
                  .add(
                    Measurement(
                      id: uuid.v4(),
                      date: DateTime.now(),
                      name: rmdqName,
                      value: score.toDouble(),
                      unit: 'of 24',
                    ),
                  );
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Save'),
          ),
          const SizedBox(height: 8),
          Text(
            'Roland-Morris Disability Questionnaire (Roland and Morris, 1983), public domain. It describes how '
            'your back affects daily life; it doesn\'t diagnose anything.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String _dose(Prescribed x) => x.reps != null ? '${x.sets} × ${x.reps} reps' : '${x.sets} × ${x.seconds ?? 0} seconds';

String _trend(List<Measurement> m) {
  final fmt = DateFormat.MMMd();
  if (m.length == 1) return 'Measured ${fmt.format(m.first.date)}';
  final d = m.last.value - m.first.value;
  final sign = d > 0 ? '+' : '';
  return '$sign${_num(d)} ${m.last.unit} since ${fmt.format(m.first.date)} (${m.length} times)';
}

Future<String?> _askText(BuildContext context, String title, String initial) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
      ],
    ),
  );
}

Future<String?> _pickExercise(BuildContext context, Set<String> already) {
  const order = [
    ExerciseCategory.physio,
    ExerciseCategory.mobility,
    ExerciseCategory.strength,
    ExerciseCategory.balance,
    ExerciseCategory.cardio,
  ];
  final list = [for (final c in order) ...exerciseLibrary.where((e) => e.category == c && !already.contains(e.id))];
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        children: [
          const ListTile(title: Text('Which exercise did your physio give you?')),
          for (final e in list)
            ListTile(
              title: Text(e.name),
              subtitle: Text(e.category.name[0].toUpperCase() + e.category.name.substring(1)),
              onTap: () => Navigator.pop(ctx, e.id),
            ),
        ],
      ),
    ),
  );
}

/// Sets and reps (or hold seconds, for hold exercises), plus a note from the physio.
/// Sets, reps or hold time, and a note, for one exercise in a programme.
Future<Prescribed?> editPrescribed(
  BuildContext context,
  String id,
  Prescribed? old, {
  String noteLabel = 'Physio\'s note (optional)',
}) {
  final e = exercisesById[id]!;
  final hold = e.reps == null;
  var sets = (old?.sets ?? e.sets).toDouble();
  var amount = (hold ? old?.seconds ?? e.seconds! : old?.reps ?? e.reps!).toDouble();
  final note = TextEditingController(text: old?.note ?? '');
  return showModalBottomSheet<Prescribed>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e.name, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Text('${sets.round()} sets'),
              Slider(value: sets, min: 1, max: 6, divisions: 5, onChanged: (v) => setState(() => sets = v)),
              Text(hold ? 'Hold ${amount.round()} seconds' : '${amount.round()} reps'),
              Slider(
                value: amount,
                min: hold ? 5 : 1,
                max: hold ? 120 : 30,
                divisions: hold ? 23 : 29,
                onChanged: (v) => setState(() => amount = v),
              ),
              TextField(
                controller: note,
                decoration: InputDecoration(labelText: noteLabel),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(
                    ctx,
                    Prescribed(
                      exerciseId: id,
                      sets: sets.round(),
                      reps: hold ? null : amount.round(),
                      seconds: hold ? amount.round() : null,
                      note: note.text.trim(),
                    ),
                  ),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> _addMeasurement(BuildContext context, WidgetRef ref) async {
  var (name, unit) = measurementIdeas.first;
  var side = Side.both;
  final value = TextEditingController();
  final custom = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text('Add a measurement', style: Theme.of(ctx).textTheme.titleLarge),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (n, u) in measurementIdeas)
                    ChoiceChip(
                      label: Text(n),
                      selected: name == n,
                      onSelected: (_) => setState(() => (name, unit) = (n, u)),
                    ),
                  ChoiceChip(
                    label: const Text('Other'),
                    selected: !measurementIdeas.any((m) => m.$1 == name),
                    onSelected: (_) => setState(() => (name, unit) = ('', 'units')),
                  ),
                ],
              ),
              if (!measurementIdeas.any((m) => m.$1 == name))
                TextField(
                  controller: custom,
                  decoration: const InputDecoration(labelText: 'What did you measure?'),
                ),
              if (sidedMeasurements.contains(name))
                SegmentedButton<Side>(
                  segments: const [
                    ButtonSegment(value: Side.left, label: Text('Left')),
                    ButtonSegment(value: Side.right, label: Text('Right')),
                    ButtonSegment(value: Side.both, label: Text('Not sided')),
                  ],
                  selected: {side},
                  onSelectionChanged: (v) => setState(() => side = v.first),
                ),
              TextField(
                controller: value,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Value', suffixText: unit),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final v = double.tryParse(value.text.replaceAll(',', '.'));
  final n = name.isEmpty ? custom.text.trim() : (sidedMeasurements.contains(name) ? withSide(name, side) : name);
  if (ok != true || v == null || n.isEmpty) return;
  await ref
      .read(measurementsProvider.notifier)
      .add(Measurement(id: uuid.v4(), date: DateTime.now(), name: n, value: v, unit: unit));
}

Future<void> _rateActivity(BuildContext context, WidgetRef ref) async {
  final known = {
    for (final m in ref.read(measurementsProvider))
      if (m.name.startsWith(activityScorePrefix)) m.name.substring(activityScorePrefix.length),
  }.toList();
  final name = TextEditingController(text: known.isEmpty ? '' : known.first);
  var score = 5.0;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text('Rate an activity', style: Theme.of(ctx).textTheme.titleLarge),
              if (known.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in known)
                      ChoiceChip(
                        label: Text(k),
                        selected: name.text == k,
                        onSelected: (_) => setState(() => name.text = k),
                      ),
                  ],
                ),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Activity, for example "climb the stairs"'),
                onChanged: (_) => setState(() {}),
              ),
              Text('How well can you do it today? ${score.round()} out of 10'),
              Slider(
                value: score,
                max: 10,
                divisions: 10,
                label: '${score.round()}',
                onChanged: (v) => setState(() => score = v),
              ),
              const Text('0 = can\'t do it at all. 10 = as well as before the problem.'),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final n = name.text.trim();
  if (ok != true || n.isEmpty) return;
  await ref
      .read(measurementsProvider.notifier)
      .add(
        Measurement(
          id: uuid.v4(),
          date: DateTime.now(),
          name: '$activityScorePrefix$n',
          value: score.roundToDouble(),
          unit: 'of 10',
        ),
      );
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Compare the camera's latest range with the physio's own measurement of the same move, taken the same day.
Future<void> _cameraCheck(BuildContext context, WidgetRef ref) async {
  var ruleId = cameraCheckMoves.keys.first;
  final physio = TextEditingController();
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final move = cameraCheckMoves[ruleId]!;
        final last = ref.read(rangesProvider)[ruleId]?.lastOrNull;
        final today = last != null && DateUtils.isSameDay(last.date, DateTime.now());
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text('Check the camera against your physio', style: Theme.of(ctx).textTheme.titleLarge),
                const Text(
                  '1. Open the camera form check on the move below and choose "Find my range".\n'
                  '2. At the same visit, your physio measures the same movement with their own tool.\n'
                  '3. Type their number here.',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final e in cameraCheckMoves.entries)
                      ChoiceChip(
                        label: Text('${e.value.measure} (${e.value.move})'),
                        selected: ruleId == e.key,
                        onSelected: (_) => setState(() => ruleId = e.key),
                      ),
                  ],
                ),
                Text(
                  last == null
                      ? 'No camera range yet for ${move.move}. Do "Find my range" first.'
                      : 'Camera today: ${cameraReading(last)}°${today ? '' : ' (from ${DateFormat.MMMd().format(last.date)}: do it again today for a fair check)'}.',
                ),
                TextField(
                  controller: physio,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: '${move.measure} your physio measured (degrees)'),
                ),
                const Text(
                  'This only shows how close the camera is for you. It doesn\'t make the camera a medical measurement.',
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: last == null ? null : () => Navigator.pop(ctx, true),
                    child: const Text('Save the comparison'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  final value = int.tryParse(physio.text.trim());
  physio.dispose();
  final last = ref.read(rangesProvider)[ruleId]?.lastOrNull;
  if (ok != true || last == null || value == null || value < 0 || value > 200) return;
  await ref
      .read(cameraChecksProvider.notifier)
      .add(CameraCheck(ruleId: ruleId, date: DateTime.now(), camera: cameraReading(last), physio: value));
  if (context.mounted) {
    final msg = cameraCheckSummary(ref.read(cameraChecksProvider), ruleId);
    if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
