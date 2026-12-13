import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sealed_file.dart';
import '../../domain/coach.dart';
import '../../domain/exercise_library.dart';
import '../../domain/history.dart';
import '../../domain/models.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';
import '../physio/physio_screen.dart';
import '../progress/exercise_log_screen.dart';
import 'coach_share.dart';

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Saved plan templates on the coach's phone.
const coachTemplatesKey = 'coachTemplates';

/// Coach mode: for gym coaches and physios using this app on their own phone.
class CoachHomeScreen extends ConsumerWidget {
  const CoachHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients = ref.watch(coachClientsProvider);
    final storage = ref.watch(storageProvider);
    final myName = storage.read<String>('coachName') ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Coach mode')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add client'),
        onPressed: () async {
          final name = await askText(context, 'Who is this plan for? Their name', '');
          if (name == null || name.trim().isEmpty || !context.mounted) return;
          final family = await showDialog<bool>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: Text('Who is ${name.trim()} to you?'),
              children: [
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('A client (I\'m their coach or physio)'),
                ),
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Family, like a parent I help (simple weekly message back)'),
                ),
              ],
            ),
          );
          if (family == null || !context.mounted) return;
          final templates = [...?storage.read<List<dynamic>>(coachTemplatesKey)].whereType<Map>().toList();
          Map<dynamic, dynamic>? from;
          if (templates.isNotEmpty) {
            from = await showDialog<Map<dynamic, dynamic>>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: const Text('Start from a template?'),
                children: [
                  SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child: const Text('Empty plan')),
                  for (final t in templates)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, t),
                      child: Text('${t['templateName'] ?? 'Template'}'),
                    ),
                ],
              ),
            );
          }
          final base = from == null ? null : CoachPlan.fromJson(from);
          final plan = CoachPlan(
            id: uuid.v4(),
            coachName: myName,
            clientName: name.trim(),
            created: DateTime.now(),
            days: base?.days ?? const {},
            note: base?.note ?? '',
            questions: base?.questions ?? const [],
            family: family,
          );
          await ref.read(coachClientsProvider.notifier).upsert(CoachClient(plan: plan));
          if (context.mounted) context.push('/coach/${plan.id}');
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const Text(
            'For gym coaches, physios, and anyone helping a parent or relative. Build a weekly plan for each person and '
            'send it as a QR code, message '
            'or file. Clients send back a progress file with every set, rep and weight. No accounts, nothing goes '
            'through a server, and it\'s free.',
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Your name, as clients will see it'),
            subtitle: Text(myName.isEmpty ? 'Not set' : myName),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final n = await askText(context, 'Your name', myName);
              if (n == null) return;
              await storage.write('coachName', n.trim());
              for (final c in ref.read(coachClientsProvider)) {
                await ref
                    .read(coachClientsProvider.notifier)
                    .upsert(
                      CoachClient(
                        plan: c.plan.copyWith(coachName: n.trim()),
                        reports: c.reports,
                      ),
                    );
              }
            },
          ),
          const Divider(),
          if (inactiveClients(clients, DateTime.now()) case final quiet when quiet.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: Text('${quiet.length} client${quiet.length == 1 ? '' : 's'} quiet for 6+ months'),
                subtitle: Text(
                  '${quiet.map((c) => c.plan.clientName).join(', ')}. Remove their health data from this phone?',
                ),
                trailing: TextButton(
                  child: const Text('Remove'),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Remove quiet clients?'),
                        content: const Text('Their plans and progress are deleted from this phone.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    for (final c in quiet) {
                      await ref.read(coachClientsProvider.notifier).remove(c.id);
                    }
                  },
                ),
              ),
            ),
          if (clients.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No clients yet.')),
            ),
          for (final c in clients)
            Card(
              child: ListTile(
                title: Text(c.plan.clientName),
                subtitle: Text(
                  [
                    if (c.plan.family) 'Family',
                    '${c.plan.exerciseCount} exercises on ${c.plan.days.values.where((d) => d.isNotEmpty).length} days',
                    if (c.reports.isNotEmpty) 'Last progress ${DateFormat.MMMd().format(c.reports.last.made)}',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/coach/${c.id}'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Clients with no plan change or progress file for 6 months: their data shouldn't sit on the coach's phone.
List<CoachClient> inactiveClients(List<CoachClient> clients, DateTime now) => [
  for (final c in clients)
    if (now.difference([c.plan.created, for (final r in c.reports) r.made].reduce((a, b) => a.isAfter(b) ? a : b)) >
        const Duration(days: 182))
      c,
];

/// One client: their weekly plan, sending it, and their progress.
class CoachClientScreen extends ConsumerStatefulWidget {
  const CoachClientScreen({super.key, required this.clientId});
  final String clientId;

  @override
  ConsumerState<CoachClientScreen> createState() => _CoachClientScreenState();
}

class _CoachClientScreenState extends ConsumerState<CoachClientScreen> {
  int _day = 1;

  CoachClient? get _client => ref.read(coachClientsProvider).where((c) => c.id == widget.clientId).firstOrNull;

  Future<void> _savePlan(CoachPlan plan) async {
    final c = _client;
    if (c == null) return;
    await ref.read(coachClientsProvider.notifier).upsert(CoachClient(plan: plan, reports: c.reports));
  }

  Future<void> _setDay(int day, List<Prescribed> list) {
    final plan = _client!.plan;
    return _savePlan(plan.copyWith(days: {...plan.days, day: list}));
  }

  Future<void> _addExercise() async {
    final id = await pickExercise(context);
    if (id == null || !mounted) return;
    final x = await editPrescribed(context, id, null, noteLabel: 'Your note for the client (optional)');
    if (x == null) return;
    await _setDay(_day, [...?_client!.plan.days[_day], x]);
  }

  Future<void> _copyDay() async {
    final to = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) {
        final picked = <int>{};
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            title: Text('Copy ${weekdayNames[_day - 1]} to'),
            content: Wrap(
              spacing: 8,
              children: [
                for (var d = 1; d <= 7; d++)
                  if (d != _day)
                    FilterChip(
                      label: Text(weekdayNames[d - 1]),
                      selected: picked.contains(d),
                      onSelected: (v) => setState(() => v ? picked.add(d) : picked.remove(d)),
                    ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, picked), child: const Text('Copy')),
            ],
          ),
        );
      },
    );
    if (to == null || to.isEmpty) return;
    final plan = _client!.plan;
    await _savePlan(
      plan.copyWith(
        days: {
          ...plan.days,
          for (final d in to) d: [...?plan.days[_day]],
        },
      ),
    );
  }

  Future<void> _importProgress() async {
    final file = await FilePicker.pickFile();
    if (file == null || !mounted) return;
    var text = await file.xFile.readAsString();
    if (isSealed(text)) {
      if (!mounted) return;
      final pw = await askText(context, 'Password for this file', '');
      if (pw == null || pw.isEmpty) return;
      final opened = await openSealed(text, pw);
      if (opened == null) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Wrong password, or the file was changed.')));
        }
        return;
      }
      text = opened;
    }
    final r = reportFromText(text);
    final c = _client!;
    String msg;
    if (needsNewerApp(text)) {
      msg = 'That file was made by a newer version of AI Exercise. Update the app, then open it again.';
    } else if (r == null) {
      msg = 'That file isn\'t a progress report from AI Exercise.';
    } else if (r.planId != c.id) {
      msg = 'That progress file is for a different plan${r.clientName.isEmpty ? '' : ' (${r.clientName})'}.';
    } else {
      await ref.read(coachClientsProvider.notifier).upsert(CoachClient(plan: c.plan, reports: [...c.reports, r]));
      msg = 'Progress added: ${r.sessions.length} sessions.';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(coachClientsProvider).where((c) => c.id == widget.clientId).firstOrNull;
    if (c == null) return const Scaffold(body: Center(child: Text('Client not found.')));
    final plan = c.plan;
    final day = plan.days[_day] ?? const <Prescribed>[];
    final t = Theme.of(context).textTheme;
    final lb = ref.watch(settingsProvider).useLb;
    final latest = c.reports.isEmpty ? null : c.reports.last;
    return Scaffold(
      appBar: AppBar(
        title: Text(plan.clientName),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'template') {
                final n = await askText(context, 'Template name', 'Knee rehab week 1');
                if (n == null || n.trim().isEmpty) return;
                final storage = ref.read(storageProvider);
                final list = [...?storage.read<List<dynamic>>(coachTemplatesKey)];
                list.add({...plan.toJson(), 'templateName': n.trim()});
                await storage.write(coachTemplatesKey, list);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template saved.')));
                }
              } else if (v == 'rename') {
                final n = await askText(context, 'Client\'s name', plan.clientName);
                if (n != null && n.trim().isNotEmpty) await _savePlan(plan.copyWith(clientName: n.trim()));
              } else if (v == 'delete') {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Remove ${plan.clientName}?'),
                    content: const Text('Their plan and progress are removed from this phone.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(coachClientsProvider.notifier).remove(c.id);
                  if (context.mounted) context.pop();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'template', child: Text('Save as a template')),
              PopupMenuItem(value: 'delete', child: Text('Remove client')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Weekly plan', style: t.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                ChoiceChip(
                  label: Text(
                    '${weekdayNames[d - 1]}${(plan.days[d]?.isNotEmpty ?? false) ? ' (${plan.days[d]!.length})' : ''}',
                  ),
                  selected: _day == d,
                  onSelected: (_) => setState(() => _day = d),
                ),
            ],
          ),
          if (day.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No exercises on this day. The client\'s app plans it as usual (or rest).'),
            ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorderItem: (a, b) {
              final list = [...day];
              final x = list.removeAt(a);
              list.insert(b, x);
              _setDay(_day, list);
            },
            children: [
              for (final (i, x) in day.indexed)
                ListTile(
                  key: ValueKey('$_day-$i-${x.exerciseId}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(exercisesById[x.exerciseId]?.name ?? x.exerciseId),
                  subtitle: Text(
                    [
                      '${x.sets} × ${x.reps != null ? '${x.reps} reps' : '${x.seconds}s'}',
                      if (x.note.isNotEmpty) x.note,
                    ].join(' · '),
                  ),
                  onTap: () async {
                    final edited = await editPrescribed(
                      context,
                      x.exerciseId,
                      x,
                      noteLabel: 'Your note for the client (optional)',
                    );
                    if (edited != null) await _setDay(_day, [...day]..[i] = edited);
                  },
                  trailing: IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.close),
                    onPressed: () => _setDay(_day, [...day]..removeAt(i)),
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.add),
                label: const Text('Add exercise'),
                onPressed: _addExercise,
              ),
              if (day.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Copy day'),
                  onPressed: _copyDay,
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: const Text('Note for the whole plan'),
            subtitle: Text(plan.note.isEmpty ? 'For example: rest 90 seconds between sets' : plan.note),
            onTap: () async {
              final n = await askText(context, 'Note for the whole plan', plan.note);
              if (n != null) await _savePlan(plan.copyWith(note: n.trim()));
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.question_answer_outlined),
            title: Text('Check-in questions (${plan.questions.length})'),
            subtitle: Text(
              plan.questions.isEmpty
                  ? 'Ask up to $maxCheckInQuestions things each week, like "How did you sleep?"'
                  : plan.questions.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () async {
              final n = await askText(
                context,
                'Check-in questions, one per line (up to $maxCheckInQuestions)',
                plan.questions.join('\n'),
                lines: 8,
              );
              if (n == null) return;
              final qs = [
                for (final q in n.split('\n'))
                  if (q.trim().isNotEmpty) q.trim(),
              ].take(maxCheckInQuestions).toList();
              await _savePlan(plan.copyWith(questions: qs));
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.send),
              label: Text('Send plan to ${plan.clientName}'),
              onPressed: plan.isEmpty ? null : () => showSendPlan(context, plan),
            ),
          ),
          const Divider(height: 40),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text('Progress', style: t.titleLarge),
              OutlinedButton.icon(
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('Open progress file'),
                onPressed: _importProgress,
              ),
            ],
          ),
          if (latest == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nothing yet. ${plan.clientName} taps "Send my progress" in their app and sends you the file. '
                'Open it here.',
              ),
            )
          else
            ...progressSummary(context, latest, lb: lb, plan: plan),
        ],
      ),
    );
  }
}

