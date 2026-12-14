import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/conditions.dart';
import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/report.dart';
import '../../domain/safety.dart';
import '../../domain/timeline.dart';
import '../../pose/form_rules.dart' show RangeCalibration, ruleFor;

/// One-page summary to show a doctor or physiotherapist. Built on the phone.
Future<Uint8List> buildPdfReport(
  Profile p,
  PeriodReport r, {
  List<Measurement> measurements = const [],
  List<WorkoutLog> logs = const [],
  Map<String, List<RangeCalibration>> ranges = const {},
}) async {
  final lifts = liftChanges(logs, until: r.to).take(8).toList();
  final rangeRows = [
    for (final e in ranges.entries)
      if (e.value.isNotEmpty && ruleFor(e.key) != null) (e.key, e.value.first, e.value.last),
  ];
  final fmt = DateFormat('d MMM yyyy');
  final doc = pw.Document(title: 'Activity summary for ${p.name}', author: 'AI Exercise');
  final conditions = [
    ...p.conditionIds.map((id) => conditionById(id)?.label).whereType<String>(),
    ...p.customConditions,
  ];
  final pains = [...r.pains]..sort((a, b) => b.date.compareTo(a.date));

  pw.Widget row(String a, String b) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      children: [
        pw.SizedBox(
          width: 170,
          child: pw.Text(a, style: const pw.TextStyle(color: PdfColors.grey700)),
        ),
        pw.Expanded(child: pw.Text(b)),
      ],
    ),
  );
  pw.Widget heading(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
    child: pw.Text(t, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
  );

  doc.addPage(
    // Usually one page; flows onto a second if there's a lot to show.
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Divider(color: PdfColors.grey400),
          pw.Text(
            'Self-reported data from a wellness app. Not a medical record or diagnosis. '
            'Generated ${fmt.format(DateTime.now())}.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
      build: (_) => [
        pw.Text('Activity summary', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.Text(
          '${p.name}, age ${p.age}   |   ${fmt.format(r.from)} to ${fmt.format(DateTime(r.to.year, r.to.month, r.to.day - 1))}',
        ),
        heading('Activity'),
        row('Workout days', '${r.sessions} of ${r.planned} planned (${r.adherence}%)'),
        row('Active minutes', '${r.activeMinutes}'),
        row('Strength days', '${r.strengthDays}'),
        if (r.avgRpe != null) row('Average effort (1-5)', r.avgRpe!.toStringAsFixed(1)),
        if (p.rehabGoal.isNotEmpty) ...[heading('Rehab goal'), pw.Text(p.rehabGoal)],
        if (p.physioProgramme.isNotEmpty) ...[
          heading('Physio programme (as entered by the user)'),
          for (final x in p.physioProgramme)
            row(
              exercisesById[x.exerciseId]?.name ?? x.exerciseId,
              '${x.sets} x ${x.reps != null ? '${x.reps} reps' : '${x.seconds}s'}'
              '${x.note.isEmpty ? '' : ' - ${x.note}'}',
            ),
        ],
        if (measurements.isNotEmpty) ...[
          heading('Measurements (first to latest)'),
          for (final e in _byName(measurements).entries)
            row(
              e.key,
              e.value.length == 1
                  ? '${_n(e.value.first.value)} ${e.value.first.unit} (${fmt.format(e.value.first.date)})'
                  : '${_n(e.value.first.value)} to ${_n(e.value.last.value)} ${e.value.last.unit} '
                        '(${fmt.format(e.value.first.date)} to ${fmt.format(e.value.last.date)})',
            ),
        ],
        if (lifts.isNotEmpty) ...[
          heading('Strength: heaviest weight, first time to latest'),
          for (final l in lifts)
            row(
              exercisesById[l.id]?.name ?? l.id,
              '${_n(l.firstKg)} kg (${fmt.format(l.firstDate)}) to ${_n(l.lastKg)} kg (${fmt.format(l.lastDate)})',
            ),
        ],
        if (rangeRows.isNotEmpty) ...[
          heading('Range of movement from the phone camera (estimate, degrees of movement)'),
          for (final (id, first, last) in rangeRows)
            row(
              _rangeName(id),
              identical(first, last)
                  ? '${last.span.round()} (${fmt.format(last.date)})'
                  : '${first.span.round()} (${fmt.format(first.date)}) to ${last.span.round()} (${fmt.format(last.date)})',
            ),
        ],
        heading('Physiotherapy exercises completed'),
        if (r.physioDone.isEmpty)
          pw.Text('None in this period.')
        else
          for (final e in r.physioDone.entries.take(8))
            row(exercisesById[e.key]?.name ?? e.key, '${e.value} ${e.value == 1 ? 'session' : 'sessions'}'),
        heading('Pain check-ins (0-10)'),
        if (pains.isEmpty)
          pw.Text('No pain reported.')
        else ...[
          row('Average', r.avgPain!.toStringAsFixed(1)),
          if (r.painTrend != null) row('Trend', r.painTrend!),
          for (final pc in pains.take(10))
            row(
              fmt.format(pc.date),
              '${pc.level}/10${pc.kind == PainKind.sharp ? ' (sharp)' : ''}'
              '${pc.worseNextMorning ? ', worse next morning' : ''}',
            ),
        ],
        if (r.wins.isNotEmpty) ...[
          heading('Real-life wins noted by the user'),
          for (final w in r.wins.take(5)) row(fmt.format(w.date), w.text),
        ],
        if (p.pausedExercises.isNotEmpty) ...[
          heading('Exercises paused after sharp pain'),
          pw.Text(p.pausedExercises.map((id) => exercisesById[id]?.name ?? id).join(', ')),
        ],
        if (r.moods.isNotEmpty) ...[
          heading('Mood before sessions'),
          pw.Text(
            [
              for (final m in Mood.values)
                if (r.moods[m] case final n?) '${_moodLabel(m)}: $n',
            ].join('   '),
          ),
        ],
        if (conditions.isNotEmpty) ...[heading('Conditions entered by the user'), pw.Text(conditions.join(', '))],
      ],
    ),
  );
  return doc.save();
}

String _moodLabel(Mood m) => switch (m) {
  Mood.great => 'Great',
  Mood.okay => 'Okay',
  Mood.low => 'Low energy',
  Mood.veryLow => 'Really down',
};

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

Map<String, List<Measurement>> _byName(List<Measurement> all) {
  final out = <String, List<Measurement>>{};
  for (final m in [...all]..sort((a, b) => a.date.compareTo(b.date))) {
    out.putIfAbsent(m.name, () => []).add(m);
  }
  return out;
}

String _rangeName(String ruleId) {
  for (final e in exerciseLibrary) {
    if (e.formCheck == ruleId) return e.name;
  }
  return ruleId.replaceAll('_', ' ');
}
