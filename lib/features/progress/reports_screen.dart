import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../domain/exercise_library.dart';
import '../../domain/report.dart';
import '../../state/providers.dart';
import 'pdf_report.dart';

/// Weekly and monthly summaries, and a 1-page PDF for a doctor or physio.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  bool _month = false;
  int _back = 0; // 0 = this week/month, 1 = last, ...

  (DateTime, DateTime) get _range {
    final now = DateTime.now();
    if (_month) {
      final from = DateTime(now.year, now.month - _back, 1);
      return (from, DateTime(from.year, from.month + 1, 1));
    }
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1) - 7 * _back);
    return (monday, DateTime(monday.year, monday.month, monday.day + 7));
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    if (p == null) return const SizedBox.shrink();
    final (from, to) = _range;
    ref.watch(moodProvider); // rebuild when a mood is added
    final moods = ref.read(moodProvider.notifier).dated;
    final r = buildReport(
      profile: p,
      logs: ref.watch(allActivityProvider),
      pains: ref.watch(painProvider),
      moods: moods,
      wins: ref.watch(winsProvider),
      from: from,
      to: to,
    );
    final text = Theme.of(context).textTheme;
    final fmt = DateFormat.MMMd();
    final label = _month
        ? DateFormat.yMMMM().format(from)
        : '${fmt.format(from)} to ${fmt.format(DateTime(to.year, to.month, to.day - 1))}';

    Widget stat(String name, String value) => Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(value, style: text.headlineSmall),
              Text(name, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Week')),
              ButtonSegment(value: true, label: Text('Month')),
            ],
            selected: {_month},
            onSelectionChanged: (v) => setState(() {
              _month = v.first;
              _back = 0;
            }),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Earlier',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _back++),
              ),
              Expanded(
                child: Text(label, style: text.titleMedium, textAlign: TextAlign.center),
              ),
              IconButton(
                tooltip: 'Later',
                icon: const Icon(Icons.chevron_right),
                onPressed: _back == 0 ? null : () => setState(() => _back--),
              ),
            ],
          ),
          Row(
            children: [
              stat('workout days of ${r.planned}', '${r.sessions}'),
              stat('active minutes', '${r.activeMinutes}'),
              stat('strength days', '${r.strengthDays}'),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text('Pain', style: text.titleMedium),
                  Text(
                    r.pains.isEmpty
                        ? 'No pain reported. Great.'
                        : 'Average ${r.avgPain!.toStringAsFixed(1)} out of 10 across ${r.pains.length} check-ins'
                              '${r.painTrend == null ? '' : ', trending ${r.painTrend}'}.',
                  ),
                  if (r.physioDone.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('Physio done', style: text.titleMedium),
                    for (final e in r.physioDone.entries) Text('${exercisesById[e.key]?.name ?? e.key}: ${e.value}x'),
                  ],
                  if (r.wins.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('Real-life wins', style: text.titleMedium),
                    for (final w in r.wins) Text('${fmt.format(w.date)}: ${w.text}'),
                  ],
                  if (r.avgRpe != null) ...[
                    const SizedBox(height: 6),
                    Text('Average effort: ${r.avgRpe!.toStringAsFixed(1)} out of 5'),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Make a PDF for my doctor or physio'),
            onPressed: () async {
              final bytes = await buildPdfReport(
                p,
                r,
                measurements: ref.read(measurementsProvider),
                logs: ref.read(workoutLogProvider),
                ranges: ref.read(rangesProvider),
              );
              await Printing.sharePdf(
                bytes: bytes,
                filename: 'activity-summary-${DateFormat('yyyy-MM-dd').format(from)}.pdf',
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'The PDF is made on your phone. You choose where to send or save it.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