/// What the coach sees from a progress report: how often, how hard, pain, and each exercise set by set.
List<Widget> progressSummary(BuildContext context, ProgressReport r, {required bool lb, CoachPlan? plan}) {
  final t = Theme.of(context).textTheme;
  final scheme = Theme.of(context).colorScheme;
  final flags = plan == null ? const <String>[] : coachFlags(plan, r);
  final adherence = plan == null || r.sessions.isEmpty
      ? null
      : adherencePercent(
          plan,
          r.sessions,
          since: r.sessions.map((s) => s.date).reduce((a, b) => a.isBefore(b) ? a : b),
          now: r.made,
        );
  final fmt = DateFormat('EEE d MMM');
  final sessions = [...r.sessions]..sort((a, b) => b.date.compareTo(a.date));
  final weeks = weeklyActivity(sessions, const [], weeks: 4, now: r.made);
  final rpes = [for (final s in sessions) ?s.rpe];
  final history = historyFrom(sessions);
  return [
    if (flags.isNotEmpty)
      Card(
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Look at first', style: t.titleMedium?.copyWith(color: scheme.onErrorContainer)),
              for (final f in flags) Text('•  $f', style: TextStyle(color: scheme.onErrorContainer)),
            ],
          ),
        ),
      ),
    if (adherence != null) Text('Did $adherence% of the asked-for sessions.', style: t.titleSmall),
    Text('Sent ${fmt.format(r.made)}. ${sessions.length} sessions in total.', style: t.bodyMedium),
    if (r.checkIn.isNotEmpty) ...[
      const SizedBox(height: 8),
      Text('Check-in answers', style: t.titleMedium),
      for (final (q, a) in r.checkIn) Text('$q\n$a'),
    ],
    if (r.feedback.isNotEmpty) ...[
      const SizedBox(height: 8),
      Text('How the exercises felt', style: t.titleMedium),
      for (final e in r.feedback.entries)
        Text('${exercisesById[e.key]?.name ?? e.key}: ${exerciseFeedbackLabel(e.value)}'),
    ],
    Text(
      'Sessions in the last 4 weeks: ${weeks.map((w) => w.sessions).join(', ')} (oldest first)'
      '${rpes.isEmpty ? '' : '. Average effort ${(rpes.reduce((a, b) => a + b) / rpes.length).toStringAsFixed(1)} out of 5'}.',
    ),
    if (r.pain.isNotEmpty) ...[
      const SizedBox(height: 8),
      Text('Pain check-ins', style: t.titleMedium),
      for (final p in r.pain.reversed.take(5)) Text('${fmt.format(p.$1)}: ${p.$2} out of 10 (${p.$3})'),
    ],
    const SizedBox(height: 8),
    Text('By exercise', style: t.titleMedium),
    for (final h in history)
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(exercisesById[h.exerciseId]?.name ?? h.exerciseId),
        subtitle: Text(
          [
            'Done ${h.dates.length}×',
            if (h.bestAmount != null) 'best ${h.bestAmount}',
            if (h.heaviestKg != null) 'heaviest ${formatWeight(h.heaviestKg!, lb: lb)}',
            if (h.bestForm != null) 'form ${h.bestForm}%',
          ].join(' · '),
        ),
        children: [
          for (final s in sessions.where((s) => s.exerciseIds.contains(h.exerciseId)).take(6))
            ListTile(
              dense: true,
              title: Text(fmt.format(s.date)),
              subtitle: Text(
                [setsText(s, h.exerciseId, lb: lb), if (s.effort[h.exerciseId] case final e?) 'Felt $e'].join('\n'),
              ),
            ),
        ],
      ),
  ];
}

/// Search the exercise library and pick one.
Future<String?> pickExercise(BuildContext context) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => const _ExercisePicker(),
);

class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker();

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = exerciseLibrary.where((e) => q.isEmpty || e.name.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (ctx, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search exercises'),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: list.length,
              itemBuilder: (ctx, i) => ListTile(
                title: Text(list[i].name),
                subtitle: Text(list[i].category.name),
                onTap: () => Navigator.pop(ctx, list[i].id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<String?> askText(BuildContext context, String title, String initial, {int lines = 1}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: lines,
        minLines: 1,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
      ],
    ),
  );
}
