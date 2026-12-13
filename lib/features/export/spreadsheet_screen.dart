import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/gym.dart';
import '../../domain/models.dart';
import '../../domain/spreadsheet.dart';
import '../../state/providers.dart';

/// Export records as spreadsheet files, and import workout history from other apps.
class SpreadsheetScreen extends ConsumerStatefulWidget {
  const SpreadsheetScreen({super.key});

  @override
  ConsumerState<SpreadsheetScreen> createState() => _SpreadsheetScreenState();
}

class _SpreadsheetScreenState extends ConsumerState<SpreadsheetScreen> {
  final _pick = {'sets': true, 'sessions': true, 'food': true, 'weights': true, 'measures': true};
  bool _lb = false;
  String? _result;

  Future<void> _export() async {
    final p = ref.read(activeProfileProvider);
    if (p == null) return;
    final logs = ref.read(workoutLogProvider);
    final files = <String, String>{
      if (_pick['sets']!) 'workout-sets.csv': workoutSetsCsv([...logs]),
      if (_pick['sessions']!) 'sessions.csv': sessionsCsv([...logs]),
      if (_pick['food']!) 'food.csv': foodCsv([...ref.read(foodProvider)]),
      if (_pick['weights']! && !p.noNumbers) 'body-weight.csv': weightsCsv([...ref.read(weightLogProvider)]),
      if (_pick['measures']!) 'measurements.csv': measurementsCsv([...ref.read(measurementsProvider)]),
    };
    if (files.isEmpty) return;
    await SharePlus.instance.share(
      ShareParams(
        subject: 'AI Exercise records',
        files: [
          for (final e in files.entries)
            XFile.fromData(Uint8List.fromList(utf8.encode('﻿${e.value}')), name: e.key, mimeType: 'text/csv'),
        ],
      ),
    );
  }

  Future<void> _import() async {
    final file = await FilePicker.pickFile();
    if (file == null || !mounted) return;
    final text = await file.xFile.readAsString();
    if (!mounted) return;
    await importWorkoutText(context, ref, text, lb: _lb, done: (msg) => setState(() => _result = msg));
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    final text = Theme.of(context).textTheme;
    final labels = {
      'sets': 'Workout sets (reps and weights)',
      'sessions': 'Sessions (date, minutes, exercises)',
      'food': 'Food log',
      if (!(p?.noNumbers ?? false)) 'weights': 'Body weight',
      'measures': 'Measurements and fitness checks',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Spreadsheets')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Save to a spreadsheet', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Makes CSV files that open in Google Sheets or Excel. You choose where they go in the next step. '
            'They are not encrypted, so only send them to places you trust.',
            style: text.bodyMedium,
          ),
          for (final e in labels.entries)
            CheckboxListTile(
              value: _pick[e.key],
              title: Text(e.value),
              onChanged: (v) => setState(() => _pick[e.key] = v ?? false),
            ),
          FilledButton.icon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Make spreadsheet files'),
            onPressed: _export,
          ),
          const SizedBox(height: 32),
          Text('Bring in workouts from another app', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Export your history as a CSV file from apps like Strong or Hevy, then pick the file here. Exercises are '
            'matched by name; ones the app doesn\'t have become your own exercises. Check the result: other apps\' '
            'files change from time to time.',
            style: text.bodyMedium,
          ),
          SwitchListTile(
            title: const Text('Weights in the file are in pounds'),
            subtitle: const Text('Only used when the file doesn\'t say'),
            value: _lb,
            onChanged: (v) => setState(() => _lb = v),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Pick a CSV file'),
            onPressed: _import,
          ),
          if (_result != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_result!, style: text.titleMedium),
            ),
        ],
      ),
    );
  }
}

/// Reads [text], asks the person to confirm, then saves the workouts. Public for tests.
Future<void> importWorkoutText(
  BuildContext context,
  WidgetRef ref,
  String text, {
  required bool lb,
  required void Function(String) done,
}) async {
  final made = <String, MyExercise>{};
  final existing = {for (final m in ref.read(myExercisesProvider)) m.name.toLowerCase(): m.id};
  final r = importWorkoutsCsv(
    text,
    lb: lb,
    idFor: (name) =>
        existing[name.toLowerCase()] ??
        (made[name] ??= MyExercise(
          id: '$myExercisePrefix${uuid.v4().substring(0, 8)}',
          name: name,
          category: ExerciseCategory.strength,
          steps: const ['Imported from another app.'],
          reps: 10,
        )).id,
  );
  if (r.logs.isEmpty) {
    done('Nothing found to import. The file needs a header row with a date and an exercise column.');
    return;
  }
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  final unmatched = r.unmatched.isEmpty
      ? ''
      : '\n\n${r.unmatched.length} exercises aren\'t in the app and become your own exercises: '
            '${r.unmatched.take(6).join(', ')}${r.unmatched.length > 6 ? '...' : ''}';
  final skipped = r.skippedRows == 0 ? '' : '\n\n${r.skippedRows} rows had no date or exercise and are skipped.';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Import these workouts?'),
      content: Text(
        '${r.logs.length} workouts with ${r.sets} sets, from ${day(r.logs.first.date)} to ${day(r.logs.last.date)}.'
        '$unmatched$skipped',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Import')),
      ],
    ),
  );
  if (ok != true) return;
  for (final m in made.values) {
    await ref.read(myExercisesProvider.notifier).upsert(m);
  }
  await ref.read(workoutLogProvider.notifier).addAll(r.logs);
  done('Imported ${r.logs.length} workouts. See them in Progress > History.');
}
