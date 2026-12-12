import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/coach.dart';
import '../../domain/exercise_library.dart';
import '../../domain/plan_builder.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../food/barcode_screen.dart';
import 'coach_screen.dart' show weekdayNames;
import 'coach_share.dart';

/// Client side: get a plan from a coach or physio, follow it, and send progress back.
class MyCoachScreen extends ConsumerWidget {
  const MyCoachScreen({super.key});

  Future<void> _import(BuildContext context, WidgetRef ref, String? text) async {
    if (text == null) return;
    if (needsNewerApp(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This plan was made by a newer version of AI Exercise. Update the app first.')),
      );
      return;
    }
    final plan = planFromText(text);
    if (plan == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No plan found. Ask your coach to send it again.')));
      return;
    }
    if (plan.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That plan has no exercises.')));
      return;
    }
    var ok = await previewPlan(context, ref, plan);
    if (ok == true && (ref.read(activeProfileProvider)?.age ?? 18) < 18 && context.mounted) {
      ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ask a parent or guardian'),
          content: const Text(
            'A parent or guardian needs to agree before you follow a plan from a coach. '
            'Show them this screen.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('A parent agrees')),
          ],
        ),
      );
    }
    if (ok == true) {
      await ref.read(coachPlanProvider.notifier).set(plan);
      await ref
          .read(storageProvider)
          .write('coachPlanSince:${ref.read(activeProfileProvider)?.id}', DateTime.now().toIso8601String());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(coachPlanProvider);
    final t = Theme.of(context).textTheme;
    final who = plan == null || plan.coachName.isEmpty ? 'your coach' : plan.coachName;
    return Scaffold(
      appBar: AppBar(title: const Text('My coach or physio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (plan == null)
            const Text(
              'If a gym coach or physio uses AI Exercise, they can send you a weekly plan. It shows up on the days '
              'they chose, and you can send them your progress: every set, rep and weight. Nothing goes through a '
              'server.',
            )
          else ...[
            Text('Plan from $who', style: t.titleLarge),
            Text('Made ${DateFormat.yMMMd().format(plan.created)}'),
            if (DateTime.now().difference(plan.created) > planStaleAfter)
              Text(
                'This plan is over 12 weeks old. Ask $who if it needs an update.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if ((ref.watch(activeProfileProvider)?.age ?? 18) < 18)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Chip(
                  avatar: const Icon(Icons.visibility_outlined, size: 18),
                  label: Text('$who sees only the progress you send'),
                ),
              ),
            if (plan.note.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text('Note: ${plan.note}')),
            const SizedBox(height: 8),
            ..._planDays(plan),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.send),
                label: Text('Send my progress to $who'),
                onPressed: () => _sendProgress(context, ref, plan),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sends a file with your sessions since you got this plan. You see what\'s in it first, can leave out '
              'weights, form scores or pain check-ins, and can add a password. No food, photos or other health details.',
              style: t.bodySmall,
            ),
            TextButton(onPressed: () => context.push('/reports'), child: const Text('Or make a PDF report instead')),
            const Divider(height: 32),
            Text('Got a new plan?', style: t.titleMedium),
          ],
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
            onPressed: () async {
              final code = await Navigator.of(context)
                  .push<String>(MaterialPageRoute(builder: (_) => const BarcodeScanScreen(qr: true)));
              if (context.mounted) await _import(context, ref, code);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste a code from a message'),
            onPressed: () async {
              final d = await Clipboard.getData(Clipboard.kTextPlain);
              if (!context.mounted) return;
              if (d?.text == null || d!.text!.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copy the whole message from your coach first, then tap this.')),
                );
                return;
              }
              await _import(context, ref, d.text);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Open a plan file'),
            onPressed: () async {
              final f = await FilePicker.pickFile();
              if (f == null || !context.mounted) return;
              final text = await f.xFile.readAsString();
              if (context.mounted) await _import(context, ref, text);
            },
          ),
          if (plan != null) ...[
            const SizedBox(height: 24),
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Remove your coach\'s plan?'),
                    content: const Text(
                      'The plan is deleted from this phone and your days go back to the app\'s own plan. '
                      'Your history stays. Your coach only ever had what you sent them.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Stop')),
                    ],
                  ),
                );
                if (ok == true) await ref.read(coachPlanProvider.notifier).set(null);
              },
              child: const Text('Remove my coach and this plan'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _sendProgress(BuildContext context, WidgetRef ref, CoachPlan plan) async {
    final pid = ref.read(activeProfileProvider)?.id;
    final since =
        DateTime.tryParse(ref.read(storageProvider).read<String>('coachPlanSince:$pid') ?? '') ?? plan.created;
    final report = buildProgressReport(
      plan,
      clientName: ref.read(activeProfileProvider)?.name ?? '',
      logs: ref.read(workoutLogProvider),
      pain: ref.read(painProvider),
      since: since,
    );
    if (report.sessions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No sessions since you got this plan yet. Do a workout first.')));
      return;
    }
    if ((ref.read(activeProfileProvider)?.age ?? 18) < 18) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Show a parent first'),
          content: const Text('A parent or guardian should see what you\'re sending before it goes.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('A parent has seen it')),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    if (context.mounted) await sendProgressWithChoices(context, report, plan.coachName);
  }
}

/// The client's sessions and pain check-ins since [since], for the coach.
ProgressReport buildProgressReport(
  CoachPlan plan, {
  required String clientName,
  required List<WorkoutLog> logs,
  required List<PainCheck> pain,
  required DateTime since,
}) => ProgressReport(
  planId: plan.id,
  clientName: clientName,
  made: DateTime.now(),
  sessions: [
    for (final l in logs)
      if (!l.date.isBefore(since)) l,
  ]..sort((a, b) => a.date.compareTo(b.date)),
  pain: [
    for (final p in pain)
      if (!p.date.isBefore(since)) (p.date, p.level, p.kind.name),
  ],
);

List<Widget> _planDays(CoachPlan plan) => [
  for (var d = 1; d <= 7; d++)
    if (plan.days[d] case final list? when list.isNotEmpty)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(weekdayNames[d - 1]),
        subtitle: Text(
          [
            for (final x in list)
              '${exercisesById[x.exerciseId]?.name ?? x.exerciseId}: ${x.sets} × '
                  '${x.reps != null ? '${x.reps}' : '${x.seconds}s'}${x.note.isEmpty ? '' : ' (${x.note})'}',
          ].join('\n'),
        ),
      ),
];

/// Shows what's in a plan before using it, with a warning for any exercise the app would normally avoid for
/// this person. Returns true to use it.
Future<bool?> previewPlan(BuildContext context, WidgetRef ref, CoachPlan plan) {
  final p = ref.read(activeProfileProvider);
  final suits = p == null ? (Exercise _) => true : suitsPerson(p);
  final flagged = {
    for (final list in plan.days.values)
      for (final x in list)
        if (exercisesById[x.exerciseId] case final e? when !suits(e) || (p?.pausedExercises.contains(e.id) ?? false))
          e.name,
  };
  final who = plan.coachName.isEmpty ? 'your coach' : plan.coachName;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Plan from $who'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (plan.clientName.isNotEmpty) Text('For ${plan.clientName}'),
            ..._planDays(plan),
            if (flagged.isNotEmpty)
              Text(
                'Check with $who: the app would normally avoid ${flagged.join(', ')} for you, because of your '
                'age, conditions, equipment or a pause after pain. Moves you paused for pain are left out.',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            const Text('These days replace the app\'s plan. Warm-ups, cool-downs and safety checks stay.'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use this plan')),
      ],
    ),
  );
}
